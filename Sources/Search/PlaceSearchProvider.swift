import MapKit
import OSLog
import SwiftUI

enum PlaceCategory: String, CaseIterable, Identifiable {
    case restaurants, cafes, fuel, parking, charging, shops, hospitals, hotels, transit

    var id: String { rawValue }

    var title: LocalizedStringKey { LocalizedStringKey(titleKey) }
    var displayTitle: String { Bundle.main.localizedString(forKey: titleKey, value: nil, table: nil) }

    private var titleKey: String {
        switch self {
        case .restaurants: "Restaurants"
        case .cafes: "Cafés"
        case .fuel: "Fuel"
        case .parking: "Parking"
        case .charging: "EV charging"
        case .shops: "Shops"
        case .hospitals: "Hospitals"
        case .hotels: "Hotels"
        case .transit: "Transit stops"
        }
    }

    var symbol: String {
        switch self {
        case .restaurants: "fork.knife"
        case .cafes: "cup.and.saucer.fill"
        case .fuel: "fuelpump"
        case .parking: "parkingsign"
        case .charging: "bolt.car"
        case .shops: "bag"
        case .hospitals: "cross.case"
        case .hotels: "bed.double"
        case .transit: "bus"
        }
    }

    var mapKitCategories: [MKPointOfInterestCategory] {
        switch self {
        case .restaurants: [.restaurant]
        case .cafes: [.cafe]
        case .fuel: [.gasStation]
        case .parking: [.parking]
        case .charging: [.evCharger]
        case .shops: [.store, .foodMarket]
        case .hospitals: [.hospital]
        case .hotels: [.hotel]
        case .transit: [.publicTransport]
        }
    }

    static func fromGeneralQuery(_ value: String) -> Self? {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs")) {
        case "restaurace", "restaurant", "restaurants": .restaurants
        case "kavarna", "kavarny", "cafe", "cafes", "coffee shops": .cafes
        case "parkoviste", "parking", "parking lots": .parking
        case "cerpaci stanice", "benzinky", "gas stations", "petrol stations": .fuel
        default: nil
        }
    }
}

struct PlaceSuggestion: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let completion: MKLocalSearchCompletion
}

struct PlaceResult: Identifiable {
    let id = UUID()
    let item: MKMapItem
    let point: GeoPoint

    var title: String { item.name ?? String(localized: "Place") }
    var subtitle: String? { item.placemark.title }
    var shortAddress: String? { Self.shortAddress(of: item) }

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
        guard let mapKitCategory = item.pointOfInterestCategory else { return nil }
        return PlaceCategory.allCases.first { $0.mapKitCategories.contains(mapKitCategory) }
    }
    var symbol: String { category?.symbol ?? "mappin" }

    private enum Identity: Hashable {
        case apple(String)
        case coordinates(GeoPoint, String, String)
    }

    static func unique(_ places: [PlaceResult]) -> [PlaceResult] {
        var known = Set<Identity>()
        return places.filter { place in
            let key = place.item.identifier.map { Identity.apple($0.rawValue) }
                ?? .coordinates(place.point, place.title.lowercased(), place.subtitle ?? "")
            return known.insert(key).inserted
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
            let request = MKLocalSearch.Request(completion: suggestion.completion)
            request.region = region
            request.regionPriority = inVisibleRegion ? .required : .default
            search = MKLocalSearch(request: request)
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
