import MapKit
import Observation
import OSLog

@MainActor @Observable
final class SearchEngine {
    enum State {
        case idle, typing, suggesting, loading, results([PlaceResult]), empty, failed
    }

    struct ResultBatch {
        let id = UUID()
        let places: [PlaceResult]
    }

    @ObservationIgnored let provider: any PlaceSearchProvider
    @ObservationIgnored private var suggestionTask: Task<Void, Never>?
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    @ObservationIgnored private var requestID = UUID()
    @ObservationIgnored private var lastQuery: SearchQuery?
    @ObservationIgnored private var lastScope = false
    @ObservationIgnored private var lastTextSignature: (text: String, lat: Double, lon: Double, scoped: Bool)?

    var query = ""
    var inVisibleRegion = false
    private(set) var suggestions: [PlaceSuggestion] = []
    private(set) var state: State = .idle
    private(set) var batch: ResultBatch?

    init(provider: any PlaceSearchProvider) {
        self.provider = provider
    }

    var places: [PlaceResult] { batch?.places ?? [] }

    var canSearchArea: Bool {
        guard batch != nil, let lastQuery else { return false }
        switch lastQuery {
        case .category, .text: return true
        case .suggestion: return false
        }
    }

    func queryChanged(region: MKCoordinateRegion) {
        resetWork()
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        batch = nil
        lastQuery = nil
        state = text.isEmpty ? .idle : .typing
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
            }
        }
    }

    func run(_ query: SearchQuery, region: MKCoordinateRegion, inArea: Bool = false,
             retainingResults: Bool = false) {
        let restrictToRegion = inArea || inVisibleRegion
        if case let .text(rawText) = query {
            let normalized = rawText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if let prev = lastTextSignature,
               prev.text == normalized,
               prev.scoped == restrictToRegion,
               abs(prev.lat - region.center.latitude) < 0.0005,
               abs(prev.lon - region.center.longitude) < 0.0005,
               case .loading = state {
                return
            }
            lastTextSignature = (normalized, region.center.latitude, region.center.longitude, restrictToRegion)
        } else {
            lastTextSignature = nil
        }
        resetWork()
        if !retainingResults { batch = nil }
        lastQuery = query
        state = .loading
        let id = requestID
        lastScope = restrictToRegion
        searchTask = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            do {
                let places = try await self.provider.results(for: query, region: region, inVisibleRegion: restrictToRegion)
                guard !Task.isCancelled, self.requestID == id else { return }
                let unique = PlaceResult.unique(places)
                self.batch = ResultBatch(places: unique)
                self.state = unique.isEmpty ? .empty : .results(unique)
            } catch {
                guard !Task.isCancelled, self.requestID == id else { return }
                let failure = error as NSError
                if failure.domain == MKError.errorDomain, failure.code == MKError.Code.placemarkNotFound.rawValue {
                    self.batch = ResultBatch(places: [])
                    self.state = .empty
                } else {
                    Diagnostics.search.error("Place search failed, error code \(failure.code, privacy: .public)")
                    self.state = .failed
                }
            }
        }
    }

    func clear() {
        query = ""
        lastQuery = nil
        lastTextSignature = nil
        resetWork()
        batch = nil
        state = .idle
    }

    func repeatLast(region: MKCoordinateRegion, inArea: Bool = false) {
        guard let lastQuery else { return }
        run(lastQuery, region: region, inArea: inArea || lastScope, retainingResults: true)
    }

    func installResolvedBatch(_ places: [PlaceResult], queryText: String) {
        resetWork()
        query = queryText
        lastQuery = .text(queryText)
        let unique = PlaceResult.unique(places)
        batch = ResultBatch(places: unique)
        state = unique.isEmpty ? .empty : .results(unique)
    }

    private func resetWork() {
        requestID = UUID()
        suggestionTask?.cancel()
        searchTask?.cancel()
        suggestionTask = nil
        searchTask = nil
        provider.cancelSuggestions()
        provider.cancelSearch()
        suggestions = []
    }
}
