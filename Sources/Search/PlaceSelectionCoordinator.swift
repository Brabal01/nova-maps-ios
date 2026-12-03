import Foundation
import MapKit
import Observation

/// Authoritative single-tap place selection & multi-result paging coordinator shared across
/// autocomplete suggestions, search result lists, map pins, saved places, and history.
/// Cancels stale async requests so rapid taps never overwrite a newer user selection.
@MainActor @Observable
final class PlaceSelectionCoordinator {
    enum SuggestionOutcome: Equatable {
        case category(PlaceCategory)
        case single(UUID)
        case multiple(Int)
        case empty
        case failed
    }

    private(set) var isResolving = false
    private(set) var resolutionError: String?
    private(set) var activeBatch: [PlaceResult] = []
    private(set) var activeBatchIndex: Int?

    @ObservationIgnored private var requestToken = UUID()
    @ObservationIgnored private var resolutionTask: Task<Void, Never>?

    var hasMultipleResults: Bool {
        activeBatch.count > 1 && activeBatchIndex != nil
    }

    var canStepBackward: Bool {
        guard let idx = activeBatchIndex else { return false }
        return idx > 0
    }

    var canStepForward: Bool {
        guard let idx = activeBatchIndex else { return false }
        return idx + 1 < activeBatch.count
    }

    func bindBatch(_ places: [PlaceResult], selectedID: UUID?) {
        activeBatch = places
        if let selectedID {
            activeBatchIndex = places.firstIndex(where: { $0.id == selectedID })
        } else {
            activeBatchIndex = nil
        }
    }

    func clearBatch() {
        activeBatch = []
        activeBatchIndex = nil
    }

    func stepResult(delta: Int) -> PlaceResult? {
        guard !activeBatch.isEmpty, let current = activeBatchIndex else { return nil }
        let next = current + delta
        guard activeBatch.indices.contains(next) else { return nil }
        activeBatchIndex = next
        return activeBatch[next]
    }

    func cancel() {
        requestToken = UUID()
        resolutionTask?.cancel()
        resolutionTask = nil
        isResolving = false
        resolutionError = nil
    }

    /// Classifies whether an autocomplete suggestion represents a broad category search rather than a specific place.
    static func categoryForSuggestion(_ suggestion: PlaceSuggestion) -> PlaceCategory? {
        let subtitle = suggestion.subtitle.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let isNearbyHint = subtitle.isEmpty ||
            subtitle.contains("search nearby") ||
            subtitle.contains("hledat v okolí") ||
            subtitle.contains("nearby")
        guard isNearbyHint else { return nil }
        return PlaceCategory.fromGeneralQuery(suggestion.title)
    }

    /// Resolves a single tap on an autocomplete suggestion in one step without requiring a second tap.
    func resolveSuggestion(
        _ suggestion: PlaceSuggestion,
        provider: any PlaceSearchProvider,
        region: MKCoordinateRegion,
        inVisibleRegion: Bool,
        onCategory: @escaping @MainActor (PlaceCategory) -> Void,
        onResolved: @escaping @MainActor (PlaceResult) -> Void,
        onMultiple: @escaping @MainActor ([PlaceResult]) -> Void
    ) {
        cancel()

        // 1. Category suggestion → immediately run category search on map
        if let category = Self.categoryForSuggestion(suggestion) {
            onCategory(category)
            return
        }

        // 2. Photon suggestion already carries exact coordinates → 0 ms instant selection
        if case let .photon(record) = suggestion.token {
            let result = PhotonPlaceSearchProvider.makePlaceResult(from: record)
            bindBatch([result], selectedID: result.id)
            onResolved(result)
            return
        }

        // 2b. Google suggestion also carries exact coordinates.
        if case let .google(record) = suggestion.token {
            guard let result = GooglePlacesPlaceSearchProvider.makePlaceResult(from: record) else {
                resolutionError = String(localized: "Place details are unavailable")
                return
            }
            bindBatch([result], selectedID: result.id)
            onResolved(result)
            return
        }

        // 3. Apple completion → resolve coordinates asynchronously with stale-token cancellation
        let token = requestToken
        isResolving = true
        resolutionError = nil
        resolutionTask = Task { [weak self] in
            do {
                let raw = try await provider.results(
                    for: .suggestion(suggestion),
                    region: region,
                    inVisibleRegion: inVisibleRegion
                )
                guard let self, !Task.isCancelled, self.requestToken == token else { return }
                let places = PlaceResult.unique(raw)
                self.isResolving = false
                if places.isEmpty {
                    self.resolutionError = String(localized: "No places found")
                } else if places.count == 1 || Self.isSpecificPlaceMatch(suggestion: suggestion, results: places) {
                    let chosen = places[0]
                    self.bindBatch(places, selectedID: chosen.id)
                    onResolved(chosen)
                } else {
                    self.bindBatch(places, selectedID: nil)
                    onMultiple(places)
                }
            } catch {
                guard let self, !Task.isCancelled, self.requestToken == token else { return }
                self.isResolving = false
                self.resolutionError = String(localized: "Place details are unavailable")
            }
        }
    }

    /// Determines whether an autocomplete resolution returned a single specific place/address (1-tap directly to detail)
    /// versus a chain/category query with multiple distinct branches (show map pins + list).
    static func isSpecificPlaceMatch(suggestion: PlaceSuggestion, results: [PlaceResult]) -> Bool {
        guard !results.isEmpty else { return false }
        if results.count == 1 { return true }
        // If the suggestion has a concrete address subtitle (not empty / not "Search Nearby"),
        // Apple Maps resolved a specific place/address and the first item is the exact match.
        let subtitle = suggestion.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedSub = subtitle.lowercased()
        let isGenericNearby = subtitle.isEmpty ||
            normalizedSub.contains("search nearby") ||
            normalizedSub.contains("hledat v okolí")
        return !isGenericNearby
    }
}
