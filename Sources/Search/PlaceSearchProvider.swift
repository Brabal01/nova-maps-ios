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

    var displayName: String {
        switch self {
        case .appleMaps: "Apple Maps"
        case .photonOSM: "Photon (OpenStreetMap)"
        case .openStreetMap: "OpenStreetMap"
        case .wikimedia: "Wikimedia Commons"
        case .wikidata: "Wikidata"
        }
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
            let normalizedTitle = place.title
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            let isSpatialDuplicate = kept.contains { existing in
                let existingTitle = existing.title
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                    .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
                return existingTitle == normalizedTitle && existing.point.distance(to: place.point) <= 45
            }
            if !isSpatialDuplicate {
                kept.append(place)
            }
        }
        return kept
    }

    static func ranked(_ places: [PlaceResult], query: String?, around center: GeoPoint) -> [PlaceResult] {
        let normalizedQuery = query?
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current) ?? ""
        return places.sorted { lhs, rhs in
            let lScore = relevanceScore(lhs, query: normalizedQuery, center: center)
            let rScore = relevanceScore(rhs, query: normalizedQuery, center: center)
            if abs(lScore - rScore) > 0.01 { return lScore > rScore }
            return lhs.point.distance(to: center) < rhs.point.distance(to: center)
        }
    }

    private static func relevanceScore(_ place: PlaceResult, query: String, center: GeoPoint) -> Double {
        var score = 0.0
        if !query.isEmpty {
            let name = place.title.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            if name == query { score += 100 }
            else if name.hasPrefix(query) { score += 60 }
            else if name.contains(query) { score += 30 }
        }
        let distanceKm = max(0.05, place.point.distance(to: center) / 1_000.0)
        score += max(0, 40 - log10(distanceKm + 1) * 18)
        if place.category != nil { score += 5 }
        return score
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
