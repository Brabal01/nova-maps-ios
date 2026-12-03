import Contacts
import Foundation
import MapKit
import XCTest
@testable import NovaMaps

private final class CountingEnrichmentNetworkClient: EnrichmentNetworkClient, @unchecked Sendable {
    private let lock = NSLock()
    private(set) var requestCount = 0

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        lock.lock()
        requestCount += 1
        lock.unlock()
        throw URLError(.notConnectedToInternet)
    }

    func data(from url: URL) async throws -> (Data, URLResponse) {
        lock.lock()
        requestCount += 1
        lock.unlock()
        throw URLError(.notConnectedToInternet)
    }
}

@MainActor
final class POIDataSafetyTests: XCTestCase {
    private func makeIsolatedSettings() -> (MapSettings, UserDefaults, String) {
        let suite = "cz.novamaps.tests.poi.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (MapSettings(defaults: defaults), defaults, suite)
    }

    func testAutomaticUnverifiedEnrichmentIsDisabled() {
        let (settings, defaults, suite) = makeIsolatedSettings()
        defer { defaults.removePersistentDomain(forName: suite) }

        XCTAssertFalse(PlaceEnrichmentPolicy.isTemporarilySuspended)
        XCTAssertFalse(settings.externalPlaceEnrichmentEnabled)
        XCTAssertEqual(settings.searchProvider, .automaticHybrid)
        XCTAssertFalse(PlaceEnrichmentPolicy.isAllowed(settings: settings))

        // Opt-in alone is not enough: only a Photon result with a verified OSM identity is eligible.
        settings.externalPlaceEnrichmentEnabled = true
        XCTAssertTrue(PlaceEnrichmentPolicy.isAllowed(settings: settings))
        let appleSelection = MapSelection(point: GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
                                          name: "Apple place")
        XCTAssertFalse(PlaceEnrichmentPolicy.isAllowed(settings: settings, selection: appleSelection))
        let photonSelection = MapSelection(
            point: GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            name: "Photon place",
            provider: .photonOSM,
            externalID: PlaceIdentifier(provider: .photonOSM, rawValue: "N123456")
        )
        XCTAssertTrue(PlaceEnrichmentPolicy.isAllowed(settings: settings, selection: photonSelection))
    }

    func testDisabledEnrichmentDoesNotCallNetwork() async {
        let (settings, defaults, suite) = makeIsolatedSettings()
        defer { defaults.removePersistentDomain(forName: suite) }

        let spy = CountingEnrichmentNetworkClient()
        let service = PlaceEnrichmentService(network: spy)
        let selection = MapSelection(
            point: GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            name: "Hotel Slavia",
            provider: .appleMaps
        )

        service.enrich(selection: selection, settings: settings, isOffline: false)
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(spy.requestCount, 0)
        XCTAssertEqual(service.status, .idle)
        XCTAssertNil(service.details)
    }

    func testUnverifiedPlaceDataIsNotPresentedAsConfirmed() async {
        let (settings, defaults, suite) = makeIsolatedSettings()
        defer { defaults.removePersistentDomain(forName: suite) }

        let spy = CountingEnrichmentNetworkClient()
        let service = PlaceEnrichmentService(network: spy)
        let selection = MapSelection(
            point: GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            name: "Restaurace Slavia",
            provider: .photonOSM
        )

        service.enrich(selection: selection, settings: settings, isOffline: false)
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertNil(service.details?.openingHours)
        XCTAssertNil(service.details?.phone)
        XCTAssertNil(service.details?.website)
        XCTAssertNil(service.details?.photos)
    }

    func testNativeProviderDetailsRemainAvailable() {
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let address = CNMutablePostalAddress()
        address.street = "Horní náměstí 1"
        address.city = "Olomouc"
        let item = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate, postalAddress: address))
        item.name = "Native Cafe"
        item.phoneNumber = "+420 585 000 000"
        item.url = URL(string: "https://example.org")

        let selection = MapSelection(point: point, item: item, provider: .appleMaps)
        XCTAssertEqual(selection.title, "Native Cafe")
        XCTAssertEqual(selection.item?.phoneNumber, "+420 585 000 000")
        XCTAssertEqual(selection.item?.url?.absoluteString, "https://example.org")
    }

    func testSearchStillWorksWithoutEnrichment() async throws {
        let point = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let mockProvider = MockSearchProvider(results: [
            PlaceResult(item: MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate)), point: point, provider: .appleMaps)
        ])
        let engine = SearchEngine(provider: mockProvider)
        let region = MKCoordinateRegion(center: point.coordinate, latitudinalMeters: 2_000, longitudinalMeters: 2_000)

        engine.run(.text("Slavia"), region: region)
        try? await Task.sleep(for: .milliseconds(60))

        XCTAssertEqual(engine.places.count, 1)
    }
}

@MainActor
private final class MockSearchProvider: PlaceSearchProvider {
    let stub: [PlaceResult]
    init(results: [PlaceResult]) { self.stub = results }

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        onUpdate([])
    }
    func cancelSuggestions() {}
    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        stub
    }
    func cancelSearch() {}
}
