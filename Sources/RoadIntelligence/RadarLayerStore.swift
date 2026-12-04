import Foundation
import Observation

enum RadarLayerState: String, Equatable, Sendable {
    case disabled
    case consentRequired
    case idle
    case loading
    case available
    case empty
    case filteredOut
    case stale
    case unavailable
    case regionRestricted
    case regionUnknown
    case zoomIn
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
    private(set) var diagnostics = RadarLayerDiagnostics()

    private(set) var options = NavigationSettings.RoadValues()
    private(set) var hasConsent = false

    @ObservationIgnored private let provider: any RadarDataProviding
    @ObservationIgnored private let regions = RoadRegionIndex()
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var requestTask: Task<Void, Never>?
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var lastViewport: RadarViewport?
    @ObservationIgnored private var lastRequest: RadarRequest?
    @ObservationIgnored private var lastResultAt: Date?
    @ObservationIgnored private var cachedBytesValue = 0

    init(provider: (any RadarDataProviding)? = nil) {
        self.provider = provider ?? RadarRepository()
    }

    var isEnabled: Bool { options.radarMapEnabled }
    var isConsentRequired: Bool { options.radarMapEnabled && !hasConsent }
    var cachedBytes: Int { cachedBytesValue }

    var visibleMarkers: [RadarEnforcementMarker] {
        let filtered = markers.filter { options.cameraEnabled($0.kind) }
        guard filtered.count > 160 else { return filtered }
        let center = lastViewport?.center
        return Array(filtered.sorted {
            guard let center else { return $0.id < $1.id }
            return $0.point.distance(to: center) < $1.point.distance(to: center)
        }.prefix(160))
    }

    var statusTitle: String {
        switch state {
        case .disabled: String(localized: "Radar layer off")
        case .consentRequired: String(localized: "Radar data consent required")
        case .idle: String(localized: "Radar layer ready")
        case .loading: String(localized: "Loading mapped cameras")
        case .available: String(localized: "Mapped cameras available")
        case .empty: String(localized: "No mapped cameras in this area")
        case .filteredOut: String(localized: "Camera categories are off")
        case .stale: String(localized: "Mapped camera data is stale")
        case .unavailable: String(localized: "Mapped cameras unavailable")
        case .regionRestricted: String(localized: "Radar layer restricted here")
        case .regionUnknown: String(localized: "Radar layer needs a confirmed region")
        case .zoomIn: String(localized: "Zoom in to load mapped cameras")
        }
    }

    func configure(options: NavigationSettings.RoadValues, hasConsent: Bool) {
        let categoryChanged = options.fixedCameras != self.options.fixedCameras
            || options.redLightCameras != self.options.redLightCameras
            || options.averageSpeedZones != self.options.averageSpeedZones
            || options.mobileCameras != self.options.mobileCameras
        let enabledChanged = options.radarMapEnabled != self.options.radarMapEnabled
        let consentChanged = hasConsent != self.hasConsent
        self.options = options
        self.hasConsent = hasConsent
        diagnostics.enabled = options.radarMapEnabled
        diagnostics.consent = hasConsent

        guard options.radarMapEnabled else {
            cancel()
            state = .disabled
            return
        }
        guard hasConsent else {
            cancel()
            state = .consentRequired
            return
        }
        if state == .disabled || state == .consentRequired || enabledChanged || consentChanged || categoryChanged {
            state = markers.isEmpty ? .idle : (visibleMarkers.isEmpty ? .filteredOut : .available)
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
            state = .disabled
            return
        }
        guard hasConsent else {
            state = .consentRequired
            return
        }
        let country = regions.country(at: viewport.center)
        diagnostics.country = country
        diagnostics.policy = JurisdictionPolicy.decision(in: country).rawValue
        guard let country else {
            cancel()
            markers = []
            state = .regionUnknown
            diagnostics.phase = "regionUnknown"
            return
        }
        guard JurisdictionPolicy.permitsMappedEnforcement(in: country) else {
            cancel()
            markers = []
            state = .regionRestricted
            diagnostics.phase = "regionRestricted"
            diagnostics.visibleMarkers = 0
            return
        }
        if viewport.latitudeSpan > 0.8 || viewport.longitudeSpan > 1.2 {
            cancel()
            state = .zoomIn
            diagnostics.phase = "zoomIn"
            return
        }
        guard let bounds = viewport.requestBounds() else {
            state = .unavailable
            diagnostics.phase = "invalidBounds"
            return
        }
        let request = RadarRequest(bounds: bounds)
        if let previous = lastRequest,
           let lastResultAt,
           Date().timeIntervalSince(lastResultAt) < RadarRepository.memoryLifetime,
           previous.bounds.contains(viewport.center) {
            state = markers.isEmpty ? .empty : (visibleMarkers.isEmpty ? .filteredOut : .available)
            diagnostics.visibleMarkers = visibleMarkers.count
            return
        }
        if request == lastRequest,
           let lastResultAt,
           Date().timeIntervalSince(lastResultAt) < RadarRepository.memoryLifetime {
            state = markers.isEmpty ? .empty : (visibleMarkers.isEmpty ? .filteredOut : .available)
            diagnostics.visibleMarkers = visibleMarkers.count
            return
        }
        schedule(request)
    }

    func refresh() {
        lastRequest = nil
        lastResultAt = nil
        guard let lastViewport else { return }
        update(lastViewport)
    }

    func clearCache() async {
        cancel()
        await provider.clear()
        cachedBytesValue = 0
        markers = []
        lastRequest = nil
        lastResultAt = nil
        state = .idle
        diagnostics.phase = "cleared"
        if let lastViewport { update(lastViewport) }
    }

    func loadCacheBytes() async {
        cachedBytesValue = await provider.cachedBytes()
    }

    private func schedule(_ request: RadarRequest) {
        guard request != lastRequest else { return }
        debounceTask?.cancel()
        requestTask?.cancel()
        requestTask = nil
        generation = UUID()
        let token = generation
        debounceTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(450)) } catch { return }
            guard let self, !Task.isCancelled, self.generation == token else { return }
            self.start(request, token: token)
        }
    }

    private func start(_ request: RadarRequest, token: UUID) {
        lastRequest = request
        state = .loading
        diagnostics.phase = "loading"
        diagnostics.source = "OpenStreetMap Overpass"
        diagnostics.lastError = nil
        diagnostics.lastRequestAt = Date()
        let provider = provider
        requestTask = Task { [weak self] in
            do {
                let result = try await provider.load(request)
                try Task.checkCancellation()
                guard let self, self.generation == token else { return }
                self.accept(result, now: Date())
            } catch is CancellationError {
                return
            } catch {
                guard let self, self.generation == token else { return }
                self.fail(error)
            }
        }
    }

    private func accept(_ result: RadarFetchResult, now: Date) {
        markers = result.markers
        lastResultAt = now
        diagnostics.source = result.source
        diagnostics.receivedElements = result.receivedElements
        diagnostics.parsedCandidates = result.parsedCandidates
        diagnostics.deduplicated = result.deduplicatedCount
        diagnostics.rejected = result.rejectedCount
        diagnostics.sourceUpdatedAt = result.osmBase
        diagnostics.lastRequestAt = result.fetchedAt
        diagnostics.visibleMarkers = visibleMarkers.count
        diagnostics.phase = result.markers.isEmpty ? "empty" : "available"
        if now.timeIntervalSince(result.osmBase) > RadarRepository.sourceLifetime {
            state = .stale
        } else if result.markers.isEmpty {
            state = .empty
        } else if visibleMarkers.isEmpty {
            state = .filteredOut
            diagnostics.phase = "filteredOut"
        } else {
            state = .available
        }
        requestTask = nil
    }

    private func fail(_ error: Error) {
        requestTask = nil
        guard let dataError = error as? RadarDataError else {
            state = .unavailable
            diagnostics.phase = "unavailable"
            diagnostics.lastError = diagnostics.phase
            diagnostics.visibleMarkers = visibleMarkers.count
            return
        }
        switch dataError {
        case .stale:
            state = .stale
            diagnostics.phase = "stale"
        case .busy, .deferred:
            state = markers.isEmpty ? .unavailable : .available
            diagnostics.phase = "deferred"
        case .http(let status):
            state = .unavailable
            diagnostics.phase = "http\(status)"
        case .invalidData, .oversized:
            state = .unavailable
            diagnostics.phase = "invalidData"
        }
        diagnostics.lastError = diagnostics.phase
        diagnostics.visibleMarkers = visibleMarkers.count
    }

    private func cancel() {
        debounceTask?.cancel()
        debounceTask = nil
        requestTask?.cancel()
        requestTask = nil
        generation = UUID()
    }
}
