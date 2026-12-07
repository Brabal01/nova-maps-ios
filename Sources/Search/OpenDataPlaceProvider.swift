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
        case .appleMaps, .googlePlaces:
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
        var lastAccessed: Date
    }

    private let session: URLSession
    private var suggestionTask: Task<Void, Never>?
    private var searchTask: Task<[PlaceResult], Error>?
    private var cache: [String: CacheEntry] = [:]
    private static let cacheTTL: TimeInterval = 300
    private static let maxCacheEntries = 64

    var cacheEntryCount: Int { cache.count }

    init(session: URLSession? = nil) {
        if let session {
            self.session = session
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 6
            config.timeoutIntervalForResource = 10
            config.httpAdditionalHeaders = ["User-Agent": "NovaMaps-iOS/1.5.3 (OpenStreetMap/Photon client)"]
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
                let includes = Self.categoryIncludeFilters(for: category)
                let records = try await self.fetchRecords(query: "", region: region,
                                                          inVisibleRegion: true, limit: 18,
                                                          includeCategories: includes)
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
        let includes = Self.categoryIncludeFilters(for: category)
        let records = try await fetchRecords(query: "", region: region, inVisibleRegion: true,
                                             limit: 12, includeCategories: includes)
        return records.map(Self.makePlaceResult(from:))
    }

    func cancelSearch() {
        searchTask?.cancel()
        searchTask = nil
    }

    /// Photon category filters use the reserved `osm` category group exported from the Nominatim
    /// main tag (`osm.<key>.<value>`). A comma-separated include list is OR. This finds places
    /// whose names do not contain the category keyword.
    nonisolated static func categoryIncludeFilters(for category: PlaceCategory) -> [String] {
        switch category {
        case .restaurants: ["osm.amenity.restaurant", "osm.amenity.fast_food"]
        case .cafes: ["osm.amenity.cafe"]
        case .supermarkets: ["osm.shop.supermarket", "osm.shop.convenience"]
        case .hotels: ["osm.tourism.hotel", "osm.tourism.guest_house", "osm.tourism.hostel"]
        case .fuel: ["osm.amenity.fuel"]
        case .parking: ["osm.amenity.parking"]
        case .pharmacies: ["osm.amenity.pharmacy"]
        case .sights: ["osm.tourism.attraction", "osm.tourism.museum"]
        case .atms: ["osm.amenity.atm", "osm.amenity.bank"]
        case .transit: ["osm.public_transport.station", "osm.railway.station", "osm.highway.bus_stop"]
        case .charging: ["osm.amenity.charging_station"]
        case .shops: ["osm.shop.mall", "osm.shop.department_store"]
        case .hospitals: ["osm.amenity.hospital", "osm.amenity.clinic"]
        }
    }

    /// Official Photon `osm_tag=key:value` filters for accurate OSM category matching (fixes audit F-007).
    nonisolated static func osmTagFilters(for category: PlaceCategory) -> [String] {
        switch category {
        case .restaurants: ["amenity:restaurant", "amenity:fast_food"]
        case .cafes: ["amenity:cafe", "amenity:bakery"]
        case .supermarkets: ["shop:supermarket", "shop:convenience"]
        case .hotels: ["tourism:hotel", "tourism:guest_house"]
        case .fuel: ["amenity:fuel"]
        case .parking: ["amenity:parking"]
        case .pharmacies: ["amenity:pharmacy"]
        case .sights: ["tourism:attraction", "tourism:museum"]
        case .atms: ["amenity:atm", "amenity:bank"]
        case .transit: ["public_transport:station", "railway:station", "highway:bus_stop"]
        case .charging: ["amenity:charging_station"]
        case .shops: ["shop:mall", "shop:department_store"]
        case .hospitals: ["amenity:hospital", "amenity:clinic"]
        }
    }

    nonisolated static func buildRequestURL(
        query: String,
        region: MKCoordinateRegion,
        inVisibleRegion: Bool,
        limit: Int,
        osmTags: [String] = [],
        includeCategories: [String] = []
    ) -> URL? {
        guard var components = URLComponents(string: "https://photon.komoot.io/api") else { return nil }
        var items: [URLQueryItem] = []
        if includeCategories.isEmpty {
            items.append(URLQueryItem(name: "q", value: query))
        } else {
            // A comma-separated include list is OR. Repeated include parameters would be AND.
            items.append(URLQueryItem(name: "include", value: includeCategories.joined(separator: ",")))
        }
        items.append(contentsOf: [
            URLQueryItem(name: "lat", value: String(format: "%.5f", region.center.latitude)),
            URLQueryItem(name: "lon", value: String(format: "%.5f", region.center.longitude)),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "lang", value: photonLanguageCode())
        ])
        for tag in osmTags {
            items.append(URLQueryItem(name: "osm_tag", value: tag))
        }
        if inVisibleRegion {
            let minLon = max(-180, region.center.longitude - region.span.longitudeDelta * 0.5)
            let maxLon = min(180, region.center.longitude + region.span.longitudeDelta * 0.5)
            let minLat = max(-90, region.center.latitude - region.span.latitudeDelta * 0.5)
            let maxLat = min(90, region.center.latitude + region.span.latitudeDelta * 0.5)
            items.append(URLQueryItem(name: "bbox", value: String(format: "%.5f,%.5f,%.5f,%.5f", minLon, minLat, maxLon, maxLat)))
        }
        components.queryItems = items
        return components.url
    }

    private func fetchRecords(query: String, region: MKCoordinateRegion,
                              inVisibleRegion: Bool, limit: Int, osmTags: [String] = [],
                              includeCategories: [String] = []) async throws -> [PhotonPlaceRecord] {
        let latBucket = (region.center.latitude * 100).rounded() / 100
        let lonBucket = (region.center.longitude * 100).rounded() / 100
        let tagKey = (osmTags + includeCategories).joined(separator: ",")
        let cacheKey = "\(query.lowercased())|\(tagKey)|\(latBucket)|\(lonBucket)|\(inVisibleRegion)|\(limit)"
        let now = Date()
        if var cached = cache[cacheKey], now.timeIntervalSince(cached.timestamp) < Self.cacheTTL {
            cached.lastAccessed = now
            cache[cacheKey] = cached
            OpenDataRequestTracker.shared.recordCacheHit()
            return cached.records
        }

        guard let url = Self.buildRequestURL(query: query, region: region, inVisibleRegion: inVisibleRegion,
                                             limit: limit, osmTags: osmTags,
                                             includeCategories: includeCategories) else { return [] }

        OpenDataRequestTracker.shared.recordRequest(for: .photonOSM)
        let result: (Data, URLResponse)
        do {
            result = try await session.data(from: url)
        } catch let error as URLError {
            switch error.code {
            case .notConnectedToInternet, .networkConnectionLost:
                throw RoutingIssue.offline
            case .timedOut:
                throw RoutingIssue.unavailable
            case .cancelled:
                throw CancellationError()
            default:
                throw error
            }
        }
        let (data, response) = result
        guard let http = response as? HTTPURLResponse else { throw RoutingIssue.unavailable }
        if http.statusCode == 429 { throw RoutingIssue.throttled }
        guard (200..<300).contains(http.statusCode) else { throw RoutingIssue.unavailable }
        // Decode JSON off the main actor so large Photon responses never block UI responsiveness.
        let records = try await Task.detached(priority: .userInitiated) {
            try PhotonPlaceSearchProvider.parseGeoJSON(data)
        }.value
        try Task.checkCancellation()

        // Bounded LRU eviction instead of wiping the entire cache.
        let storeTime = Date()
        cache = cache.filter { storeTime.timeIntervalSince($0.value.timestamp) < Self.cacheTTL }
        if cache.count >= Self.maxCacheEntries,
           let oldestKey = cache.min(by: { $0.value.lastAccessed < $1.value.lastAccessed })?.key {
            cache.removeValue(forKey: oldestKey)
        }
        cache[cacheKey] = CacheEntry(records: records, timestamp: storeTime, lastAccessed: storeTime)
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
            customCategory: category,
            osmKey: record.osmKey,
            osmValue: record.osmValue
        )
    }

    /// `nonisolated` so the request URL builder can run off the main actor. The body only reads
    /// `Locale.current`, which is Sendable and thread-safe, so no isolated state is touched.
    nonisolated private static func photonLanguageCode() -> String {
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
    private let apple: any PlaceSearchProvider & NearbyRouteSearchProvider
    private let photon: any PlaceSearchProvider & NearbyRouteSearchProvider
    private let settings: MapSettings
    private var suggestionGeneration = UUID()
    private(set) var lastFallbackUsed: String?

    var providerConfigurationSignature: String {
        "\(settings.searchProvider.rawValue)|\(settings.poiProvider.rawValue)|\(settings.lowDataMode)|\(Locale.current.identifier)"
    }

    var isCategorySearchDisabled: Bool {
        settings.poiProvider == .off
    }

    init(
        settings: MapSettings,
        apple: (any PlaceSearchProvider & NearbyRouteSearchProvider)? = nil,
        photon: (any PlaceSearchProvider & NearbyRouteSearchProvider)? = nil
    ) {
        self.settings = settings
        self.apple = apple ?? ApplePlaceSearchProvider()
        self.photon = photon ?? PhotonPlaceSearchProvider()
    }

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        cancelSuggestions()
        let token = suggestionGeneration
        switch settings.searchProvider {
        case .appleMaps:
            apple.suggest(query, region: region, inVisibleRegion: inVisibleRegion) { [weak self] suggestions in
                guard let self, self.suggestionGeneration == token else { return }
                onUpdate(suggestions)
            }
        case .automaticHybrid:
            apple.suggest(query, region: region, inVisibleRegion: inVisibleRegion) { [weak self] appleSuggestions in
                guard let self, self.suggestionGeneration == token else { return }
                if appleSuggestions.count >= 3 || query.count < 3 || self.settings.lowDataMode {
                    // Cancel any in-flight Photon augmentation spawned by an earlier sparse Apple callback.
                    self.photon.cancelSuggestions()
                    onUpdate(appleSuggestions)
                    return
                }
                // Augment sparse Apple autocomplete with Photon suggestions (F-006).
                // Cancel any prior Photon suggestion pass so intermediate Apple callbacks never race.
                onUpdate(appleSuggestions)
                self.photon.cancelSuggestions()
                self.photon.suggest(query, region: region, inVisibleRegion: inVisibleRegion) { [weak self] photonSuggestions in
                    guard let self, self.suggestionGeneration == token else { return }
                    var merged = appleSuggestions
                    // SEARCH-002: two branches of the same brand can share a title but have
                    // different addresses. Deduplicate on title + address, never on title alone.
                    var seen = Set(appleSuggestions.map(Self.suggestionKey))
                    for item in photonSuggestions where !seen.contains(Self.suggestionKey(item)) {
                        merged.append(item)
                        seen.insert(Self.suggestionKey(item))
                        if merged.count >= 8 { break }
                    }
                    onUpdate(merged)
                }
            }
        case .photonOSM:
            photon.suggest(query, region: region, inVisibleRegion: inVisibleRegion) { [weak self] results in
                guard let self, self.suggestionGeneration == token else { return }
                if !results.isEmpty {
                    onUpdate(results)
                } else {
                    self.apple.suggest(query, region: region, inVisibleRegion: inVisibleRegion) { [weak self] appleResults in
                        guard let self, self.suggestionGeneration == token else { return }
                        onUpdate(appleResults)
                    }
                }
            }
        }
    }

    func cancelSuggestions() {
        suggestionGeneration = UUID()
        apple.cancelSuggestions()
        photon.cancelSuggestions()
    }

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        try await execute(for: query, region: region, inVisibleRegion: inVisibleRegion).places
    }

    func execute(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> SearchExecutionOutcome {
        try Task.checkCancellation()
        let searchMode = settings.searchProvider
        let poiMode = settings.poiProvider
        let lowData = settings.lowDataMode
        let center = GeoPoint(coordinate: region.center)
        let parsed = SearchIntentParser.parse(query, inVisibleRegion: inVisibleRegion)

        if case .category = query {
            switch poiMode {
            case .off:
                lastFallbackUsed = nil
                return SearchExecutionOutcome(places: [], fallbackUsed: nil, partialFailure: false, providerCalls: 0)
            case .appleOnly:
                let items = try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
                try Task.checkCancellation()
                lastFallbackUsed = nil
                return SearchExecutionOutcome(places: items, fallbackUsed: nil, partialFailure: false, providerCalls: 1)
            case .openDataOnly:
                // Strict OpenStreetMap / Photon-only policy: never silently fall back to Apple Maps.
                let items = try await photon.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
                try Task.checkCancellation()
                lastFallbackUsed = nil
                return SearchExecutionOutcome(places: items, fallbackUsed: nil, partialFailure: false, providerCalls: 1)
            case .automaticHybrid:
                return try await runHybridQuery(query, parsed: parsed, region: region,
                                                inVisibleRegion: inVisibleRegion, center: center,
                                                lowDataMode: lowData)
            }
        }

        switch searchMode {
        case .appleMaps:
            let items = try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
            try Task.checkCancellation()
            lastFallbackUsed = nil
            return SearchExecutionOutcome(places: items, fallbackUsed: nil, partialFailure: false, providerCalls: 1)
        case .photonOSM:
            var photonFailed = false
            do {
                let results = try await photon.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
                try Task.checkCancellation()
                if !results.isEmpty {
                    lastFallbackUsed = nil
                    return SearchExecutionOutcome(places: results, fallbackUsed: nil, partialFailure: false, providerCalls: 1)
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                try Task.checkCancellation()
                photonFailed = true
                Diagnostics.search.debug("Photon search failed, falling back to Apple Maps.")
            }
            let fallbackName = PlaceProviderKind.appleMaps.displayName
            let appleResults = try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
            try Task.checkCancellation()
            lastFallbackUsed = fallbackName
            return SearchExecutionOutcome(
                places: appleResults,
                fallbackUsed: fallbackName,
                partialFailure: photonFailed,
                providerCalls: 2
            )
        case .automaticHybrid:
            return try await runHybridQuery(query, parsed: parsed, region: region,
                                            inVisibleRegion: inVisibleRegion, center: center,
                                            lowDataMode: lowData)
        }
    }

    /// True Hybrid Search 3.0 (fixes audit F-006 + prevents distant secondary flood):
    /// evaluates Apple result quality and augments sparse or geographically irrelevant results with Photon/OSM,
    /// returning deduplicated candidates so SearchEngine performs a single refine + rank pass.
    private func runHybridQuery(
        _ query: SearchQuery,
        parsed: ParsedSearchQuery,
        region: MKCoordinateRegion,
        inVisibleRegion: Bool,
        center: GeoPoint?,
        lowDataMode: Bool
    ) async throws -> SearchExecutionOutcome {
        try Task.checkCancellation()
        var appleResults: [PlaceResult] = []
        var appleError: Error?
        var calls = 1
        do {
            appleResults = try await apple.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            appleError = error
            Diagnostics.search.debug("Apple search failed in hybrid mode, trying Photon/OSM.")
        }
        try Task.checkCancellation()

        let needsPhoton = HybridSearchQualityEvaluator.shouldAugmentWithSecondary(
            primaryResults: appleResults,
            query: query,
            parsed: parsed,
            center: center,
            lowDataMode: lowDataMode
        )
        guard needsPhoton else {
            lastFallbackUsed = nil
            return SearchExecutionOutcome(
                places: PlaceResult.unique(appleResults),
                fallbackUsed: nil,
                partialFailure: false,
                providerCalls: calls
            )
        }

        calls += 1
        var photonResults: [PlaceResult] = []
        var fallbackName: String?
        var partialFailure = appleError != nil
        do {
            photonResults = try await photon.results(for: query, region: region, inVisibleRegion: inVisibleRegion)
            try Task.checkCancellation()
            if appleResults.isEmpty && !photonResults.isEmpty {
                fallbackName = PlaceProviderKind.photonOSM.displayName
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            partialFailure = true
            if appleResults.isEmpty, let appleError {
                throw appleError
            }
        }

        // Anti-flood protection: when primary already returned strong local results for a local query,
        // do not let distant (> 50 km) non-exact secondary results drown them out.
        let filteredSecondary: [PlaceResult]
        if parsed.intent.isLocalBiased, let center,
           appleResults.contains(where: { $0.point.distance(to: center) <= 25_000 }) {
            filteredSecondary = photonResults.filter { candidate in
                candidate.point.distance(to: center) <= 50_000 ||
                    SearchIntentParser.normalize(candidate.title) == parsed.normalizedQuery
            }
        } else {
            filteredSecondary = photonResults
        }

        let combined = PlaceResult.unique(appleResults + filteredSecondary)
        lastFallbackUsed = fallbackName
        return SearchExecutionOutcome(
            places: combined,
            fallbackUsed: fallbackName,
            partialFailure: partialFailure,
            providerCalls: calls
        )
    }

    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        try Task.checkCancellation()
        switch settings.poiProvider {
        case .off:
            return []
        case .openDataOnly:
            return try await photon.nearby(category, center: center, radius: radius)
        case .appleOnly, .automaticHybrid:
            return try await apple.nearby(category, center: center, radius: radius)
        }
    }

    func cancelSearch() {
        apple.cancelSearch()
        photon.cancelSearch()
    }

    private static func suggestionKey(_ suggestion: PlaceSuggestion) -> String {
        let title = suggestion.title
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let address = suggestion.subtitle
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return "\(title)|\(address)"
    }
}

private extension String {
    var nilIfEmpty: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
