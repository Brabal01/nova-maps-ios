import Foundation
import Observation

enum RadarLayerState: String, Equatable, Sendable {
    case disabled
    case consentRequired
    case idle
    case loading
    case available
    case partial
    case empty
    case stale
    case unavailable
    case regionRestricted
    case regionUnknown
    case zoomIn
}

struct RadarViewportSnapshot: Equatable, Sendable {
    let cacheKey: String
    let bounds: RadarBounds
    let markers: [RadarEnforcementMarker]
    let fetchedAt: Date
    let osmBase: Date
    let source: String
    let isPartialCoverage: Bool
    let receivedElements: Int
    let parsedCandidates: Int
    let deduplicatedCount: Int
    let rejectedCount: Int
}

struct RadarLayerDiagnostics: Equatable, Sendable {
    var enabled = false
    var consent = false
    var country: String?
    var policy = "unknown"
    var phase = "idle"
    var source = "none"
    var receivedElements = 0
    var parsedCandidates = 0
    var deduplicated = 0
    var rejected = 0
    var visibleMarkers = 0
    var lastRequestAt: Date?
    var sourceUpdatedAt: Date?
    var lastError: String?
}

/// Owns the independent radar map layer. It is intentionally separate from
/// `NavigationRoadIntelligence`: a mapped camera may be visible without a navigation route,
/// audio permission or a direction-verified approach.
@MainActor @Observable
final class RadarLayerStore {
    private(set) var state: RadarLayerState = .disabled
    private(set) var markers: [RadarEnforcementMarker] = []
    private(set) var visibleMarkers: [RadarEnforcementMarker] = []
    private(set) var diagnostics = RadarLayerDiagnostics()
    private(set) var activeSnapshot: RadarViewportSnapshot?

    private(set) var options = NavigationSettings.RoadValues()
    private(set) var hasConsent = false
    var selectedMarkerID: String? {
        didSet {
            if selectedMarkerID != oldValue {
                recomputeVisibleMarkers()
            }
        }
    }

    @ObservationIgnored private let provider: any RadarDataProviding
    @ObservationIgnored private let regions = RoadRegionIndex()
    @ObservationIgnored private let clock: @Sendable () -> Date
    @ObservationIgnored private let debounceNanoseconds: UInt64
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var requestTask: Task<Void, Never>?
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var cooldownRetryTask: Task<Void, Never>?
    @ObservationIgnored private var lastViewport: RadarViewport?
    @ObservationIgnored private var lastRequest: RadarRequest?
    @ObservationIgnored private var pendingRequest: RadarRequest?
    @ObservationIgnored private var snapshots: [String: RadarViewportSnapshot] = [:]
    @ObservationIgnored private var cachedBytesValue = 0
    @ObservationIgnored private var autoRetryScheduledForRequest: RadarRequest?
    @ObservationIgnored private var automaticRetryCount = 0
    @ObservationIgnored private static let maxSnapshots = 6
    @ObservationIgnored private static let maximumAutomaticRetries = 3
    /// A load that runs longer than this shows a distinct slow state instead of an endless
    /// spinner. The cached batch is never dropped because of it.
    @ObservationIgnored private static let slowLoadingThreshold: TimeInterval = 8

    init(
        provider: (any RadarDataProviding)? = nil,
        clock: @escaping @Sendable () -> Date = { Date() },
        debounceNanoseconds: UInt64 = 450_000_000
    ) {
        self.provider = provider ?? RadarRepository()
        self.clock = clock
        self.debounceNanoseconds = debounceNanoseconds
    }

    var isEnabled: Bool { options.radarMapEnabled }
    var isConsentRequired: Bool { options.radarMapEnabled && !hasConsent }
    var cachedBytes: Int { cachedBytesValue }
    var lastFetchedAt: Date? { activeSnapshot?.fetchedAt ?? diagnostics.lastRequestAt }
    var sourceUpdatedAt: Date? { activeSnapshot?.osmBase ?? diagnostics.sourceUpdatedAt }
    var isPartialCoverage: Bool { state == .partial || activeSnapshot?.isPartialCoverage == true }

    var statusTitle: String {
        switch state {
        case .disabled: String(localized: "Radar layer is off")
        case .consentRequired: String(localized: "Radar data consent required")
        case .idle: String(localized: "Radar layer ready")
        case .loading: isSlowLoading
            ? String(localized: "Loading takes longer")
            : String(localized: "Loading mapped cameras…")
        case .available: String(localized: "Mapped cameras available")
        case .partial: String(localized: "Data covers part of this area")
        case .empty: String(localized: "No mapped cameras in this area")
        case .stale: String(localized: "Showing older radar data")
        case .unavailable: String(localized: "Radar data is unavailable right now")
        case .regionRestricted: String(localized: "Radar display is restricted in this area")
        case .regionUnknown: String(localized: "The map region could not be verified")
        case .zoomIn: String(localized: "Zoom in to see mapped cameras")
        }
    }

    /// True when the running load exceeded the interface deadline. The layer keeps the cached
    /// batch and reports the delay instead of clearing the map.
    var isSlowLoading: Bool {
        guard state == .loading, let started = diagnostics.lastRequestAt else { return false }
        return clock().timeIntervalSince(started) > Self.slowLoadingThreshold
    }

    func configure(options: NavigationSettings.RoadValues, hasConsent: Bool) {
        let enabledChanged = options.radarMapEnabled != self.options.radarMapEnabled
        let consentChanged = hasConsent != self.hasConsent
        self.options = options
        self.hasConsent = hasConsent
        diagnostics.enabled = options.radarMapEnabled
        diagnostics.consent = hasConsent

        guard options.radarMapEnabled else {
            cancel()
            state = .disabled
            recomputeVisibleMarkers()
            return
        }
        guard hasConsent else {
            cancel()
            markers = []
            activeSnapshot = nil
            snapshots.removeAll()
            state = .consentRequired
            recomputeVisibleMarkers()
            return
        }
        if state == .disabled || state == .consentRequired || enabledChanged || consentChanged {
            state = markers.isEmpty ? .idle : (activeSnapshot?.isPartialCoverage == true ? .partial : .available)
            recomputeVisibleMarkers()
        }
        if (enabledChanged || consentChanged), let lastViewport {
            update(lastViewport)
        }
    }

    /// Debounced viewport acquisition. Only a bounded box is requested and only after the map has
    /// settled; GPS updates and gestures never trigger one request per update.
    func update(_ viewport: RadarViewport) {
        lastViewport = viewport
        guard options.radarMapEnabled else {
            cancel()
            state = .disabled
            recomputeVisibleMarkers()
            return
        }
        guard hasConsent else {
            cancel()
            markers = []
            activeSnapshot = nil
            state = .consentRequired
            recomputeVisibleMarkers()
            return
        }
        let country = regions.country(at: viewport.center)
        diagnostics.country = country
        diagnostics.policy = JurisdictionPolicy.decision(in: country).rawValue
        guard let country else {
            cancel()
            markers = []
            activeSnapshot = nil
            lastRequest = nil
            state = .regionUnknown
            diagnostics.phase = "regionUnknown"
            recomputeVisibleMarkers()
            return
        }
        guard JurisdictionPolicy.permitsMappedEnforcement(in: country) else {
            cancel()
            markers = []
            activeSnapshot = nil
            lastRequest = nil
            state = .regionRestricted
            diagnostics.phase = "regionRestricted"
            recomputeVisibleMarkers()
            return
        }
        if viewport.latitudeSpan > 0.8 || viewport.longitudeSpan > 1.2 {
            cancel()
            state = .zoomIn
            diagnostics.phase = "zoomIn"
            recomputeVisibleMarkers()
            return
        }
        guard let bounds = viewport.requestBounds() else {
            cancel()
            markers = []
            activeSnapshot = nil
            state = .unavailable
            diagnostics.phase = "invalidBounds"
            recomputeVisibleMarkers()
            return
        }

        let now = clock()
        let request = RadarRequest(bounds: bounds)
        let partial = viewport.isPartiallyBounded

        // Check whether an already-loaded snapshot covers the full requested bounds.
        // If so, cancel any superseded pending/in-flight work (fixes A -> B -> A race) and restore it.
        if let covering = bestCoveringSnapshot(for: bounds, now: now) {
            // A running request for the same logical area must not be cancelled: it is the
            // refresh for exactly this viewport and its result is newer than the cached batch.
            // A pending request for a different area is superseded and has to go.
            let runningCovers = lastRequest.map { $0.bounds.covers(bounds) } ?? false
            let pendingIsDifferent = pendingRequest.map { $0.cacheKey != covering.cacheKey } ?? false
            if !runningCovers || pendingIsDifferent {
                cancel()
            }
            applySnapshot(covering, partial: partial, now: now)
            return
        }

        // Clear markers only when the active snapshot no longer intersects the requested viewport.
        if let existing = activeSnapshot, !existing.bounds.intersects(bounds) {
            markers = []
            activeSnapshot = nil
            recomputeVisibleMarkers()
        }
        schedule(request, partial: partial)
        prefetchFromDiskCache(request, partial: partial)
    }

    func refresh() {
        cancel()
        if let lastRequest {
            snapshots.removeValue(forKey: lastRequest.cacheKey)
        }
        if let activeKey = activeSnapshot?.cacheKey {
            snapshots.removeValue(forKey: activeKey)
        }
        activeSnapshot = nil
        lastRequest = nil
        autoRetryScheduledForRequest = nil
        automaticRetryCount = 0
        guard let lastViewport else { return }
        update(lastViewport)
    }

    func clearCache() async {
        cancel()
        await provider.clear()
        cachedBytesValue = 0
        markers = []
        activeSnapshot = nil
        snapshots.removeAll()
        lastRequest = nil
        autoRetryScheduledForRequest = nil
        automaticRetryCount = 0
        state = options.radarMapEnabled ? (hasConsent ? .idle : .consentRequired) : .disabled
        diagnostics.phase = "cleared"
        recomputeVisibleMarkers()
        if let lastViewport, options.radarMapEnabled, hasConsent {
            update(lastViewport)
        }
    }

    func loadCacheBytes() async {
        cachedBytesValue = await provider.cachedBytes()
    }

    private func bestCoveringSnapshot(for bounds: RadarBounds, now: Date) -> RadarViewportSnapshot? {
        if let current = activeSnapshot,
           now.timeIntervalSince(current.fetchedAt) < RadarRepository.memoryLifetime,
           current.bounds.covers(bounds) {
            return current
        }
        return snapshots.values
            .filter {
                now.timeIntervalSince($0.fetchedAt) < RadarRepository.memoryLifetime &&
                    $0.bounds.covers(bounds)
            }
            .max(by: { $0.fetchedAt < $1.fetchedAt })
    }

    private func applySnapshot(_ snapshot: RadarViewportSnapshot, partial: Bool, now: Date) {
        activeSnapshot = snapshot
        markers = snapshot.markers
        lastRequest = RadarRequest(bounds: snapshot.bounds)
        diagnostics.source = snapshot.source
        diagnostics.receivedElements = snapshot.receivedElements
        diagnostics.parsedCandidates = snapshot.parsedCandidates
        diagnostics.deduplicated = snapshot.deduplicatedCount
        diagnostics.rejected = snapshot.rejectedCount
        diagnostics.sourceUpdatedAt = snapshot.osmBase
        diagnostics.lastRequestAt = snapshot.fetchedAt
        diagnostics.lastError = nil

        let isFresh = now.timeIntervalSince(snapshot.osmBase) <= RadarRepository.sourceLifetime
        if !isFresh {
            state = .stale
            diagnostics.phase = "stale"
        } else if snapshot.markers.isEmpty {
            state = .empty
            diagnostics.phase = "empty"
        } else if partial || snapshot.isPartialCoverage {
            state = .partial
            diagnostics.phase = "partial"
        } else {
            state = .available
            diagnostics.phase = "available"
        }
        recomputeVisibleMarkers()
    }

    private func schedule(_ request: RadarRequest, partial: Bool) {
        if request == pendingRequest && debounceTask != nil { return }
        if request == lastRequest && requestTask != nil { return }

        debounceTask?.cancel()
        requestTask?.cancel()
        cooldownRetryTask?.cancel()
        requestTask = nil
        cooldownRetryTask = nil
        pendingRequest = request
        automaticRetryCount = 0
        autoRetryScheduledForRequest = nil
        generation = UUID()
        let token = generation
        let delayNs = debounceNanoseconds
        debounceTask = Task { [weak self] in
            if delayNs > 0 {
                do { try await Task.sleep(nanoseconds: delayNs) } catch { return }
            }
            guard let self, !Task.isCancelled, self.generation == token else { return }
            self.pendingRequest = nil
            self.start(request, partial: partial, token: token)
        }
    }

    /// Cold start: paint the layer from the on-disk cache without waiting for the network.
    /// The cached batch is only used when it still covers the requested bounds and its source
    /// timestamp is inside the freshness window. A fresher network result always wins.
    private func prefetchFromDiskCache(_ request: RadarRequest, partial: Bool) {
        guard activeSnapshot == nil, markers.isEmpty else { return }
        let provider = provider
        let token = generation
        Task { [weak self] in
            guard let cached = await provider.cachedResult(for: request) else { return }
            guard let self,
                  self.generation == token,
                  self.options.radarMapEnabled, self.hasConsent else { return }
            // A network response that already arrived is newer than the cached batch.
            if let active = self.activeSnapshot, active.fetchedAt >= cached.fetchedAt { return }
            let snapshot = RadarViewportSnapshot(
                cacheKey: request.cacheKey,
                bounds: request.bounds,
                markers: cached.markers,
                fetchedAt: cached.fetchedAt,
                osmBase: cached.osmBase,
                source: cached.source,
                isPartialCoverage: partial,
                receivedElements: cached.receivedElements,
                parsedCandidates: cached.parsedCandidates,
                deduplicatedCount: cached.deduplicatedCount,
                rejectedCount: cached.rejectedCount
            )
            self.storeSnapshot(snapshot)
            self.applySnapshot(snapshot, partial: partial, now: self.clock())
        }
    }

    private func start(_ request: RadarRequest, partial: Bool, token: UUID) {
        guard options.radarMapEnabled, hasConsent else { return }
        lastRequest = request
        state = .loading
        diagnostics.phase = "loading"
        diagnostics.source = "OpenStreetMap Overpass"
        diagnostics.lastError = nil
        diagnostics.lastRequestAt = clock()
        let provider = provider
        let signpostID = NovaSignposts.radar.makeSignpostID()
        let interval = NovaSignposts.radar.beginInterval("RadarLoad", id: signpostID)
        requestTask = Task { [weak self] in
            defer { NovaSignposts.radar.endInterval("RadarLoad", interval) }
            do {
                let result = try await provider.load(request)
                try Task.checkCancellation()
                guard let self, self.generation == token, self.options.radarMapEnabled, self.hasConsent else { return }
                self.accept(result, request: request, partial: partial, now: self.clock())
            } catch is CancellationError {
                return
            } catch {
                guard let self, self.generation == token, self.options.radarMapEnabled, self.hasConsent else { return }
                await self.fail(error, request: request, partial: partial, token: token)
            }
        }
    }

    private func accept(_ result: RadarFetchResult, request: RadarRequest, partial: Bool, now: Date) {
        // Border safety: exclude any marker whose own coordinate falls inside a restricted/unpermitted country.
        let permittedMarkers = result.markers.filter { marker in
            guard let markerCountry = regions.country(at: marker.point) else { return false }
            return JurisdictionPolicy.permitsMappedEnforcement(in: markerCountry)
        }
        let snapshot = RadarViewportSnapshot(
            cacheKey: request.cacheKey,
            bounds: request.bounds,
            markers: permittedMarkers,
            fetchedAt: result.fetchedAt,
            osmBase: result.osmBase,
            source: result.source,
            isPartialCoverage: partial,
            receivedElements: result.receivedElements,
            parsedCandidates: result.parsedCandidates,
            deduplicatedCount: result.deduplicatedCount,
            rejectedCount: result.rejectedCount + (result.markers.count - permittedMarkers.count)
        )
        storeSnapshot(snapshot)
        autoRetryScheduledForRequest = nil
        automaticRetryCount = 0
        requestTask = nil
        applySnapshot(snapshot, partial: partial, now: now)
    }

    private func fail(_ error: Error, request: RadarRequest, partial: Bool, token: UUID) async {
        requestTask = nil
        let now = clock()
        let hasCoveringSnapshot = activeSnapshot.map { $0.bounds.covers(request.bounds) } ?? false
        // Usable points that stay on the map during a refresh are shown as stale, never as
        // a hard failure that empties the layer.
        let hasVisibleMarkers = !markers.isEmpty

        guard let dataError = error as? RadarDataError else {
            state = (hasCoveringSnapshot || hasVisibleMarkers) ? .stale : .unavailable
            diagnostics.phase = "unavailable"
            diagnostics.lastError = diagnostics.phase
            recomputeVisibleMarkers()
            return
        }
        switch dataError {
        case .stale:
            state = .stale
            diagnostics.phase = "stale"
        case .busy, .deferred:
            // Never report .available unless we hold a genuinely fresh snapshot covering this viewport.
            if let snapshot = activeSnapshot, hasCoveringSnapshot {
                let fresh = now.timeIntervalSince(snapshot.osmBase) <= RadarRepository.sourceLifetime &&
                    now.timeIntervalSince(snapshot.fetchedAt) < RadarRepository.memoryLifetime
                state = fresh ? (snapshot.isPartialCoverage ? .partial : .available) : .stale
            } else {
                state = hasVisibleMarkers ? .stale : .unavailable
            }
            diagnostics.phase = "deferred"
            await scheduleAutomaticRetry(request, partial: partial, token: token)
        case .http(let status):
            state = (hasCoveringSnapshot || hasVisibleMarkers) ? .stale : .unavailable
            diagnostics.phase = "http\(status)"
            // A rate-limited or temporarily unavailable service is a transient state. The
            // retry waits for the provider's real cooldown instead of burning the budget.
            if [429, 503, 504].contains(status) {
                await scheduleAutomaticRetry(request, partial: partial, token: token)
            }
        case .invalidData, .oversized:
            state = (hasCoveringSnapshot || hasVisibleMarkers) ? .stale : .unavailable
            diagnostics.phase = "invalidData"
        }
        diagnostics.lastError = diagnostics.phase
        recomputeVisibleMarkers()
    }

    /// Schedules a bounded automatic retry for a transient provider state.
    ///
    /// The retry waits for the provider's real `nextAllowedRequestDate`, so a long
    /// `Retry-After` is honoured instead of being consumed by an early attempt that would
    /// only fail again. The budget is finite and no host rotation is used.
    private func scheduleAutomaticRetry(_ request: RadarRequest, partial: Bool, token: UUID) async {
        guard automaticRetryCount < Self.maximumAutomaticRetries else { return }
        guard autoRetryScheduledForRequest != request else { return }
        autoRetryScheduledForRequest = request
        automaticRetryCount += 1
        let nextAllowed = await provider.nextAllowedRequestDate()
        let waitSeconds = nextAllowed.map { max(0.05, min(300.0, $0.timeIntervalSince(clock()))) } ?? 2.0
        cooldownRetryTask?.cancel()
        cooldownRetryTask = Task { [weak self] in
            let ns = UInt64(waitSeconds * 1_000_000_000)
            do { try await Task.sleep(nanoseconds: ns) } catch { return }
            guard let self, !Task.isCancelled, self.generation == token,
                  self.options.radarMapEnabled, self.hasConsent else { return }
            // The attempt is released so a further transient failure can use the next
            // slot of the bounded retry budget.
            self.autoRetryScheduledForRequest = nil
            self.start(request, partial: partial, token: token)
        }
    }

    private func storeSnapshot(_ snapshot: RadarViewportSnapshot) {
        snapshots[snapshot.cacheKey] = snapshot
        while snapshots.count > Self.maxSnapshots {
            if let oldest = snapshots.min(by: { $0.value.fetchedAt < $1.value.fetchedAt })?.key {
                snapshots.removeValue(forKey: oldest)
            } else {
                break
            }
        }
    }

    private func recomputeVisibleMarkers() {
        guard isEnabled, hasConsent, state != .zoomIn, state != .regionRestricted, state != .regionUnknown else {
            visibleMarkers = []
            diagnostics.visibleMarkers = 0
            return
        }
        if markers.count <= 160 {
            visibleMarkers = markers
            diagnostics.visibleMarkers = markers.count
            return
        }
        let center = lastViewport?.center
        let sorted = markers.sorted { lhs, rhs in
            guard let center else { return lhs.id < rhs.id }
            return lhs.point.distance(to: center) < rhs.point.distance(to: center)
        }
        var capped = Array(sorted.prefix(160))
        if let selectedID = selectedMarkerID,
           !capped.contains(where: { $0.id == selectedID }),
           let selected = markers.first(where: { $0.id == selectedID }) {
            capped.removeLast()
            capped.append(selected)
        }
        visibleMarkers = capped
        diagnostics.visibleMarkers = capped.count
    }

    private func cancel() {
        debounceTask?.cancel()
        debounceTask = nil
        pendingRequest = nil
        requestTask?.cancel()
        requestTask = nil
        cooldownRetryTask?.cancel()
        cooldownRetryTask = nil
        generation = UUID()
    }
}
