import MapKit
import XCTest
@testable import NovaMaps

/// V6.4 Checkpoint 3 — Google Places parsing and mapping.
///
/// The fixture below reproduces the *structure* observed from a live response (a place array with a
/// feature identifier, name, geo pair, address pair, rating pair, website and category). It contains
/// no copied Google content and no user data.
@MainActor
final class V64GooglePlacesTests: XCTestCase {
    private func payload(record: String) -> Data {
        Data((")]}'\n[[\"Šantovka\",[[\(record)]]]]").utf8)
    }

    private let santovkaRecord = """
    null,null,null,null,null,null,null,null,"id-token","2ahUKE",
    ["Polská 1","779 00 Olomouc 9"],null,
    [null,null,null,[null,"Recenze: 16377"],null,null,null,4.4,16377],null,null,
    ["https://www.galeriesantovka.cz/","galeriesantovka.cz"],null,
    [null,null,49.5871442,17.2576986],
    "0x47124e625037f99b:0xe9264ba71d69a85a","Galerie Šantovka",null,["Nákupní centrum"]
    """

    func testParserExtractsObservedRecordShape() throws {
        let records = GooglePlacesParser.records(from: payload(record: santovkaRecord))
        XCTAssertEqual(records.count, 1)
        let record = try XCTUnwrap(records.first)

        XCTAssertEqual(record.name, "Galerie Šantovka")
        XCTAssertEqual(record.latitude, 49.5871442, accuracy: 0.0000001)
        XCTAssertEqual(record.longitude, 17.2576986, accuracy: 0.0000001)
        XCTAssertEqual(record.featureID, "0x47124e625037f99b:0xe9264ba71d69a85a")
        XCTAssertEqual(try XCTUnwrap(record.rating), 4.4, accuracy: 0.001)
        XCTAssertEqual(record.reviewCount, 16_377)
        XCTAssertEqual(record.website, "https://www.galeriesantovka.cz/")
        XCTAssertEqual(record.category, "Nákupní centrum")
        XCTAssertEqual(record.subtitle, "Polská 1, 779 00 Olomouc 9")
    }

    func testParserIgnoresHtmlConsentAndMalformedPayloads() {
        XCTAssertTrue(GooglePlacesParser.records(from: Data("<!DOCTYPE html><html>consent</html>".utf8)).isEmpty)
        XCTAssertTrue(GooglePlacesParser.records(from: Data()).isEmpty)
        XCTAssertTrue(GooglePlacesParser.records(from: Data(")]}'not json".utf8)).isEmpty)
    }

    func testParserRejectsRecordWithoutValidCoordinates() {
        let broken = """
        null,null,null,null,null,null,null,null,"id","token",
        ["Polská 1","779 00 Olomouc 9"],null,null,
        "0x47124e625037f99b:0xe9264ba71d69a85a","Bez souřadnic"
        """
        XCTAssertTrue(GooglePlacesParser.records(from: payload(record: broken)).isEmpty)
    }

    func testParserDeduplicatesIdenticalFeatureIDs() {
        let duplicated = santovkaRecord + "," + santovkaRecord
        let records = GooglePlacesParser.records(from: payload(record: duplicated))
        XCTAssertEqual(records.count, 1)
    }

    // MARK: - Request parameter (independently built)

    func testSearchParameterCarriesQueryAndCentre() {
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let parameter = GooglePlacesClient.searchParameter(query: "Šantovka", center: point, spanMeters: 20_000)
        XCTAssertTrue(parameter.hasPrefix("!1sŠantovka"))
        XCTAssertTrue(parameter.contains("!3d49.593800"))
        XCTAssertTrue(parameter.contains("!2d17.250900"))
        XCTAssertTrue(parameter.contains("!1d20000.000000"))
        // The `!` delimiter must never leak from the user query into the parameter.
        let sanitized = GooglePlacesClient.searchParameter(query: "a!b", center: point, spanMeters: 1)
        XCTAssertTrue(sanitized.hasPrefix("!1sa b"))
        // Span is clamped into the supported window.
        XCTAssertTrue(sanitized.contains("!1d1000.000000"))
    }

    // MARK: - Mapping into the existing search model

    func testRecordMapsToIsolatedGooglePlaceResult() throws {
        let records = GooglePlacesParser.records(from: payload(record: santovkaRecord))
        let record = try XCTUnwrap(records.first)
        let result = try XCTUnwrap(GooglePlacesPlaceSearchProvider.makePlaceResult(from: record))

        XCTAssertEqual(result.provider, .googlePlaces)
        XCTAssertTrue(result.provider.requiresLicenseIsolation)
        XCTAssertEqual(result.item.name, "Galerie Šantovka")
        XCTAssertEqual(result.point.latitude, 49.5871442, accuracy: 0.0000001)
        XCTAssertEqual(result.customSubtitle, "Polská 1, 779 00 Olomouc 9")
        XCTAssertEqual(result.customCategory, .shops)
        XCTAssertEqual(result.externalID?.provider, .googlePlaces)
        XCTAssertEqual(result.externalID?.rawValue, record.featureID)
    }

    func testCategoryMappingCoversCzechAndEnglishLabels() {
        XCTAssertEqual(GooglePlacesPlaceSearchProvider.category(for: "Nákupní centrum"), .shops)
        XCTAssertEqual(GooglePlacesPlaceSearchProvider.category(for: "Restaurant"), .restaurants)
        XCTAssertEqual(GooglePlacesPlaceSearchProvider.category(for: "Kavárna"), .cafes)
        XCTAssertEqual(GooglePlacesPlaceSearchProvider.category(for: "Supermarket"), .supermarkets)
        XCTAssertEqual(GooglePlacesPlaceSearchProvider.category(for: "Čerpací stanice"), .fuel)
        XCTAssertNil(GooglePlacesPlaceSearchProvider.category(for: "Neznámá kategorie"))
        XCTAssertNil(GooglePlacesPlaceSearchProvider.category(for: nil))
    }

    func testSpanConversionIsBounded() {
        let wide = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
                                      span: MKCoordinateSpan(latitudeDelta: 10, longitudeDelta: 10))
        XCTAssertLessThanOrEqual(GooglePlacesPlaceSearchProvider.spanMeters(for: wide), 200_000)

        let narrow = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
                                        span: MKCoordinateSpan(latitudeDelta: 0.00001, longitudeDelta: 0.00001))
        XCTAssertGreaterThanOrEqual(GooglePlacesPlaceSearchProvider.spanMeters(for: narrow), 1_000)
    }

    func testRetiredGoogleSuggestionTokenDoesNotResolveOrFetch() async throws {
        let records = GooglePlacesParser.records(from: payload(record: santovkaRecord))
        let record = try XCTUnwrap(records.first)
        let suggestion = PlaceSuggestion(
            title: record.name,
            subtitle: record.subtitle ?? "",
            provider: .googlePlaces,
            token: .google(record)
        )

        let coordinator = PlaceSelectionCoordinator()
        var resolved: PlaceResult?
        coordinator.resolveSuggestion(
            suggestion,
            provider: ApplePlaceSearchProvider(),
            region: MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
                                       span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)),
            inVisibleRegion: false,
            onCategory: { _ in },
            onResolved: { resolved = $0 },
            onMultiple: { _ in }
        )
        for _ in 0..<20 {
            if !coordinator.isResolving { break }
            try await Task.sleep(for: .milliseconds(10))
        }
        XCTAssertNil(resolved)
        XCTAssertFalse(coordinator.isResolving)
    }
}
