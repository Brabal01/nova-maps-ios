import Contacts
import MapKit
import OSLog
import SwiftUI

enum PlaceProviderKind: String, Codable, CaseIterable, Sendable, Hashable {
    case appleMaps
    case photonOSM
    case openStreetMap
    case wikimedia
    case wikidata
    /// Reserved modular provider identity for V6.3.1 EEA Places UI Kit integration (zero network calls in V6.3).
    case googlePlaces

    var displayName: String {
        switch self {
        case .appleMaps: "Apple Maps"
        case .photonOSM: "Photon (OpenStreetMap)"
        case .openStreetMap: "OpenStreetMap"
        case .wikimedia: "Wikimedia Commons"
        case .wikidata: "Wikidata"
        case .googlePlaces: "Google Places"
        }
    }

    /// Google Places results must remain license-isolated and never be merged with other providers.
    var requiresLicenseIsolation: Bool {
        self == .googlePlaces
    }
}

struct PlaceIdentifier: Hashable, Codable, Sendable {
    let provider: PlaceProviderKind
    let rawValue: String
}

struct PhotonPlaceRecord: Hashable, Sendable {
    let osmID: Int64?
    let osmType: String?
    let name: String
    let subtitle: String?
    let street: String?
    let houseNumber: String?
    let city: String?
    let country: String?
    let osmKey: String?
    let osmValue: String?
    let point: GeoPoint

    var osmIdentifier: String? {
        guard let osmID else { return nil }
        let prefix = osmType?.uppercased() ?? "N"
        return "\(prefix)\(osmID)"
    }
}

enum PlaceSuggestionToken {
    case apple(MKLocalSearchCompletion)
    case photon(PhotonPlaceRecord)
}

enum PlaceCategory: String, CaseIterable, Identifiable {
    case restaurants, cafes, supermarkets, hotels, fuel, parking, pharmacies, sights, atms, transit, charging, shops, hospitals

    var id: String { rawValue }

    var title: LocalizedStringKey { LocalizedStringKey(titleKey) }
    var displayTitle: String { Bundle.main.localizedString(forKey: titleKey, value: nil, table: nil) }

    private var titleKey: String {
        switch self {
        case .restaurants: "Restaurants"
        case .cafes: "Cafés"
        case .supermarkets: "Supermarkets"
        case .hotels: "Hotels"
        case .fuel: "Fuel"
        case .parking: "Parking"
        case .pharmacies: "Pharmacies"
        case .sights: "Sights"
        case .atms: "ATMs"
        case .transit: "Transit stops"
        case .charging: "EV charging"
        case .shops: "Shops"
        case .hospitals: "Hospitals"
        }
    }

    var symbol: String {
        switch self {
        case .restaurants: "fork.knife"
        case .cafes: "cup.and.saucer.fill"
        case .supermarkets: "cart.fill"
        case .hotels: "bed.double"
        case .fuel: "fuelpump"
        case .parking: "parkingsign"
        case .pharmacies: "pills.fill"
        case .sights: "building.columns.fill"
        case .atms: "banknote.fill"
        case .transit: "bus"
        case .charging: "bolt.car"
        case .shops: "bag"
        case .hospitals: "cross.case"
        }
    }

    var mapKitCategories: [MKPointOfInterestCategory] {
        switch self {
        case .restaurants: [.restaurant]
        case .cafes: [.cafe]
        case .supermarkets: [.foodMarket]
        case .hotels: [.hotel]
        case .fuel: [.gasStation]
        case .parking: [.parking]
        case .pharmacies: [.pharmacy]
        case .sights: [.landmark, .museum]
        case .atms: [.atm, .bank]
        case .transit: [.publicTransport]
        case .charging: [.evCharger]
        case .shops: [.store]
        case .hospitals: [.hospital]
        }
    }

    static func fromGeneralQuery(_ value: String) -> Self? {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs")) {
        case "restaurace", "restaurant", "restaurants": .restaurants
        case "kavarna", "kavarny", "cafe", "cafes", "coffee", "coffee shops": .cafes
        case "supermarket", "supermarkety", "supermarkets", "grocery", "groceries", "potraviny": .supermarkets
        case "hotel", "hotely", "hotels": .hotels
        case "cerpaci stanice", "benzinky", "benzinka", "fuel", "gas", "gas stations", "petrol stations": .fuel
        case "parkoviste", "parking", "parking lots": .parking
        case "lekarna", "lekarny", "pharmacy", "pharmacies": .pharmacies
        case "pamatky", "pamatka", "sights", "landmarks", "attractions": .sights
        case "bankomat", "bankomaty", "atm", "atms": .atms
        case "mhd", "zastavka", "zastavky", "verejna doprava", "transit", "public transport", "bus stop": .transit
        case "nabijeni", "ev charging", "charging", "charging station": .charging
        case "obchody", "obchod", "shops", "store", "stores": .shops
        case "nemocnice", "hospital", "hospitals": .hospitals
        default: nil
        }
    }
}

struct PlaceSuggestion: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let provider: PlaceProviderKind
    let token: PlaceSuggestionToken

    var completion: MKLocalSearchCompletion? {
        if case let .apple(completion) = token { return completion }
        return nil
    }

    init(title: String, subtitle: String, completion: MKLocalSearchCompletion) {
        self.title = title
        self.subtitle = subtitle
        self.provider = .appleMaps
        self.token = .apple(completion)
    }

    init(title: String, subtitle: String, provider: PlaceProviderKind, token: PlaceSuggestionToken) {
        self.title = title
        self.subtitle = subtitle
        self.provider = provider
        self.token = token
    }
}

struct PlaceResult: Identifiable {
    let id = UUID()
    let item: MKMapItem
    let point: GeoPoint
    let provider: PlaceProviderKind
    let externalID: PlaceIdentifier?
    let customSubtitle: String?
    let customCategory: PlaceCategory?
    let osmTags: [String: String]?

    init(
        item: MKMapItem,
        point: GeoPoint,
        provider: PlaceProviderKind = .appleMaps,
        externalID: PlaceIdentifier? = nil,
        customSubtitle: String? = nil,
        customCategory: PlaceCategory? = nil,
        osmTags: [String: String]? = nil
    ) {
        self.item = item
        self.point = point
        self.provider = provider
        self.externalID = externalID
        self.customSubtitle = customSubtitle
        self.customCategory = customCategory
        self.osmTags = osmTags
    }

    var title: String { item.name ?? String(localized: "Place") }
    var subtitle: String? { customSubtitle ?? item.placemark.title }
    var shortAddress: String? { customSubtitle ?? Self.shortAddress(of: item) }

    static func shortAddress(of item: MKMapItem) -> String? {
        let address = item.placemark
        let components = [address.thoroughfare, address.subThoroughfare].compactMap { $0 }
        let street = components.joined(separator: " ")
        if !street.isEmpty {
            return [street, address.locality].compactMap { $0 }.joined(separator: ", ")
        }
        return address.locality ?? address.title
    }
    var category: PlaceCategory? {
        if let customCategory { return customCategory }
        guard let mapKitCategory = item.pointOfInterestCategory else { return nil }
        return PlaceCategory.allCases.first { $0.mapKitCategories.contains(mapKitCategory) }
    }
    var symbol: String { category?.symbol ?? "mappin" }

    private enum Identity: Hashable {
        case apple(String)
        case external(PlaceIdentifier)
    }

    /// Multi-attribute safe deduplication (fixes audit F-024):
    /// Merges two results ONLY on exact provider ID match or strict normalized name + compatible category
    /// + non-conflicting address + tight spatial proximity (<= 35 m). Distinct businesses in the same building
    /// (e.g. a hotel and a café, or two shops at the same address) are never collapsed.
    static func unique(_ places: [PlaceResult]) -> [PlaceResult] {
        var knownIDs = Set<Identity>()
        var kept: [PlaceResult] = []
        kept.reserveCapacity(places.count)
        for place in places {
            if let appleID = place.item.identifier?.rawValue {
                guard knownIDs.insert(.apple(appleID)).inserted else { continue }
            }
            if let externalID = place.externalID {
                guard knownIDs.insert(.external(externalID)).inserted else { continue }
            }
            let isDuplicate = kept.contains { existing in
                areLikelySamePlace(existing, place)
            }
            if !isDuplicate {
                kept.append(place)
            }
        }
        return kept
    }

    static func areLikelySamePlace(_ lhs: PlaceResult, _ rhs: PlaceResult) -> Bool {
        // License-isolated providers (e.g. future Google Places) must never be merged with third-party entries.
        if lhs.provider.requiresLicenseIsolation != rhs.provider.requiresLicenseIsolation {
            return false
        }
        let distance = lhs.point.distance(to: rhs.point)
        guard distance <= 35 else { return false }

        // Categories must not conflict (e.g. never merge a Hotel with a Restaurant at the same building).
        if let lc = lhs.category, let rc = rhs.category, lc != rc {
            return false
        }

        let lTitle = normalize(lhs.title)
        let rTitle = normalize(rhs.title)
        guard !lTitle.isEmpty, lTitle == rTitle else { return false }

        // If both have house numbers and they differ, they are distinct addresses/units.
        let lNum = lhs.item.placemark.subThoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rNum = rhs.item.placemark.subThoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let lNum, let rNum, !lNum.isEmpty, !rNum.isEmpty, lNum.caseInsensitiveCompare(rNum) != .orderedSame {
            return false
        }
        return true
    }

    static func ranked(_ places: [PlaceResult], query: String?, around center: GeoPoint) -> [PlaceResult] {
        let normalizedQuery = query.map(normalize) ?? ""
        return places.sorted { lhs, rhs in
            let lScore = relevanceScore(lhs, query: normalizedQuery, center: center)
            let rScore = relevanceScore(rhs, query: normalizedQuery, center: center)
            if abs(lScore - rScore) > 0.01 { return lScore > rScore }
            return lhs.point.distance(to: center) < rhs.point.distance(to: center)
        }
    }

    static func relevanceScore(_ place: PlaceResult, query: String, center: GeoPoint) -> Double {
        var score = 0.0
        if !query.isEmpty {
            let name = normalize(place.title)
            let subtitle = place.shortAddress.map(normalize) ?? ""
            if name == query {
                score += 120
            } else if name.hasPrefix(query) {
                score += 75
            } else if name.contains(query) {
                score += 40
            } else {
                // Token overlap for multi-word global queries (e.g. "Tokyo Tower", "Prague Castle")
                let queryTokens = query.split(separator: " ").filter { $0.count >= 2 }
                let combined = "\(name) \(subtitle)"
                let matched = queryTokens.filter { combined.contains($0) }.count
                if !queryTokens.isEmpty && matched == queryTokens.count {
                    score += 55
                } else if matched > 0 {
                    score += Double(matched) * 14
                }
            }
            if !subtitle.isEmpty && subtitle.contains(query) {
                score += 18
            }
        }
        // Logarithmic distance decay keeps nearby results preferred while never suppressing exact distant matches.
        let distanceKm = max(0.05, place.point.distance(to: center) / 1_000.0)
        score += max(0, 34 - log10(distanceKm + 1) * 14)
        if place.category != nil { score += 6 }
        if let addr = place.shortAddress, !addr.isEmpty { score += 4 }
        return score
    }

    private static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }
}

/// Evaluates whether primary Apple Maps search results are sufficient or should be augmented
/// with Photon/OpenStreetMap results in true Hybrid Search 2.0 mode (fixes audit F-006).
enum HybridSearchQualityEvaluator {
    static func shouldAugmentWithSecondary(
        primaryResults: [PlaceResult],
        query: SearchQuery,
        center: GeoPoint?,
        lowDataMode: Bool
    ) -> Bool {
        if lowDataMode && !primaryResults.isEmpty {
            return false
        }
        switch query {
        case .suggestion:
            return primaryResults.isEmpty
        case .category:
            return primaryResults.count < 5
        case let .text(raw):
            if primaryResults.count < 3 { return true }
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            guard !trimmed.isEmpty else { return false }
            let hasStrongTitleMatch = primaryResults.prefix(5).contains { place in
                let name = place.title.trimmingCharacters(in: .whitespacesAndNewlines)
                    .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                return name == trimmed || name.hasPrefix(trimmed) || name.contains(trimmed)
            }
            if !hasStrongTitleMatch { return true }
            let hasCompleteAddress = primaryResults.prefix(3).contains { ($0.shortAddress ?? "").isEmpty == false }
            return !hasCompleteAddress
        }
    }
}

enum SearchQuery {
    case text(String)
    case category(PlaceCategory)
    case suggestion(PlaceSuggestion)
}

@MainActor
protocol PlaceSearchProvider: AnyObject {
    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void)
    func cancelSuggestions()
    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult]
    func cancelSearch()
}

@MainActor
final class ApplePlaceSearchProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
    private var activeSuggestions: (id: UUID, completer: MKLocalSearchCompleter, delegate: CompletionDelegate)?
    private var search: MKLocalSearch?

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        cancelSuggestions()
        let id = UUID()
        let delegate = CompletionDelegate { [weak self] errorCode in
            Task { @MainActor [weak self] in
                guard let active = self?.activeSuggestions, active.id == id else { return }
                if let errorCode {
                    Diagnostics.search.debug("Autocomplete failed, error code \(errorCode, privacy: .public)")
                    onUpdate([])
                    return
                }
                onUpdate(active.completer.results.prefix(8).map {
                    PlaceSuggestion(title: $0.title, subtitle: $0.subtitle, completion: $0)
                })
            }
        }
        let completer = MKLocalSearchCompleter()
        completer.region = region
        completer.regionPriority = inVisibleRegion ? .required : .default
        completer.resultTypes = [.address, .pointOfInterest]
        completer.delegate = delegate
        activeSuggestions = (id, completer, delegate)
        completer.queryFragment = query
    }

    func cancelSuggestions() {
        activeSuggestions?.completer.delegate = nil
        activeSuggestions?.completer.cancel()
        activeSuggestions = nil
    }

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        cancelSearch()
        let search: MKLocalSearch
        switch query {
        case let .category(category):
            let request = MKLocalPointsOfInterestRequest(coordinateRegion: region)
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: category.mapKitCategories)
            search = MKLocalSearch(request: request)
        case let .text(text):
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = text
            request.region = region
            request.resultTypes = [.address, .pointOfInterest]
            request.regionPriority = inVisibleRegion ? .required : .default
            search = MKLocalSearch(request: request)
        case let .suggestion(suggestion):
            switch suggestion.token {
            case let .apple(completion):
                let request = MKLocalSearch.Request(completion: completion)
                request.region = region
                request.regionPriority = inVisibleRegion ? .required : .default
                search = MKLocalSearch(request: request)
            case let .photon(record):
                return [PhotonPlaceSearchProvider.makePlaceResult(from: record)]
            }
        }

        return try await perform(search)
    }

    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        cancelSearch()
        let request = MKLocalPointsOfInterestRequest(center: center.coordinate, radius: radius)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: category.mapKitCategories)
        do {
            return try await perform(MKLocalSearch(request: request))
        } catch {
            if Task.isCancelled { throw CancellationError() }
            let failure = error as NSError
            if failure.domain == MKError.errorDomain {
                if failure.code == MKError.Code.placemarkNotFound.rawValue { return [] }
                if failure.code == MKError.Code.loadingThrottled.rawValue { throw RoutingIssue.throttled }
            }
            throw error
        }
    }

    private func perform(_ search: MKLocalSearch) async throws -> [PlaceResult] {
        self.search = search
        defer { if self.search === search { self.search = nil } }
        let response = try await withTaskCancellationHandler {
            try await search.start()
        } onCancel: {
            Task { @MainActor in search.cancel() }
        }
        return response.mapItems.compactMap { item in
            GeoPoint(coordinate: item.placemark.coordinate).map { PlaceResult(item: item, point: $0) }
        }
    }

    func cancelSearch() {
        search?.cancel()
        search = nil
    }
}

private final class CompletionDelegate: NSObject, MKLocalSearchCompleterDelegate {
    private let report: @Sendable (Int?) -> Void

    init(report: @escaping @Sendable (Int?) -> Void) {
        self.report = report
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        report(nil)
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {
        report((error as NSError).code)
    }
}
