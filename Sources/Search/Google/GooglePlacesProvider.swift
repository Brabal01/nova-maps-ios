import Contacts
import MapKit
import OSLog

/// Experimental Google Places search provider.
///
/// The provider is opt-in, never a default and never used silently: it is only reached when the user
/// selects it in Settings. It performs read-only searches of the public Google Maps web interface with
/// no account, no API key, no billing and no fabricated consent, and it returns Google-labelled
/// results that are kept isolated from other providers. Any restriction, consent wall, CAPTCHA, rate
/// limit or unexpected payload makes it unavailable; the caller then falls back to Apple + Photon.
@MainActor
final class GooglePlacesPlaceSearchProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
    private let client: GooglePlacesClient
    private var suggestionGeneration = UUID()
    private var suggestionTask: Task<Void, Never>?

    private(set) var availability: GooglePlacesAvailability = .unknown
    private(set) var lastFailure: String?

    init(configuration: GooglePlacesClient.Configuration = .init()) {
        client = GooglePlacesClient(configuration: configuration)
    }

    // MARK: - PlaceSearchProvider

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        cancelSuggestions()
        let generation = UUID()
        suggestionGeneration = generation
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, let center = GeoPoint(coordinate: region.center) else {
            onUpdate([])
            return
        }
        GooglePlacesStatusStore.shared.recordConnecting()
        let span = Self.spanMeters(for: region)
        suggestionTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let records = try await client.search(query: trimmed, near: center, spanMeters: span)
                let unique = Self.deduplicated(records)
                guard !Task.isCancelled, self.suggestionGeneration == generation else { return }
                self.availability = await client.availability
                let diagnostics = await client.diagnostics
                GooglePlacesStatusStore.shared.recordSuccess(
                    records: records.count, converted: unique.count, diagnostics: diagnostics
                )
                onUpdate(unique.prefix(6).map { record in
                    PlaceSuggestion(
                        title: record.name,
                        subtitle: record.subtitle ?? "",
                        provider: .googlePlaces,
                        token: .google(record)
                    )
                })
            } catch {
                guard !Task.isCancelled, self.suggestionGeneration == generation else { return }
                self.lastFailure = String(describing: error)
                self.availability = await client.availability
                GooglePlacesStatusStore.shared.recordFailure(
                    (error as? GooglePlacesError) ?? .transport,
                    diagnostics: await client.diagnostics
                )
                onUpdate([])
            }
        }
    }

    func cancelSuggestions() {
        suggestionGeneration = UUID()
        suggestionTask?.cancel()
        suggestionTask = nil
    }

    func cancelSearch() {}

    func results(for query: SearchQuery, region: MKCoordinateRegion,
                 inVisibleRegion: Bool) async throws -> [PlaceResult] {
        guard let center = GeoPoint(coordinate: region.center) else {
            throw GooglePlacesError.malformedResponse
        }
        let text = Self.searchText(for: query)
        guard !text.isEmpty else { throw GooglePlacesError.empty }
        GooglePlacesStatusStore.shared.recordConnecting()
        do {
            let records = try await client.search(query: text, near: center, spanMeters: Self.spanMeters(for: region))
            availability = await client.availability
            let uniqueRecords = Self.deduplicated(records)
            let results = PlaceResult.unique(uniqueRecords.prefix(24).compactMap(Self.makePlaceResult(from:)))
            let diagnostics = await client.diagnostics
            guard !results.isEmpty else {
                GooglePlacesStatusStore.shared.recordEmpty(diagnostics: diagnostics)
                throw GooglePlacesError.empty
            }
            GooglePlacesStatusStore.shared.recordSuccess(
                records: records.count, converted: results.count, diagnostics: diagnostics
            )
            lastFailure = nil
            return results
        } catch {
            if (error as? GooglePlacesError) != .empty {
                GooglePlacesStatusStore.shared.recordFailure(
                    (error as? GooglePlacesError) ?? .transport,
                    diagnostics: await client.diagnostics
                )
            }
            throw error
        }
    }

    // MARK: - NearbyRouteSearchProvider

    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        let span = min(max(radius * 2, 1_000), 60_000)
        GooglePlacesStatusStore.shared.recordConnecting()
        let records = try await client.search(query: category.displayTitle, near: center, spanMeters: span)
        availability = await client.availability
        let results = PlaceResult.unique(Self.deduplicated(records).prefix(12).compactMap(Self.makePlaceResult(from:)))
        GooglePlacesStatusStore.shared.recordSuccess(
            records: records.count, converted: results.count, diagnostics: await client.diagnostics
        )
        guard !results.isEmpty else { throw GooglePlacesError.empty }
        return Array(results)
    }

    /// Repeated records collapse only on a reliable Google identity, never on name similarity alone.
    static func deduplicated(_ records: [GooglePlaceRecord]) -> [GooglePlaceRecord] {
        var seen = Set<String>()
        var kept: [GooglePlaceRecord] = []
        kept.reserveCapacity(records.count)
        for record in records {
            let key: String
            if let placeID = record.placeID, !placeID.isEmpty {
                key = "place:\(placeID)"
            } else if let featureID = record.featureID, !featureID.isEmpty {
                key = "feature:\(featureID)"
            } else {
                let lat = Int((record.latitude * 100_000).rounded())
                let lon = Int((record.longitude * 100_000).rounded())
                key = "geo:\(record.name.lowercased())|\(lat)|\(lon)"
            }
            if seen.insert(key).inserted { kept.append(record) }
        }
        return kept
    }

    // MARK: - Mapping

    static func makePlaceResult(from record: GooglePlaceRecord) -> PlaceResult? {
        guard let point = GeoPoint(latitude: record.latitude, longitude: record.longitude) else { return nil }
        let address = CNMutablePostalAddress()
        if let subtitle = record.subtitle, !subtitle.isEmpty {
            let parts = subtitle.split(separator: ",", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            if let first = parts.first { address.street = first }
            if parts.count > 1 { address.city = parts[1] }
        }
        let placemark = MKPlacemark(coordinate: point.coordinate, postalAddress: address)
        let item = MKMapItem(placemark: placemark)
        item.name = record.name
        if let website = record.website, let url = URL(string: website) { item.url = url }
        let resolvedCategory = Self.category(for: record.category)
        if let mapKitCategory = resolvedCategory?.mapKitCategories.first {
            item.pointOfInterestCategory = mapKitCategory
        }
        return PlaceResult(
            item: item,
            point: point,
            provider: .googlePlaces,
            externalID: PlaceIdentifier(
                provider: .googlePlaces,
                rawValue: record.featureID ?? record.placeID ?? "\(record.latitude),\(record.longitude)"
            ),
            customSubtitle: record.subtitle,
            customCategory: resolvedCategory,
            googleRecord: record
        )
    }

    static func category(for text: String?) -> PlaceCategory? {
        guard let text else { return nil }
        let value = text.lowercased()
        func matches(_ needles: [String]) -> Bool { needles.contains { value.contains($0) } }
        if matches(["restaurace", "restaurant", "pizzerie", "pizza", "bistro", "hospoda"]) { return .restaurants }
        if matches(["kavárna", "kavarna", "cafe", "café", "coffee"]) { return .cafes }
        if matches(["supermarket", "potraviny", "grocery"]) { return .supermarkets }
        if matches(["hotel", "penzion", "ubytování"]) { return .hotels }
        if matches(["čerpací", "cerpaci", "fuel", "gas station", "petrol"]) { return .fuel }
        if matches(["parkoviště", "parkoviste", "parking"]) { return .parking }
        if matches(["lékárna", "lekarna", "pharmacy"]) { return .pharmacies }
        if matches(["atm", "bankomat", "bank"]) { return .atms }
        if matches(["nádraží", "nadrazi", "transit", "station", "zastávka"]) { return .transit }
        if matches(["nabíj", "nabij", "charging", "ev charger"]) { return .charging }
        if matches(["muzeum", "památ", "pamat", "museum", "landmark", "gallery", "galerie"]) { return .sights }
        if matches(["hospital", "nemocnice", "clinic"]) { return .hospitals }
        if matches(["obchod", "shop", "store", "nákupní", "nakupni", "mall", "centrum"]) { return .shops }
        return nil
    }

    static func searchText(for query: SearchQuery) -> String {
        switch query {
        case let .text(raw): raw
        case let .category(category): category.displayTitle
        case let .suggestion(suggestion): suggestion.title
        }
    }

    static func spanMeters(for region: MKCoordinateRegion) -> Double {
        let latitude = abs(region.span.latitudeDelta) * 111_320
        let longitude = abs(region.span.longitudeDelta) * 111_320
            * cos(region.center.latitude * .pi / 180)
        let span = max(latitude, longitude)
        guard span.isFinite, span > 0 else { return 20_000 }
        return min(max(span, 1_000), 200_000)
    }
}
