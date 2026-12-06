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
    @ObservationIgnored private weak var activeProvider: (any PlaceSearchProvider)?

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
        activeProvider?.cancelSearch()
        activeProvider = nil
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
        isCurrent: (@MainActor () -> Bool)? = nil,
        onCategory: @escaping @MainActor (PlaceCategory) -> Void,
        onResolved: @escaping @MainActor (PlaceResult) -> Void,
        onMultiple: @escaping @MainActor ([PlaceResult]) -> Void
    ) {
        cancel()

        // 1. Category suggestion → immediately run category search on map
        if let category = Self.categoryForSuggestion(suggestion) {
            guard isCurrent?() ?? true else { return }
            onCategory(category)
            return
        }

        // 2. Photon suggestion already carries exact coordinates → 0 ms instant selection
        if case let .photon(record) = suggestion.token {
            guard isCurrent?() ?? true else { return }
            let result = PhotonPlaceSearchProvider.makePlaceResult(from: record)
            bindBatch([result], selectedID: result.id)
            onResolved(result)
            return
        }

        // 3. Apple completion → resolve coordinates asynchronously with stale-token cancellation
        let token = requestToken
        activeProvider = provider
        isResolving = true
        resolutionError = nil
        resolutionTask = Task { [weak self] in
            do {
                let raw = try await provider.results(
                    for: .suggestion(suggestion),
                    region: region,
                    inVisibleRegion: inVisibleRegion
                )
                guard let self, !Task.isCancelled, self.requestToken == token, isCurrent?() ?? true else { return }
                self.activeProvider = nil
                let places = PlaceResult.unique(raw)
                self.isResolving = false
                if places.isEmpty {
                    self.resolutionError = String(localized: "No places found")
                } else if let matched = Self.selectSpecificMatch(suggestion: suggestion, results: places) {
                    self.bindBatch(places, selectedID: matched.id)
                    onResolved(matched)
                } else {
                    self.bindBatch(places, selectedID: nil)
                    onMultiple(places)
                }
            } catch is CancellationError {
                return
            } catch {
                guard let self, !Task.isCancelled, self.requestToken == token, isCurrent?() ?? true else { return }
                self.activeProvider = nil
                self.isResolving = false
                self.resolutionError = String(localized: "Place details are unavailable")
            }
        }
    }

    /// Selects the single unambiguous place matching `suggestion` (including address/street/house-number comparison),
    /// or returns `nil` when multiple legitimate candidates exist so the user can disambiguate in a list.
    static func selectSpecificMatch(suggestion: PlaceSuggestion, results: [PlaceResult]) -> PlaceResult? {
        guard !results.isEmpty else { return nil }
        if results.count == 1 { return results[0] }

        let subtitle = suggestion.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedSub = SearchIntentParser.normalize(subtitle)
        let isGenericNearby = normalizedSub.isEmpty ||
            normalizedSub.contains("search nearby") ||
            normalizedSub.contains("hledat v okoli") ||
            normalizedSub == "nearby"
        guard !isGenericNearby else { return nil }

        let normTitle = SearchIntentParser.normalize(suggestion.title)
        let subTokens = addressTokens(from: normalizedSub)
        let subNumbers = houseNumbers(from: subTokens)
        let subWords = subTokens.filter { !$0.allSatisfy(\.isNumber) && $0.count >= 2 }

        let scored: [(place: PlaceResult, score: Int, numberMatched: Bool, addressOverlap: Int)] = results.map { place in
            let pTitle = SearchIntentParser.normalize(place.title)
            let pAddr = SearchIntentParser.normalize([
                place.shortAddress,
                place.subtitle,
                place.item.placemark.thoroughfare,
                place.item.placemark.subThoroughfare,
                place.item.placemark.locality
            ].compactMap { $0 }.joined(separator: " "))
            let pTokens = Set(addressTokens(from: pAddr))
            let pNumbers = Set(houseNumbers(from: Array(pTokens)))

            var score = 0
            if !normTitle.isEmpty {
                if pTitle == normTitle { score += 50 }
                else if pTitle.hasPrefix(normTitle) || normTitle.hasPrefix(pTitle) { score += 30 }
                else if pTitle.contains(normTitle) { score += 15 }
            }

            let wordMatches = subWords.filter { word in
                pTokens.contains(word) || pAddr.contains(word)
            }.count
            score += wordMatches * 22

            var numberMatched = false
            if !subNumbers.isEmpty {
                let matchedCount = subNumbers.filter { pNumbers.contains($0) }.count
                if matchedCount == subNumbers.count {
                    numberMatched = true
                    score += 65
                } else if !pNumbers.isEmpty {
                    // Explicit conflicting house number on candidate disqualifies an exact match.
                    score -= 80
                }
            }

            if !normalizedSub.isEmpty && pAddr.contains(normalizedSub) {
                score += 45
            }

            return (place, score, numberMatched, wordMatches)
        }
        .sorted { $0.score > $1.score }

        guard let best = scored.first, best.score >= 55 else { return nil }
        // Require actual address agreement with the suggestion subtitle, not just brand-name match.
        guard best.numberMatched || best.addressOverlap >= max(1, min(2, subWords.count)) else { return nil }
        if !subNumbers.isEmpty && !best.numberMatched { return nil }

        if scored.count > 1 {
            let runnerUp = scored[1]
            // Must clearly separate from runner-up; otherwise show disambiguation list.
            guard best.score - runnerUp.score >= 25 else { return nil }
        }
        return best.place
    }

    /// Backward-compatible predicate backed by address-aware candidate matching.
    static func isSpecificPlaceMatch(suggestion: PlaceSuggestion, results: [PlaceResult]) -> Bool {
        selectSpecificMatch(suggestion: suggestion, results: results) != nil
    }

    private static func addressTokens(from normalized: String) -> [String] {
        normalized
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: ".", with: " ")
            .replacingOccurrences(of: "/", with: " ")
            .replacingOccurrences(of: "-", with: " ")
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
    }

    private static func houseNumbers(from tokens: [String]) -> [String] {
        tokens.compactMap { token in
            let digits = token.filter(\.isNumber)
            guard !digits.isEmpty, digits.count <= 4 else { return nil }
            return digits
        }
    }
}
