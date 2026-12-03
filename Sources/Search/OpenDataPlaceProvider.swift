import Contacts
import Foundation
import MapKit
import Observation
import OSLog

@MainActor @Observable
final class OpenDataRequestTracker {
    static let shared = OpenDataRequestTracker()

    @ObservationIgnored private let defaults: UserDefaults
    private(set) var photonRequests: Int
    private(set) var overpassRequests: Int
    private(set) var wikimediaRequests: Int
    private(set) var cacheHits: Int

    var totalRequests: Int {
        photonRequests + overpassRequests + wikimediaRequests
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        photonRequests = defaults.integer(forKey: "opendata.stats.photon")
        overpassRequests = defaults.integer(forKey: "opendata.stats.overpass")
        wikimediaRequests = defaults.integer(forKey: "opendata.stats.wikimedia")
        cacheHits = defaults.integer(forKey: "opendata.stats.cacheHits")
    }

    func recordRequest(for provider: PlaceProviderKind) {
        switch provider {
        case .photonOSM:
            photonRequests += 1
            defaults.set(photonRequests, forKey: "opendata.stats.photon")
        case .openStreetMap:
            overpassRequests += 1
            defaults.set(overpassRequests, forKey: "opendata.stats.overpass")
        case .wikimedia, .wikidata:
            wikimediaRequests += 1
            defaults.set(wikimediaRequests, forKey: "opendata.stats.wikimedia")
        case .appleMaps:
            break
        }
    }

    func recordCacheHit() {
        cacheHits += 1
        defaults.set(cacheHits, forKey: "opendata.stats.cacheHits")
    }

    func resetCounts() {
        photonRequests = 0
        overpassRequests = 0
        wikimediaRequests = 0
        cacheHits = 0
        defaults.set(0, forKey: "opendata.stats.photon")
        defaults.set(0, forKey: "opendata.stats.overpass")
        defaults.set(0, forKey: "opendata.stats.wikimedia")
        defaults.set(0, forKey: "opendata.stats.cacheHits")
    }
}

struct PhotonGeoJSONResponse: Decodable, Sendable {
    struct Feature: Decodable, Sendable {
        struct Geometry: Decodable, Sendable {
            let coordinates: [Double]
        }
        struct Properties: Decodable, Sendable {
            let osm_id: Int64?
            let osm_type: String?
            let osm_key: String?
            let osm_value: String?
            let name: String?
            let street: String?
            let housenumber: String?
            let city: String?
            let town: String?
            let village: String?
            let locality: String?
            let state: String?
            let country: String?
            let postcode: String?
        }
        let geometry: Geometry
        let properties: Properties
    }
    let features: [Feature]
}

@MainActor
final class PhotonPlaceSearchProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
    private struct CacheEntry {
        let records: [PhotonPlaceRecord]
        let timestamp: Date
    }

    private let session: URLSession
    private var suggestionTask: Task<Void, Never>?
    private var searchTask: Task<[PlaceResult], Error>?
    private var cache: [String: CacheEntry] = [:]
    private static let cacheTTL: TimeInterval = 300

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 6
            config.timeoutIntervalForResource = 10
            config.httpAdditionalHeaders = ["User-Agent": "NovaMaps-iOS/1.5.0 (OpenStreetMap/Photon client)"]
            self.session = URLSession(configuration: config)
        }
    }

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        cancelSuggestions()
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else {
            onUpdate([])
            return
        }
        suggestionTask = Task { [weak self] in
            guard let self else { return }
            do {
                let records = try await self.fetchRecords(query: trimmed, region: region,
                                                          inVisibleRegion: inVisibleRegion, limit: 8)
                guard !Task.isCancelled else { return }
                let suggestions = records.map { record in
                    PlaceSuggestion(
                        title: record.name,
                        subtitle: record.subtitle ?? "",
                        provider: .photonOSM,
                        token: .photon(record)
                    )
                }
                onUpdate(suggestions)
            } catch {
                guard !Task.isCancelled else { return }
                onUpdate([])
            }
        }
    }

    func cancelSuggestions() {
        suggestionTask?.cancel()
        suggestionTask = nil
    }

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        cancelSearch()
        let task = Task<[PlaceResult], Error> { [weak self] in
            guard let self else { return [] }
            switch query {
            case let .suggestion(suggestion):
                if case let .photon(record) = suggestion.token {
                    return [Self.makePlaceResult(from: record)]
                }
                let records = try await self.fetchRecords(query: suggestion.title, region: region,
                                                          inVisibleRegion: inVisibleRegion, limit: 10)
                return records.map(Self.makePlaceResult(from:))
            case let .text(text):
                let records = try await self.fetchRecords(query: text, region: region,
                                                          inVisibleRegion: inVisibleRegion, limit: 15)
                let results = records.map(Self.makePlaceResult(from:))
                if let center = GeoPoint(coordinate: region.center) {
                    return PlaceResult.ranked(PlaceResult.unique(results), query: text, around: center)
                }
                return PlaceResult.unique(results)
            case let .category(category):
                let keyword = Self.categorySearchTerm(category)
                let records = try await self.fetchRecords(query: keyword, region: region,
                                                          inVisibleRegion: true, limit: 18)
                let results = records.map(Self.makePlaceResult(from:))
                if let center = GeoPoint(coordinate: region.center) {
                    return PlaceResult.ranked(PlaceResult.unique(results), query: nil, around: center)
                }
                return PlaceResult.unique(results)
            }
        }
        searchTask = task
        return try await task.value
    }

    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        let meters = max(500, min(15_000, radius))
        let region = MKCoordinateRegion(center: center.coordinate, latitudinalMeters: meters * 2, longitudinalMeters: meters * 2)
        let keyword = Self.categorySearchTerm(category)
        let records = try await fetchRecords(query: keyword, region: region, inVisibleRegion: true, limit: 12)
        return records.map(Self.makePlaceResult(from:))
    }

    func cancelSearch() {
        searchTask?.cancel()
        searchTask = nil
    }

    private func fetchRecords(query: String, region: MKCoordinateRegion,
                              inVisibleRegion: Bool, limit: Int) async throws -> [PhotonPlaceRecord] {
        let latBucket = (region.center.latitude * 100).rounded() / 100
        let lonBucket = (region.center.longitude * 100).rounded() / 100
        let cacheKey = "\(query.lowercased())|\(latBucket)|\(lonBucket)|\(inVisibleRegion)|\(limit)"
        if let cached = cache[cacheKey], Date().timeIntervalSince(cached.timestamp) < Self.cacheTTL {
            OpenDataRequestTracker.shared.recordCacheHit()
            return cached.records
        }

        guard var components = URLComponents(string: "https://photon.komoot.io/api") else { return [] }
        var items: [URLQueryItem] = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "lat", value: String(format: "%.5f", region.center.latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.5f", region.center.longitude)),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "lang", value: Self.photonLanguageCode())
        ]
        if inVisibleRegion {
            let minLon = max(-180, region.center.longitude - region.span.longitudeDelta * 0.5)
            let maxLon = min(180, region.center.longitude + region.span.longitudeDelta * 0.5)
            let minLat = max(-90, region.center.latitude - region.span.latitudeDelta * 0.5)
            let maxLat = min(90, region.center.latitude + region.span.latitudeDelta * 0.5)
            items.append(URLQueryItem(name: "bbox", value: String(format: "%.5f,%.5f,%.5f,%.5f", minLon, minLat, maxLon, maxLat)))
        }
        components.queryItems = items
        guard let url = components.url else { return [] }

        OpenDataRequestTracker.shared.recordRequest(for: .photonOSM)
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let records = try Self.parseGeoJSON(data)
        if cache.count > 64 { cache.removeAll() }
        cache[cacheKey] = CacheEntry(records: records, timestamp: Date())
        return records
    }

    nonisolated static func parseGeoJSON(_ data: Data) throws -> [PhotonPlaceRecord] {
        let decoded = try JSONDecoder().decode(PhotonGeoJSONResponse.self, from: data)
        return decoded.features.compactMap { feature in
            guard feature.geometry.coordinates.count >= 2 else { return nil }
            let lon = feature.geometry.coordinates[0]
            let lat = feature.geometry.coordinates[1]
            guard let point = GeoPoint(latitude: lat, longitude: lon) else { return nil }
            let props = feature.properties
            let locality = props.city ?? props.town ?? props.village ?? props.locality
            let streetLine = [props.street, props.housenumber].compactMap { $0 }.joined(separator: " ")
            let title = props.name?.trimmingCharacters(in: .whitespacesAndNewlines)
                .nilIfEmpty ?? streetLine.nilIfEmpty ?? locality ?? String(localized: "Place")
            let subtitleParts = [streetLine.nilIfEmpty, locality, props.country]
                .compactMap { $0 }
                .filter { $0.caseInsensitiveCompare(title) != .orderedSame }
            let subtitle = subtitleParts.isEmpty ? nil : subtitleParts.joined(separator: ", ")
            return PhotonPlaceRecord(
                osmID: props.osm_id,
                osmType: props.osm_type,
                name: title,
                subtitle: subtitle,
                street: props.street,
                houseNumber: props.housenumber,
                city: locality,
                country: props.country,
                osmKey: props.osm_key,
                osmValue: props.osm_value,
                point: point
            )
        }
    }

    nonisolated static func mapCategory(osmKey: String?, osmValue: String?) -> PlaceCategory? {
        let key = osmKey?.lowercased() ?? ""
        let value = osmValue?.lowercased() ?? ""
        switch (key, value) {
        case ("amenity", "restaurant"), ("amenity", "fast_food"), ("amenity", "pub"), ("amenity", "bar"):
            return .restaurants
        case ("amenity", "cafe"), ("amenity", "bakery"):
            return .cafes
        case ("shop", "supermarket"), ("shop", "convenience"), ("shop", "greengrocer"):
            return .supermarkets
        case ("amenity", "fuel"):
            return .fuel
        case ("amenity", "parking"), ("amenity", "parking_entrance"):
            return .parking
        case ("amenity", "charging_station"):
            return .charging
        case ("shop", _):
            return .shops
        case ("amenity", "pharmacy"):
            return .pharmacies
        case ("amenity", "hospital"), ("amenity", "clinic"):
            return .hospitals
        case ("tourism", "hotel"), ("tourism", "hostel"), ("tourism", "guest_house"), ("tourism", "motel"):
            return .hotels
        case ("tourism", "attraction"), ("tourism", "museum"), ("historic", _):
            return .sights
        case ("amenity", "atm"), ("amenity", "bank"):
            return .atms
        case ("public_transport", _), ("railway", "station"), ("railway", "halt"), ("highway", "bus_stop"), ("amenity", "bus_station"):
            return .transit
        default:
            return nil
        }
    }

    static func makePlaceResult(from record: PhotonPlaceRecord) -> PlaceResult {
        let address = CNMutablePostalAddress()
        if let street = record.street {
            address.street = [street, record.houseNumber].compactMap { $0 }.joined(separator: " ")
        }
        if let city = record.city { address.city = city }
        if let country = record.country { address.country = country }
        let placemark = MKPlacemark(coordinate: record.point.coordinate, postalAddress: address)
        let item = MKMapItem(placemark: placemark)
        item.name = record.name
        let category = mapCategory(osmKey: record.osmKey, osmValue: record.osmValue)
        if let mkCategory = category?.mapKitCategories.first {
            item.pointOfInterestCategory = mkCategory
        }
        let externalID = record.osmIdentifier.map { PlaceIdentifier(provider: .photonOSM, rawValue: $0) }
        return PlaceResult(
            item: item,
            point: record.point,
            provider: .photonOSM,
            externalID: externalID,
            customSubtitle: record.subtitle,
            customCategory: category
        )
    }

    private static func photonLanguageCode() -> String {
        // Photon officially supports "default", "en", "de", "fr". Use "default" for Czech so local Czech names stay native.
        let lang = Locale.current.language.languageCode?.identifier.lowercased() ?? "en"
        if ["en", "de", "fr"].contains(lang) { return lang }
        return "default"
    }

    private static func categorySearchTerm(_ category: PlaceCategory) -> String {
        switch category {
        case .restaurants: "restaurant"
        case .cafes: "cafe"
        case .supermarkets: "supermarket"
        case .hotels: "hotel"
        case .fuel: "fuel"
        case .parking: "parking"
        case .pharmacies: "pharmacy"
        case .sights: "museum"
        case .atms: "atm"
        case .transit: "station"
        case .charging: "charging station"
        case .shops: "shop"
        case .hospitals: "hospital"
        }
    }
}

@MainActor
final class HybridPlaceSearchProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
    private let apple = ApplePlaceSearchProvider()
    private let photon = PhotonPlaceSearchProvider()
    private let settings: MapSettings

    init(settings: MapSettings) {
        self.settings = settings
    }

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        cancelSuggestions()
        switch settings.searchProvider {
        case .appleMaps, .automaticHybrid:
            apple.suggest(query, region: region, inVisibleRegion: inVisibleRegion, onUpdate: onUpdate)
        case .photonOSM:
            photon.suggest(query, region: region, inVisibleRegion: inVisibleRegion) { [weak self] results in
                if !results.isEmpty {
                    onUpdate(results)
                } else {
                    self?.apple.suggest(query, region: region, inVisibleRegion: inVisibleRegion, onUpdate: onUpdate)
                }
            }
        }
    }

    func cancelSuggestions() {
        apple.cancelSuggestions()
        photon.cancelSuggestions()
    }

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        if case .category = query {
            switch settings.poiProvider {
            case .appleOnly:
                return try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
            case .openDataOnly:
                do {
                    let results = try await photon.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
                    if !results.isEmpty { return results }
                } catch {}
                return try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
            case .automaticHybrid:
                do {
                    let results = try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
                    if !results.isEmpty { return results }
                } catch {}
                return try await photon.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
            }
        }

        switch settings.searchProvider {
        case .appleMaps:
            return try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
        case .photonOSM:
            do {
                let results = try await photon.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
                if !results.isEmpty { return results }
            } catch {
                Diagnostics.search.debug("Photon search failed, falling back to Apple Maps.")
            }
            return try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
        case .automaticHybrid:
            do {
                let results = try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
                if !results.isEmpty { return results }
            } catch {
                Diagnostics.search.debug("Apple search failed, falling back to Photon/OSM.")
            }
            return try await photon.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
        }
    }

    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        switch settings.poiProvider {
        case .openDataOnly:
            do {
                let results = try await photon.nearby(category, center: center, radius: radius)
                if !results.isEmpty { return results }
            } catch {}
            return try await apple.nearby(category, center: center, radius: radius)
        case .appleOnly, .automaticHybrid:
            return try await apple.nearby(category, center: center, radius: radius)
        }
    }

    func cancelSearch() {
        apple.cancelSearch()
        photon.cancelSearch()
    }
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
