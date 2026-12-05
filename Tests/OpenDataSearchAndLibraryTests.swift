import Foundation
import MapKit
import XCTest
@testable import NovaMaps

@MainActor
final class OpenDataSearchAndLibraryTests: XCTestCase {
    private func makeDate(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> (Date, Calendar) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = DateComponents(year: year, month: month, day: day, hour: hour, minute: minute)
        return (calendar.date(from: components)!, calendar)
    }

    func testOpeningHoursParser247AndWeekdaySchedule() {
        let parsed247 = OpeningHoursParser.parse("24/7")
        XCTAssertEqual(parsed247?.state, .open24Hours)
        XCTAssertEqual(parsed247?.schedule.count, 7)

        // 2026-12-07 is a Monday
        let (mondayOpen, cal) = makeDate(year: 2026, month: 12, day: 7, hour: 10, minute: 30)
        let openResult = OpeningHoursParser.parse("Mo-Fr 08:00-18:00; Sa 09:00-13:00; Su off", at: mondayOpen, calendar: cal)
        XCTAssertEqual(openResult?.state, .open(closesAt: "18:00"))

        let (mondayEvening, _) = makeDate(year: 2026, month: 12, day: 7, hour: 19, minute: 15)
        let closedResult = OpeningHoursParser.parse("Mo-Fr 08:00-18:00; Sa 09:00-13:00; Su off", at: mondayEvening, calendar: cal)
        XCTAssertEqual(closedResult?.state, .closed(opensAt: "08:00"))

        // Overnight spillover: Friday 18:00-02:00 checked Saturday 01:00 (2026-12-12 is Saturday)
        let (saturdayNight, _) = makeDate(year: 2026, month: 12, day: 12, hour: 1, minute: 0)
        let overnightResult = OpeningHoursParser.parse("Fr 18:00-02:00", at: saturdayNight, calendar: cal)
        XCTAssertEqual(overnightResult?.state, .open(closesAt: "02:00"))
    }

    func testPlaceEntityMatcherStrictlyRejectsWrongNearbyBusiness() {
        let origin = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let closeSame = GeoPoint(latitude: 49.5939, longitude: 17.2510)!
        let farSame = GeoPoint(latitude: 49.5960, longitude: 17.2509)!

        XCTAssertTrue(PlaceEntityMatcher.isMatch(
            targetName: "Kavárna Na Rohu",
            targetPoint: origin,
            candidateName: "Kavarna Na Rohu",
            candidatePoint: closeSame
        ))

        // Different business right next door (15 m away) must NOT match
        XCTAssertFalse(PlaceEntityMatcher.isMatch(
            targetName: "Kavárna Na Rohu",
            targetPoint: origin,
            candidateName: "Lékárna Dr. Max",
            candidatePoint: closeSame
        ))

        // Same name > 200 m away must NOT match without exact OSM ID
        XCTAssertFalse(PlaceEntityMatcher.isMatch(
            targetName: "Kavárna Na Rohu",
            targetPoint: origin,
            candidateName: "Kavárna Na Rohu",
            candidatePoint: farSame
        ))
    }

    func testPhotonGeoJSONParsingAndCrossProviderDeduplication() throws {
        let json = """
        {
          "features": [
            {
              "geometry": { "coordinates": [17.2509, 49.5938] },
              "properties": {
                "osm_id": 123456,
                "osm_type": "N",
                "osm_key": "amenity",
                "osm_value": "cafe",
                "name": "Café Mahler",
                "street": "Horní náměstí",
                "housenumber": "12",
                "city": "Olomouc",
                "country": "Czechia"
              }
            }
          ]
        }
        """.data(using: .utf8)!

        let records = try PhotonPlaceSearchProvider.parseGeoJSON(json)
        XCTAssertEqual(records.count, 1)
        XCTAssertEqual(records[0].name, "Café Mahler")
        XCTAssertEqual(records[0].osmIdentifier, "N123456")

        let photonPlace = PhotonPlaceSearchProvider.makePlaceResult(from: records[0])
        XCTAssertEqual(photonPlace.provider, .photonOSM)
        XCTAssertEqual(photonPlace.category, .cafes)

        // Duplicate at nearly identical location with diacritic difference deduplicates cleanly
        let duplicate = PlaceResult(
            item: photonPlace.item,
            point: GeoPoint(latitude: 49.59385, longitude: 17.25095)!,
            provider: .appleMaps
        )
        let unique = PlaceResult.unique([photonPlace, duplicate])
        XCTAssertEqual(unique.count, 1)
    }

    func testLocalLibraryV1BackwardCompatibilityCollectionsAndImportExport() throws {
        let suiteName = "cz.novamaps.tests.library.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        // Seed legacy V1-V5.2 pin JSON (without note, collectionID, coordinate, createdAt, provider)
        let legacyJSON = """
        [
          {
            "id": "11111111-1111-1111-1111-111111111111",
            "reference": { "coordinate": { "_0": { "latitude": 49.5938, "longitude": 17.2509 } } },
            "name": "Legacy Favorite",
            "role": "favorite"
          }
        ]
        """.data(using: .utf8)!
        defaults.set(legacyJSON, forKey: "library.pins.v1")

        let library = LocalLibrary(defaults: defaults)
        XCTAssertEqual(library.pins.count, 1)
        XCTAssertEqual(library.pins[0].name, "Legacy Favorite")
        XCTAssertNotNil(library.pins[0].resolvedCoordinate)

        let collection = library.createCollection(name: "Weekend Trips", icon: "mountain.2.fill", colorHex: "34C759", isVisibleOnMap: true)
        library.save(
            reference: .openPlace(provider: .photonOSM, id: "N999", point: GeoPoint(latitude: 49.60, longitude: 17.26)!),
            name: "Lookout Tower",
            role: .favorite,
            note: "Great sunset view",
            collectionID: collection.id,
            provider: .photonOSM
        )
        XCTAssertEqual(library.collections.count, 1)
        XCTAssertEqual(library.pins.count, 2)
        XCTAssertEqual(library.mapVisiblePins.count, 1)

        let exported = try library.exportArchiveData()

        // Import into a fresh library and verify roundtrip + duplicate protection
        let suiteName2 = "cz.novamaps.tests.library2.\(UUID().uuidString)"
        let defaults2 = UserDefaults(suiteName: suiteName2)!
        defer { defaults2.removePersistentDomain(forName: suiteName2) }

        let targetLibrary = LocalLibrary(defaults: defaults2)
        let firstImport = try targetLibrary.importArchiveData(exported)
        XCTAssertEqual(firstImport.collectionsAdded, 1)
        XCTAssertEqual(firstImport.pinsAdded, 2)

        let secondImport = try targetLibrary.importArchiveData(exported)
        XCTAssertEqual(secondImport.collectionsAdded, 0)
        XCTAssertEqual(secondImport.pinsAdded, 0)
    }

    func testPhotonRateLimitAndOfflineAreTypedForFallback() async throws {
        let region = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 49.59, longitude: 17.25),
            span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05)
        )

        PhotonTransportStub.stub = .status(429)
        let throttledProvider = PhotonPlaceSearchProvider(session: PhotonTransportStub.session())
        do {
            _ = try await throttledProvider.results(for: .text("kavarna"), region: region,
                                                     inVisibleRegion: false)
            XCTFail("HTTP 429 must not be treated as an empty result")
        } catch {
            XCTAssertEqual(error as? RoutingIssue, .throttled)
        }

        PhotonTransportStub.stub = .failure(URLError(.notConnectedToInternet))
        let offlineProvider = PhotonPlaceSearchProvider(session: PhotonTransportStub.session())
        do {
            _ = try await offlineProvider.results(for: .text("kavarna"), region: region,
                                                   inVisibleRegion: false)
            XCTFail("Offline transport must surface as offline")
        } catch {
            XCTAssertEqual(error as? RoutingIssue, .offline)
        }
    }
}

private final class PhotonTransportStub: URLProtocol {
    enum Stub {
        case status(Int)
        case failure(Error)
    }

    static var stub: Stub = .status(200)

    static func session() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [PhotonTransportStub.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        switch Self.stub {
        case let .status(code):
            let response = HTTPURLResponse(url: request.url!, statusCode: code,
                                           httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data("{}".utf8))
            client?.urlProtocolDidFinishLoading(self)
        case let .failure(error):
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    override func stopLoading() {}
}
