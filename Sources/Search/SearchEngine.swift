import Foundation
import MapKit
import Observation
import OSLog

/// Anonymized Search Engine 3.0 telemetry snapshot (zero raw queries, zero addresses, zero exact GPS).
struct SearchDiagnosticsSnapshot: Equatable, Encodable, Sendable {
    var entryPoint: SearchEntryPoint? = nil
    var action: SearchActionKind? = nil
    var committedCategory: String? = nil
    var generation: Int = 0
    var autocompleteCancelled: Int = 0
    var intent: SearchIntentKind? = nil
    var returnedProviders: [String] = []
    var rawResultCount: Int = 0
    var uniqueResultCount: Int = 0
    var categoryFilteredCount: Int = 0
    var locallyRelevantCount: Int = 0
    var rejectedDistantCount: Int = 0
    var cameraTargetCount: Int = 0
    var visibleMarkerCount: Int = 0
    var filteredOutlierCount: Int = 0
    var cameraStrategy: SearchCameraStrategy = .keepCurrent
    var zoomReason: String = "idle"
    var requestState: String = "idle"
    var activeFallback: String? = nil
    var processingDurationMs: Int? = nil
    var providerCallCount: Int = 0
    var cacheHit: Bool = false
    var cacheEntryCount: Int = 0
}

enum SearchFailureReason: Equatable, Sendable {
    case unavailable
    case throttled
    case offline
    case categoriesDisabled
}

@MainActor @Observable
final class SearchEngine {
    enum State {
        case idle, typing, suggesting, loading, results([PlaceResult]), empty, failed
    }

    struct ResultBatch {
        let id = UUID()
        let places: [PlaceResult]
        let parsed: ParsedSearchQuery?
        let partition: SearchSpatialPartition?
        let cameraDecision: SearchCameraDecision?
        let inVisibleAreaSearch: Bool
    }

    private struct CacheEntry {
        let rawCount: Int
        let places: [PlaceResult]
        let fallback: String?
        let storedAt: Date
        var lastAccessed: Date
    }

    @ObservationIgnored let provider: any PlaceSearchProvider
    @ObservationIgnored private var suggestionTask: Task<Void, Never>?
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    @ObservationIgnored private var requestID = UUID()
    @ObservationIgnored private var lastQuery: SearchQuery?
    @ObservationIgnored private var lastScope = false
    @ObservationIgnored private var lastTextSignature: (text: String, lat: Double, lon: Double, latSpan: Double, lonSpan: Double, scoped: Bool, config: String)?
    @ObservationIgnored private var queryCache: [String: CacheEntry] = [:]
    @ObservationIgnored private static let cacheTTL: TimeInterval = 180
    @ObservationIgnored private static let maxCacheEntries = 40
    @ObservationIgnored private static let maxCachedPlacesPerEntry = 60

    /// Monotonic request generation. Every reset creates a new generation; late callbacks from an
    /// older generation are ignored. This is the single authority for stale-work rejection.
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var autocompleteCancelledCount = 0
    @ObservationIgnored private var pendingEntryPoint: SearchEntryPoint?
    @ObservationIgnored private var pendingAction: SearchActionKind?

    var query = ""
    var inVisibleRegion = false
    private(set) var suggestions: [PlaceSuggestion] = []
    private(set) var state: State = .idle
    private(set) var failureReason: SearchFailureReason = .unavailable
    private(set) var batch: ResultBatch?
    private(set) var diagnostics = SearchDiagnosticsSnapshot()

    init(provider: any PlaceSearchProvider) {
        self.provider = provider
    }

    var places: [PlaceResult] { batch?.places ?? [] }
    var partition: SearchSpatialPartition? { batch?.partition }
    var lastCameraDecision: SearchCameraDecision? { batch?.cameraDecision }
    var lastScopedSearch: Bool { lastScope }

    var canSearchArea: Bool {
        guard batch != nil, let lastQuery else { return false }
        switch lastQuery {
        case .category, .text: return true
        case .suggestion: return false
        }
    }

    func updateVisibleMarkerCount(_ count: Int) {
        let safe = max(0, count)
        if diagnostics.visibleMarkerCount != safe {
            diagnostics.visibleMarkerCount = safe
        }
    }

    var currentGeneration: Int { generation }

    func cancelActiveWork() {
        resetWork()
    }

    func providerPreferenceChanged() {
        queryCache.removeAll()
        lastTextSignature = nil
        pendingEntryPoint = .providerChange
        pendingAction = .providerChange
        if case .loading = state {
            resetWork()
            state = places.isEmpty ? .idle : .results(places)
            diagnostics.requestState = places.isEmpty ? "idle" : "results"
        } else {
            resetWork()
            diagnostics.entryPoint = .providerChange
            diagnostics.action = .providerChange
            diagnostics.autocompleteCancelled = autocompleteCancelledCount
            diagnostics.cacheEntryCount = 0
        }
    }

    /// Explicit committed category action. The display text is assigned without entering the
    /// user-typing path, so no autocomplete request can be started and no focus timing is involved.
    func submitCategory(
        _ category: PlaceCategory,
        region: MKCoordinateRegion,
        userLocation: GeoPoint? = nil,
        inVisibleRegion: Bool = false,
        entryPoint: SearchEntryPoint
    ) {
        query = category.displayTitle
        lastTextSignature = nil
        lastQuery = nil
        run(
            .category(category),
            region: region,
            userLocation: userLocation,
            inArea: inVisibleRegion,
            retainingResults: false,
            bypassCache: false,
            entryPoint: entryPoint,
            action: .category
        )
    }

    /// The only path from a TextField edit into autocomplete. Programmatic display-text changes
    /// (category submission, clear, installed batch) never call this method.
    func userEditedQuery(_ text: String, region: MKCoordinateRegion) {
        guard text != query else { return }
        query = text
        queryChanged(region: region)
    }

    func queryChanged(region: MKCoordinateRegion) {
        resetWork()
        pendingEntryPoint = .textField
        pendingAction = .textEdit
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        batch = nil
        lastQuery = nil
        state = text.isEmpty ? .idle : .typing
        diagnostics = SearchDiagnosticsSnapshot(
            entryPoint: .textField,
            action: .textEdit,
            generation: generation,
            autocompleteCancelled: autocompleteCancelledCount,
            requestState: text.isEmpty ? "idle" : "typing",
            cacheEntryCount: queryCache.count
        )
        guard text.count >= 2, GeoPoint.parse(text) == nil else { return }
        let id = requestID
        let restrictToRegion = inVisibleRegion
        suggestionTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(260)) } catch { return }
            guard let self, self.requestID == id else { return }
            self.provider.suggest(text, region: region, inVisibleRegion: restrictToRegion) { [weak self] suggestions in
                guard let self, self.requestID == id else { return }
                self.suggestions = suggestions
                self.state = suggestions.isEmpty ? .typing : .suggesting
                self.diagnostics.requestState = suggestions.isEmpty ? "typing" : "suggesting"
            }
        }
    }

    func run(
        _ query: SearchQuery,
        region: MKCoordinateRegion,
        userLocation: GeoPoint? = nil,
        inArea: Bool = false,
        retainingResults: Bool = false,
        bypassCache: Bool = false,
        entryPoint: SearchEntryPoint = .programmatic,
        action: SearchActionKind? = nil,
        bypassLocalFilter: Bool = false
    ) {
        let restrictToRegion = inArea || inVisibleRegion
        let providerSignature = provider.providerConfigurationSignature
        if case .category = query, provider.isCategorySearchDisabled {
            resetWork()
            pendingEntryPoint = entryPoint
            pendingAction = action ?? .category
            batch = nil
            lastQuery = query
            lastScope = restrictToRegion
            lastTextSignature = nil
            failureReason = .categoriesDisabled
            state = .failed
            diagnostics = SearchDiagnosticsSnapshot(
                entryPoint: entryPoint,
                action: pendingAction,
                committedCategory: Self.category(of: query),
                generation: generation,
                autocompleteCancelled: autocompleteCancelledCount,
                intent: SearchIntentParser.parse(query, inVisibleRegion: restrictToRegion).intent,
                requestState: "categoriesDisabled",
                providerCallCount: 0,
                cacheHit: false,
                cacheEntryCount: queryCache.count
            )
            return
        }
        if case let .text(rawText) = query {
            let normalized = rawText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let prev = lastTextSignature,
               prev.text == normalized,
               prev.scoped == restrictToRegion,
               prev.config == providerSignature,
               abs(prev.lat - region.center.latitude) < 0.0005,
               abs(prev.lon - region.center.longitude) < 0.0005,
               abs(prev.latSpan - region.span.latitudeDelta) < 0.005,
               abs(prev.lonSpan - region.span.longitudeDelta) < 0.005,
               case .loading = state {
                return
            }
            lastTextSignature = (normalized, region.center.latitude, region.center.longitude,
                                 region.span.latitudeDelta, region.span.longitudeDelta,
                                 restrictToRegion, providerSignature)
        } else {
            lastTextSignature = nil
        }
        resetWork()
        pendingEntryPoint = entryPoint
        pendingAction = action ?? Self.defaultAction(for: query, inArea: restrictToRegion)
        if !retainingResults { batch = nil }
        lastQuery = query
        lastScope = restrictToRegion
        failureReason = .unavailable
        state = .loading
        diagnostics = SearchDiagnosticsSnapshot(
            entryPoint: entryPoint,
            action: pendingAction,
            committedCategory: Self.category(of: query),
            generation: generation,
            autocompleteCancelled: autocompleteCancelledCount,
            requestState: "loading",
            cacheEntryCount: queryCache.count
        )

        let initialParsed = SearchIntentParser.parse(query, inVisibleRegion: restrictToRegion)
        let anchorLocation = Self.anchorLocation(for: query, userLocation: userLocation)
        let cacheKey = Self.makeCacheKey(
            query: query,
            region: region,
            inVisibleRegion: restrictToRegion,
            providerSignature: providerSignature
        )
        let now = Date()
        if !bypassCache, var cached = queryCache[cacheKey], now.timeIntervalSince(cached.storedAt) < Self.cacheTTL {
            cached.lastAccessed = now
            queryCache[cacheKey] = cached
            finalizeBatch(
                rawCount: cached.rawCount,
                uniquePlaces: cached.places,
                initialParsed: initialParsed,
                region: region,
                userLocation: anchorLocation,
                inArea: restrictToRegion,
                fallback: cached.fallback,
                durationMs: 0,
                providerCallCount: 0,
                cacheHit: true,
                bypassLocalFilter: bypassLocalFilter
            )
            return
        }

        let id = requestID
        let clock = ContinuousClock()
        let start = clock.now
        let signpostID = NovaSignposts.search.makeSignpostID()
        let interval = NovaSignposts.search.beginInterval("SearchRun", id: signpostID)
        searchTask = Task { [weak self] in
            defer { NovaSignposts.search.endInterval("SearchRun", interval) }
            guard let self, !Task.isCancelled else { return }
            do {
                let outcome = try await self.provider.execute(for: query, region: region, inVisibleRegion: restrictToRegion)
                guard !Task.isCancelled, self.requestID == id else { return }
                let unique = PlaceResult.unique(outcome.places)
                let elapsed = start.duration(to: clock.now)
                let durationMs = max(0, Int(elapsed.components.seconds * 1_000 + elapsed.components.attoseconds / 1_000_000_000_000_000))
                self.storeInCache(
                    key: cacheKey,
                    rawCount: outcome.places.count,
                    places: Array(unique.prefix(Self.maxCachedPlacesPerEntry)),
                    fallback: outcome.fallbackUsed
                )
                self.finalizeBatch(
                    rawCount: outcome.places.count,
                    uniquePlaces: unique,
                    initialParsed: initialParsed,
                    region: region,
                    userLocation: anchorLocation,
                    inArea: restrictToRegion,
                    fallback: outcome.fallbackUsed,
                    durationMs: durationMs,
                    providerCallCount: outcome.providerCalls,
                    cacheHit: false,
                    bypassLocalFilter: bypassLocalFilter
                )
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled, self.requestID == id else { return }
                let failure = error as NSError
                if failure.domain == MKError.errorDomain, failure.code == MKError.Code.placemarkNotFound.rawValue {
                    self.finalizeBatch(
                        rawCount: 0,
                        uniquePlaces: [],
                        initialParsed: initialParsed,
                        region: region,
                        userLocation: anchorLocation,
                        inArea: restrictToRegion,
                        fallback: nil,
                        durationMs: nil,
                        providerCallCount: 1,
                        cacheHit: false,
                        bypassLocalFilter: bypassLocalFilter
                    )
                } else {
                    Diagnostics.search.error("Place search failed, error code \(failure.code, privacy: .public)")
                    self.failureReason = Self.classifyFailure(error)
                    self.state = .failed
                    self.diagnostics.requestState = self.failureReason == .throttled ? "throttled" : self.failureReason == .offline ? "offline" : "failed"
                    self.diagnostics.intent = initialParsed.intent
                }
            }
        }
    }

    func clear() {
        query = ""
        lastQuery = nil
        lastTextSignature = nil
        lastScope = false
        resetWork()
        batch = nil
        failureReason = .unavailable
        state = .idle
        diagnostics = SearchDiagnosticsSnapshot(
            entryPoint: .programmatic,
            action: .clear,
            generation: generation,
            autocompleteCancelled: autocompleteCancelledCount,
            requestState: "idle",
            cacheEntryCount: queryCache.count
        )
    }

    func repeatLast(
        region: MKCoordinateRegion,
        userLocation: GeoPoint? = nil,
        inArea: Bool = false,
        entryPoint: SearchEntryPoint = .searchRetry
    ) {
        guard let lastQuery else { return }
        run(lastQuery, region: region, userLocation: userLocation,
            inArea: inArea || lastScope, retainingResults: true, bypassCache: true,
            entryPoint: entryPoint,
            action: (inArea || lastScope) ? .areaSearch : .retry)
    }

    func searchWiderArea(from region: MKCoordinateRegion, userLocation: GeoPoint? = nil) {
        guard let lastQuery else { return }
        inVisibleRegion = false
        lastScope = false
        let expanded = SearchViewport.expandedRegion(from: region)
        run(lastQuery, region: expanded, userLocation: userLocation,
            inArea: false, retainingResults: false, bypassCache: true,
            entryPoint: .searchWiderArea, action: .widerArea, bypassLocalFilter: true)
    }

    func installResolvedBatch(
        _ places: [PlaceResult],
        queryText: String,
        region: MKCoordinateRegion? = nil,
        userLocation: GeoPoint? = nil
    ) {
        resetWork()
        pendingEntryPoint = .programmatic
        pendingAction = .suggestion
        query = queryText
        lastQuery = .text(queryText)
        let unique = PlaceResult.unique(places)
        let parsed = SearchIntentParser.parseText(queryText, inVisibleRegion: false)
        let targetRegion = region ?? MKCoordinateRegion(
            center: unique.first?.point.coordinate ?? CLLocationCoordinate2D(latitude: 49.82, longitude: 15.47),
            span: MKCoordinateSpan(latitudeDelta: 0.08, longitudeDelta: 0.08)
        )
        let contextCenter = SearchSpatialAnalyzer.resolveContextAnchor(viewport: targetRegion, userLocation: userLocation)
        let refined = SearchIntentParser.refine(parsed, with: unique, contextCenter: contextCenter)
        let partition = SearchSpatialAnalyzer.partition(
            results: unique, parsed: refined, viewport: targetRegion, userLocation: userLocation
        )
        let decision = SearchCameraController.planCamera(
            partition: partition, parsed: refined, currentRegion: targetRegion,
            movedWhileSearching: false, inVisibleAreaSearch: false
        )
        batch = ResultBatch(
            places: unique, parsed: refined, partition: partition,
            cameraDecision: decision, inVisibleAreaSearch: false
        )
        state = unique.isEmpty ? .empty : .results(unique)
        diagnostics = SearchDiagnosticsSnapshot(
            entryPoint: .programmatic,
            action: .suggestion,
            committedCategory: refined.matchedCategory?.rawValue,
            generation: generation,
            autocompleteCancelled: autocompleteCancelledCount,
            intent: refined.intent,
            returnedProviders: Set(unique.map(\.provider.displayName)).sorted(),
            rawResultCount: places.count,
            uniqueResultCount: unique.count,
            categoryFilteredCount: unique.count,
            locallyRelevantCount: partition.localCount,
            cameraTargetCount: partition.cameraTargets.count,
            visibleMarkerCount: diagnostics.visibleMarkerCount,
            filteredOutlierCount: partition.filteredOutlierCount,
            cameraStrategy: decision.strategy,
            zoomReason: decision.reason,
            requestState: unique.isEmpty ? "empty" : "results",
            activeFallback: nil,
            processingDurationMs: nil,
            cacheHit: false,
            cacheEntryCount: queryCache.count
        )
    }

    private static func classifyFailure(_ error: Error) -> SearchFailureReason {
        if let issue = error as? RoutingIssue {
            switch issue {
            case .throttled: return .throttled
            case .offline: return .offline
            default: return .unavailable
            }
        }
        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed:
                return .offline
            default:
                return .unavailable
            }
        }
        let nsError = error as NSError
        if nsError.domain == MKError.errorDomain, nsError.code == MKError.Code.loadingThrottled.rawValue {
            return .throttled
        }
        return .unavailable
    }

    private func finalizeBatch(
        rawCount: Int,
        uniquePlaces: [PlaceResult],
        initialParsed: ParsedSearchQuery,
        region: MKCoordinateRegion,
        userLocation: GeoPoint?,
        inArea: Bool,
        fallback: String?,
        durationMs: Int?,
        providerCallCount: Int,
        cacheHit: Bool,
        bypassLocalFilter: Bool
    ) {
        let contextCenter = SearchSpatialAnalyzer.resolveContextAnchor(viewport: region, userLocation: userLocation)
            ?? GeoPoint(coordinate: region.center)
        let refined = SearchIntentParser.refine(initialParsed, with: uniquePlaces, contextCenter: contextCenter)
        // The ranking follows the user's position when it is inside the viewport, so a cached
        // result is re-ranked for a moved user.
        let rankingAnchor = SearchSpatialAnalyzer.rankingAnchor(viewport: region, userLocation: userLocation)
        let ranked: [PlaceResult]
        if let rankingAnchor {
            ranked = PlaceResult.ranked(uniquePlaces, parsedQuery: refined, contextCenter: rankingAnchor)
        } else {
            ranked = uniquePlaces
        }
        let eligibility = bypassLocalFilter
            ? SearchLocalRelevancePolicy.Result(places: ranked, rejectedCount: 0)
            : SearchLocalRelevancePolicy.filter(
                ranked, parsed: refined, region: region,
                userLocation: userLocation, inArea: inArea
            )
        let eligible = eligibility.places
        let partition = SearchSpatialAnalyzer.partition(
            results: eligible,
            parsed: refined,
            viewport: region,
            userLocation: userLocation
        )
        let decision = SearchCameraController.planCamera(
            partition: partition,
            parsed: refined,
            currentRegion: region,
            movedWhileSearching: false,
            inVisibleAreaSearch: inArea
        )
        batch = ResultBatch(
            places: eligible,
            parsed: refined,
            partition: partition,
            cameraDecision: decision,
            inVisibleAreaSearch: inArea
        )
        state = eligible.isEmpty ? .empty : .results(eligible)
        diagnostics = SearchDiagnosticsSnapshot(
            entryPoint: pendingEntryPoint,
            action: pendingAction,
            committedCategory: refined.matchedCategory?.rawValue,
            generation: generation,
            autocompleteCancelled: autocompleteCancelledCount,
            intent: refined.intent,
            returnedProviders: Set(eligible.map(\.provider.displayName)).sorted(),
            rawResultCount: rawCount,
            uniqueResultCount: uniquePlaces.count,
            categoryFilteredCount: uniquePlaces.count,
            locallyRelevantCount: partition.localCount,
            rejectedDistantCount: eligibility.rejectedCount,
            cameraTargetCount: partition.cameraTargets.count,
            visibleMarkerCount: diagnostics.visibleMarkerCount,
            filteredOutlierCount: partition.filteredOutlierCount,
            cameraStrategy: decision.strategy,
            zoomReason: decision.reason,
            requestState: eligible.isEmpty ? "empty" : "results",
            activeFallback: fallback,
            processingDurationMs: durationMs,
            providerCallCount: providerCallCount,
            cacheHit: cacheHit,
            cacheEntryCount: queryCache.count
        )
    }

    private func storeInCache(key: String, rawCount: Int, places: [PlaceResult], fallback: String?) {
        let now = Date()
        queryCache = queryCache.filter { now.timeIntervalSince($0.value.storedAt) < Self.cacheTTL }
        if queryCache.count >= Self.maxCacheEntries,
           let oldest = queryCache.min(by: { $0.value.lastAccessed < $1.value.lastAccessed })?.key {
            queryCache.removeValue(forKey: oldest)
        }
        queryCache[key] = CacheEntry(rawCount: rawCount, places: places, fallback: fallback, storedAt: now, lastAccessed: now)
    }

    private static func makeCacheKey(
        query: SearchQuery,
        region: MKCoordinateRegion,
        inVisibleRegion: Bool,
        providerSignature: String
    ) -> String {
        let latB = (region.center.latitude * 100).rounded() / 100
        let lonB = (region.center.longitude * 100).rounded() / 100
        let latSpanB = (region.span.latitudeDelta * 50).rounded() / 50
        let lonSpanB = (region.span.longitudeDelta * 50).rounded() / 50
        let queryKey: String
        switch query {
        case let .text(text): queryKey = "t:\(SearchIntentParser.normalize(text))"
        case let .category(cat): queryKey = "c:\(cat.rawValue)"
        case let .suggestion(sug): queryKey = "s:\(SearchIntentParser.normalize(sug.title))|\(SearchIntentParser.normalize(sug.subtitle))"
        }
        return "\(providerSignature)|\(queryKey)|\(latB)|\(lonB)|\(latSpanB)|\(lonSpanB)|\(inVisibleRegion)"
    }

    private static func defaultAction(for query: SearchQuery, inArea: Bool) -> SearchActionKind {
        if inArea { return .areaSearch }
        switch query {
        case .category: return .category
        case .text: return .text
        case .suggestion: return .suggestion
        }
    }

    private static func category(of query: SearchQuery) -> String? {
        if case let .category(category) = query { return category.rawValue }
        return nil
    }

    /// Category searches follow the manual map context. A valid GPS location is used for typed
    /// searches, but never overrides a deliberately explored city for a category request.
    private static func anchorLocation(for query: SearchQuery, userLocation: GeoPoint?) -> GeoPoint? {
        if case .category = query { return nil }
        return userLocation
    }

    private func resetWork() {
        requestID = UUID()
        generation += 1
        if suggestionTask != nil {
            autocompleteCancelledCount += 1
        }
        suggestionTask?.cancel()
        searchTask?.cancel()
        suggestionTask = nil
        searchTask = nil
        provider.cancelSuggestions()
        provider.cancelSearch()
        suggestions = []
    }
}
