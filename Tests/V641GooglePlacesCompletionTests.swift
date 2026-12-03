import CoreLocation
import MapKit
import XCTest
@testable import NovaMaps

/// V6.4.1 Checkpoint 2 - Google Places metadata, photo gallery parsing, duplicate-free batches and
/// native traffic bands. Fixtures reproduce the observed response *shape* with synthetic values.
@MainActor
final class V641GooglePlacesCompletionTests: XCTestCase {

    // MARK: - Fixtures

    private func envelope(_ record: String) -> Data {
        Data((")]}'\n[[\"query\",[[\(record)]]]]").utf8)
    }

    private var richRecord: String {
        let dayBlocks = (1...7).map { weekday in
            "[\"day\(weekday)\",\(weekday),[2026,12,\(weekday)],[[\"9-21\"]],0,1]"
        }.joined(separator: ",")

        return """
        "0x47124e625037f99b:0xe9264ba71d69a85a",
        "Testovaci centrum",
        null,
        ["Nakupni centrum"],
        ["Polska 1","779 00 Olomouc 9"],
        [null,null,49.5871442,17.2576986],
        ["https://example.com","example.com"],
        [null,null,null,[null,"Recenze: 123"],null,null,null,4.4,16377],
        [["588 883 902",[["588 883 902",1],["+420 588 883 902",2]],null,"588883902",null,["tel:588883902"]]],
        "Europe/Prague",
        [["Popis mista, ktery je dostatecne dlouhy na to, aby ho parser rozpoznal jako redakcni popis."],
         ["https://www.google.com/local/content/rap/report?d=1"]],
        ["accessibility","Dostupnost",[
            ["/geo/type/establishment_poi/has_wheelchair_accessible_entrance","Bezbarierovy vstup"],
            ["/geo/type/establishment_poi/has_wheelchair_accessible_parking","Bezbarierove parkovani"]
        ]],
        ["amenities","Vybaveni",[["/geo/type/establishment_poi/serves_vegetarian_food","Vegetarianske menu"]]],
        ["€€"],
        "https://lh3.googleusercontent.com/photo-abc=w1200-h900",
        [[\(dayBlocks)],[[null,null,null,null,["Otevreno"],null,null,null,["Otevreno"]]]]
        """
    }

    // MARK: - Search response parsing

    func testParserExtractsPhoneHoursDescriptionFeaturesAndPhoto() throws {
        let records = GooglePlacesParser.records(from: envelope(richRecord))
        let record = try XCTUnwrap(records.first)

        XCTAssertEqual(record.phone, "+420 588 883 902")
        XCTAssertEqual(record.description?.contains("Popis") , true)
        XCTAssertEqual(record.priceLevel, "€€")
        XCTAssertEqual(record.accessibility.count, 2)
        XCTAssertEqual(record.amenities, ["Vegetarianske menu"])
        XCTAssertEqual(record.photoURL?.host, "lh3.googleusercontent.com")
        XCTAssertEqual(record.openingHours?.days.count, 7)
        XCTAssertEqual(record.openingHours?.timeZoneID, "Europe/Prague")
        XCTAssertEqual(record.cid, "16800198641077299290")
        XCTAssertEqual(record.rating, 4.4)
        XCTAssertEqual(record.reviewCount, 16_377)
    }

    func testRecordWithoutOptionalMetadataNeverInventsFields() throws {
        let minimal = """
        "0x1:0x2","Minimal",null,["Kategorie"],["Ulice 1","123 45 Mesto"],
        [null,null,50.0,14.0]
        """
        let record = try XCTUnwrap(GooglePlacesParser.records(from: envelope(minimal)).first)
        XCTAssertNil(record.phone)
        XCTAssertNil(record.description)
        XCTAssertNil(record.openingHours)
        XCTAssertNil(record.photoURL)
        XCTAssertTrue(record.accessibility.isEmpty)
        XCTAssertNil(record.rating)
    }

    // MARK: - Opening hours

    func testOpeningHoursDecidesOnlyWithReliableTimezoneAndSchedule() throws {
        let hours = GoogleOpeningHours(
            days: [
                .init(weekday: 1, name: "Mon", ranges: ["9-21"]),
                .init(weekday: 2, name: "Tue", ranges: ["09:00-21:00"]),
                .init(weekday: 7, name: "Sun", ranges: ["22:00-02:00"])
            ],
            timeZoneID: "Europe/Prague",
            statusText: nil
        )
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Prague")!

        // 2026-12-07 is a Monday.
        let monday10 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 10))!
        let monday22 = calendar.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 22))!
        XCTAssertEqual(hours.isOpen(at: monday10, calendar: calendar), true)
        XCTAssertEqual(hours.isOpen(at: monday22, calendar: calendar), false)

        let withoutTimeZone = GoogleOpeningHours(days: hours.days, timeZoneID: nil, statusText: nil)
        XCTAssertNil(withoutTimeZone.isOpen(at: monday10, calendar: calendar))

        let unparseable = GoogleOpeningHours(
            days: [.init(weekday: 1, name: "Mon", ranges: ["brzy-vecer"])],
            timeZoneID: "Europe/Prague", statusText: nil
        )
        XCTAssertNil(unparseable.isOpen(at: monday10, calendar: calendar))
    }

    // MARK: - Photo gallery RPC

    func testPhotoParameterCarriesFeatureIDCountAndCursor() {
        let first = GooglePlacesClient.photosParameter(featureID: "0x1:0x2", count: 50, cursor: nil)
        XCTAssertTrue(first.contains("\"0x1:0x2\""))
        XCTAssertTrue(first.contains(",50,null,null,1"))
        let second = GooglePlacesClient.photosParameter(featureID: "0x1:0x2", count: 500, cursor: "CURSOR")
        XCTAssertTrue(second.contains(",100,\"CURSOR\",null,1"))
    }

    func testPhotoResponseParsingReadsURLsDatesAndCursor() throws {
        func photoEntry(url: String, date: String) -> String {
            """
            [null,10,12,null,null,null,["\(url)"],null,null,null,null,null,null,null,null,null,null,null,null,null,null,
             [null,null,null,null,null,null,[null,null,null,null,null,null,null,null,\(date)]]]
            """
        }
        let payload = """
        [[\(photoEntry(url: "https://lh3.googleusercontent.com/a=w1200", date: "[2025,12,14,11]")),
          \(photoEntry(url: "https://lh3.googleusercontent.com/b=w1200", date: "[2024,1,2,3]"))],
         null,null,null,null,"NEXT-CURSOR"]
        """
        let row: [[Any]] = [["wrb.fr", "hspqX", payload, "generic"]]
        let rowData = try JSONSerialization.data(withJSONObject: row)
        let response = Data(")]}'\n40\n".utf8) + rowData + Data("\n".utf8)

        let page = try XCTUnwrap(GooglePlacesClient.parsePhotoResponse(response))
        XCTAssertEqual(page.photos.count, 2)
        XCTAssertEqual(page.nextCursor, "NEXT-CURSOR")
        XCTAssertEqual(page.photos.first?.url.host, "lh3.googleusercontent.com")
        XCTAssertNotNil(page.photos.first?.capturedAt)
        XCTAssertEqual(page.photos.first?.resized(width: 400, height: 300).absoluteString,
                       "https://lh3.googleusercontent.com/a=w400-h300-k-no")
    }

    func testPhotoResponseRejectsHtmlAndUnsupportedPayloads() {
        let html = Data("<!DOCTYPE html><html>consent</html>".utf8)
        XCTAssertNil(GooglePlacesClient.parsePhotoResponse(html))
        let empty = Data(")]}'\n1\n[[\"wrb.fr\",\"other\",\"[]\",\"generic\"]]\n".utf8)
        XCTAssertNil(GooglePlacesClient.parsePhotoResponse(empty))
    }

    // MARK: - Duplicate-free batches

    func testGoogleDeduplicationUsesPlaceIDAndKeepsDistinctBranches() {
        let base = GooglePlaceParserTestSupport.record(name: "Pobocka", placeID: "P1", featureID: "0x1:0x1", lat: 49.59)
        let samePlace = GooglePlaceParserTestSupport.record(name: "Pobocka", placeID: "P1", featureID: "0x1:0x9", lat: 49.59)
        let otherBranch = GooglePlaceParserTestSupport.record(name: "Pobocka", placeID: "P2", featureID: "0x2:0x2", lat: 49.60)
        let sameBuildingDifferentBusiness = GooglePlaceParserTestSupport.record(name: "Kavarna", placeID: "P3", featureID: "0x3:0x3", lat: 49.59)

        let unique = GooglePlacesPlaceSearchProvider.deduplicated([base, samePlace, otherBranch, sameBuildingDifferentBusiness])
        XCTAssertEqual(unique.count, 3)
        XCTAssertEqual(unique.map(\.placeID), ["P1", "P2", "P3"])
    }

    func testGoogleResultCarriesTypedRecordForTheDetailView() throws {
        let records = GooglePlacesParser.records(from: envelope(richRecord))
        let record = try XCTUnwrap(records.first)
        let result = try XCTUnwrap(GooglePlacesPlaceSearchProvider.makePlaceResult(from: record))
        XCTAssertEqual(result.googleRecord?.phone, "+420 588 883 902")
        XCTAssertTrue(result.provider.requiresLicenseIsolation)
    }

    // MARK: - Native traffic bands

    private func trafficLeg() -> [GeoPoint] {
        [
            GeoPoint(latitude: 49.5900, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5940, longitude: 17.2500)!,
            GeoPoint(latitude: 49.5980, longitude: 17.2500)!
        ]
    }

    func testTrafficBandsBecomeStableNativePaths() {
        let routeID = UUID()
        let leg = trafficLeg()
        let segments = [
            TrafficSegment(startOffsetMeters: 100, endOffsetMeters: 300, severity: .moderate,
                           source: .structuredFeed, isMeasured: true),
            TrafficSegment(startOffsetMeters: 300, endOffsetMeters: 600, severity: .severe,
                           source: .structuredFeed, isMeasured: true)
        ]
        let paints = DrivingRoutePaint.make(legs: [leg], segments: segments)

        func content() -> RouteMapContent {
            var content = RouteMapContent()
            content.paths.append(.init(id: routeID, geometry: [leg], style: .driving))
            content.drivingPaint[routeID] = paints
            content.appendDrivingBands(routeID: routeID, paints: paints)
            return content
        }

        let first = content()
        let second = content()
        XCTAssertEqual(first.paths, second.paths, "band identity must stay deterministic across rebuilds")

        let bands = first.paths.filter { if case .trafficBand = $0.style { return true } else { return false } }
        XCTAssertEqual(bands.count, paints[0].congestion.count)
        XCTAssertEqual(bands.map(\.style.zRank), Array(repeating: 2, count: bands.count))
    }

    func testTrafficBandsRenderAsNativeSeverityColoredOverlays() throws {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V641BandDelegate(manager: manager)
        map.delegate = delegate

        let routeID = UUID()
        let leg = trafficLeg()
        let segments = [
            TrafficSegment(startOffsetMeters: 100, endOffsetMeters: 300, severity: .moderate,
                           source: .structuredFeed, isMeasured: true),
            TrafficSegment(startOffsetMeters: 300, endOffsetMeters: 600, severity: .severe,
                           source: .structuredFeed, isMeasured: true)
        ]
        let paints = DrivingRoutePaint.make(legs: [leg], segments: segments, traveledMeters: 50)
        var content = RouteMapContent()
        content.paths.append(.init(id: routeID, geometry: [leg], style: .driving))
        content.drivingPaint[routeID] = paints
        content.appendDrivingBands(routeID: routeID, paints: paints)

        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)

        XCTAssertEqual(manager.diagnostics.missingRendererHits, 0)
        let renderers = map.overlays.compactMap { manager.renderer(for: $0) as? MKPolylineRenderer }
        // casing + fill + two congestion bands + traveled prefix
        XCTAssertEqual(renderers.count, 5)
        XCTAssertTrue(renderers.contains { $0.strokeColor == TrafficSeverity.moderate.overlayColor })
        XCTAssertTrue(renderers.contains { $0.strokeColor == TrafficSeverity.severe.overlayColor })
        XCTAssertEqual(renderers.filter { $0.lineWidth == RouteStyleSpec.drivingBandWidth }.count, 3)

        let identities = map.overlays.map { ObjectIdentifier($0 as AnyObject) }
        manager.update(on: map, content: content, mapStyle: .standard, provider: .apple,
                       trafficState: .segmentedActive, trafficSource: .structuredFeed)
        XCTAssertEqual(map.overlays.map { ObjectIdentifier($0 as AnyObject) }, identities)
    }

    func testTraveledPrefixReplacementDoesNotRecreateBandOverlays() {
        let manager = RouteOverlayManager()
        let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
        let delegate = V641BandDelegate(manager: manager)
        map.delegate = delegate

        let routeID = UUID()
        let leg = trafficLeg()
        let segments = [TrafficSegment(startOffsetMeters: 100, endOffsetMeters: 300, severity: .heavy,
                                       source: .structuredFeed, isMeasured: true)]

        func makeContent(traveled: Double) -> RouteMapContent {
            let paints = DrivingRoutePaint.make(legs: [leg], segments: segments, traveledMeters: traveled)
            var content = RouteMapContent()
            content.paths.append(.init(id: routeID, geometry: [leg], style: .driving))
            content.drivingPaint[routeID] = paints
            content.appendDrivingBands(routeID: routeID, paints: paints)
            return content
        }

        manager.update(on: map, content: makeContent(traveled: 20), mapStyle: .standard, provider: .apple)
        let before = map.overlays.map { ObjectIdentifier($0 as AnyObject) }

        manager.update(on: map, content: makeContent(traveled: 400), mapStyle: .standard, provider: .apple)
        let after = map.overlays.map { ObjectIdentifier($0 as AnyObject) }

        // Only the traveled overlay changes; the casing, fill and congestion band are preserved.
        XCTAssertEqual(map.overlays.count, before.count)
        XCTAssertEqual(before.filter { after.contains($0) }.count, before.count - 1)

        manager.update(on: map, content: makeContent(traveled: 5000), mapStyle: .standard, provider: .apple)
        XCTAssertEqual(map.overlays.count, 4, "casing, fill, one band and the fully traveled prefix remain")
    }
}

@MainActor
private enum GooglePlaceParserTestSupport {
    static func record(name: String, placeID: String?, featureID: String?, lat: Double) -> GooglePlaceRecord {
        GooglePlaceRecord(
            name: name,
            subtitle: "Ulice 1",
            latitude: lat,
            longitude: 17.25,
            featureID: featureID,
            placeID: placeID,
            category: "Obchod",
            rating: 4.0,
            reviewCount: 10,
            website: nil,
            phone: nil,
            openStatus: nil
        )
    }
}

@MainActor
private final class V641BandDelegate: NSObject, MKMapViewDelegate {
    let manager: RouteOverlayManager
    init(manager: RouteOverlayManager) { self.manager = manager }

    func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
        manager.renderer(for: overlay) ?? MKOverlayRenderer(overlay: overlay)
    }
}
