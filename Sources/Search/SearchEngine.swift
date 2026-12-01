import MapKit
import Observation
import OSLog

@MainActor @Observable
final class SearchEngine {
    enum State {
        case idle, loading, results([PlaceResult]), empty, failed
    }

    @ObservationIgnored private let provider: any PlaceSearchProvider
    @ObservationIgnored private var suggestionTask: Task<Void, Never>?
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    @ObservationIgnored private var requestID = UUID()

    var query = ""
    var inVisibleRegion = false
    private(set) var suggestions: [PlaceSuggestion] = []
    private(set) var state: State = .idle

    init(provider: any PlaceSearchProvider) {
        self.provider = provider
    }

    func queryChanged(region: MKCoordinateRegion) {
        resetWork()
        state = .idle
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.count >= 2, GeoPoint.parse(text) == nil else { return }
        let id = requestID
        let restrictToRegion = inVisibleRegion
        suggestionTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(260)) } catch { return }
            guard let self, self.requestID == id else { return }
            self.provider.suggest(text, region: region, inVisibleRegion: restrictToRegion) { [weak self] suggestions in
                guard let self, self.requestID == id else { return }
                self.suggestions = suggestions
            }
        }
    }

    func run(_ query: SearchQuery, region: MKCoordinateRegion) {
        resetWork()
        state = .loading
        let id = requestID
        let restrictToRegion = inVisibleRegion
        searchTask = Task { [weak self] in
            guard let self, !Task.isCancelled else { return }
            do {
                let places = try await self.provider.results(for: query, region: region, inVisibleRegion: restrictToRegion)
                guard !Task.isCancelled, self.requestID == id else { return }
                self.state = places.isEmpty ? .empty : .results(places)
            } catch {
                guard !Task.isCancelled, self.requestID == id else { return }
                let failure = error as NSError
                if failure.domain == MKError.errorDomain, failure.code == MKError.Code.placemarkNotFound.rawValue {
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
        resetWork()
        state = .idle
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
