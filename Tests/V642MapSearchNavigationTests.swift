import MapKit
import UIKit
import XCTest
@testable import NovaMaps

final class V642MapSearchNavigationTests: XCTestCase {
    // MARK: - Map-first search geometry

    func testUsableMapRectSubtractsTheSettledPanelAndTopChrome() {
        let rect = SearchMapMarkerLayout.usableMapRect(
            viewportSize: CGSize(width: 390, height: 844),
            topInset: 64,
            bottomInset: 360
        )
        XCTAssertEqual(rect.minY, 64, accuracy: 0.5)
        XCTAssertEqual(rect.maxY, 484, accuracy: 0.5)
        XCTAssertGreaterThan(rect.height, 300)
    }

    func testViewportSelectionRejectsMarkersBehindTheResultsPanel() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        let hidden = place("Hidden behind sheet", at: point)
        let visible = place("Visible above sheet", at: point)
        let usable = SearchMapMarkerLayout.usableMapRect(
            viewportSize: CGSize(width: 390, height: 844),
            topInset: 64,
            bottomInset: 360
        )
        let region = MKCoordinateRegion(center: point.coordinate,
                                        latitudinalMeters: 2_000, longitudinalMeters: 2_000)
        let selected = SearchMapMarkerLayout.selectVisible(
            results: [hidden, visible],
            selectedID: nil,
            region: region,
            viewportSize: CGSize(width: 390, height: 844),
            screenPoints: [
                hidden.id: CGPoint(x: 195, y: 720),
                visible.id: CGPoint(x: 195, y: 220)
            ],
            usableRect: usable
        )
        XCTAssertEqual(selected.map(\.id), [visible.id])

        let withSelection = SearchMapMarkerLayout.selectVisible(
            results: [hidden, visible],
            selectedID: hidden.id,
            region: region,
            viewportSize: CGSize(width: 390, height: 844),
            screenPoints: [
                hidden.id: CGPoint(x: 195, y: 720),
                visible.id: CGPoint(x: 195, y: 220)
            ],
            usableRect: usable
        )
        XCTAssertTrue(withSelection.contains { $0.id == hidden.id },
                      "A selected result must never be dropped from the rendered layer")
    }

    func testLabelsDoNotCompeteWithTheBottomPanel() {
        let hidden = SearchMapMarkerLayout.LabelCandidate(
            id: UUID(), screenPoint: CGPoint(x: 195, y: 720), priority: 0, isSelected: false
        )
        let visible = SearchMapMarkerLayout.LabelCandidate(
            id: UUID(), screenPoint: CGPoint(x: 195, y: 220), priority: 1, isSelected: false
        )
        let usable = SearchMapMarkerLayout.usableMapRect(
            viewportSize: CGSize(width: 390, height: 844),
            topInset: 64,
            bottomInset: 360
        )
        let labels = SearchMapMarkerLayout.assignVisibleLabels(
            candidates: [hidden, visible],
            viewportSize: CGSize(width: 390, height: 844),
            usableRect: usable
        )
        XCTAssertFalse(labels.contains(hidden.id))
        XCTAssertTrue(labels.contains(visible.id))
    }

    // MARK: - Roundabout text parsing

    func testStreetNamedAfterARoundaboutIsNotARoundaboutManeuver() {
        XCTAssertFalse(ManeuverResolver.isRoundaboutInstruction(
            "Odbocte doprava na ulici U Kruhoveho objezdu"
        ))
        XCTAssertFalse(ManeuverResolver.isRoundaboutInstruction(
            "Turn right onto U Kruhoveho objezdu"
        ))
    }

    func testAlternativeCzechRoundaboutSentenceIsDetected() {
        XCTAssertTrue(ManeuverResolver.isRoundaboutInstruction(
            "Pouzijte druhy vyjezd na kruhovem objezdu"
        ))
        XCTAssertTrue(ManeuverResolver.isRoundaboutInstruction(
            "Z kruhoveho objezdu vyjedte tretim vyjezdem"
        ))
    }

    func testExitOrdinalsAcrossSupportedForms() {
        XCTAssertEqual(ManeuverResolver.exitNumber("At the roundabout, take the second exit"), 2)
        XCTAssertEqual(ManeuverResolver.exitNumber("Na kruhovem objezdu pouzijte 2. vyjezd"), 2)
        XCTAssertEqual(ManeuverResolver.exitNumber("Take the 12th exit at the roundabout"), 12)
        XCTAssertEqual(ManeuverResolver.exitNumber("Route 55, take exit 3 at the roundabout"), 3)
        XCTAssertNil(ManeuverResolver.exitNumber("Take the 13th exit at the roundabout"))
        XCTAssertNil(ManeuverResolver.exitNumber("Silnice 55 exit"))
        XCTAssertNil(ManeuverResolver.exitNumber("Na kruhovem objezdu odbocte na silnici 55"))
        XCTAssertNil(ManeuverResolver.exitNumber("At the roundabout, take the 2.5 exit"))
    }

    func testRoundaboutWithoutOrdinalKeepsUnknownState() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.5919, longitude: 17.2721))
        let step = RouteManeuver(
            instruction: "Na kruhovem objezdu pokracujte na Vejdovskeho",
            notice: nil, distance: 120, geometry: [point], source: .appleDirections
        )
        let maneuver = ManeuverResolver.resolve(
            step, routeID: UUID(), legIndex: 0, stepIndex: 0,
            location: point, offset: 0,
            shape: .init(angle: 18, circle: false), endsLeg: false, finalLeg: false
        )
        XCTAssertEqual(maneuver.kind, .roundabout)
        XCTAssertNil(maneuver.exitNumber)
        XCTAssertEqual(maneuver.roundabout?.unresolvedReason, "textInstructionWithoutOrdinal")
    }

    // MARK: - Opening hours honesty

    func testHolidayRulesDoNotAssertAFalseOpenState() throws {
        let parsed = try XCTUnwrap(OpeningHoursParser.parse("Mo-Fr 09:00-17:00; PH off"))
        XCTAssertTrue(parsed.hasSpecialRules)
        XCTAssertEqual(parsed.state, .unknown)
        XCTAssertEqual(parsed.schedule.count, 7)
    }

    // MARK: - Exact place enrichment identity

    func testOnlyVerifiedPhotonIdentityIsEligibleForEnrichment() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        let photon = MapSelection(
            point: point, name: "Photon place", provider: .photonOSM,
            externalID: PlaceIdentifier(provider: .photonOSM, rawValue: "N123456")
        )
        XCTAssertTrue(PlaceEnrichmentPolicy.isEligible(photon))
        XCTAssertEqual(PlaceEnrichmentPolicy.exactOSMIdentity(photon)?.kind, "node")
        XCTAssertEqual(PlaceEnrichmentPolicy.exactOSMIdentity(photon)?.id, Int64(123456))

        let apple = MapSelection(point: point, item: MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate)))
        XCTAssertFalse(PlaceEnrichmentPolicy.isEligible(apple))

        let malformed = MapSelection(
            point: point, name: "Malformed", provider: .photonOSM,
            externalID: PlaceIdentifier(provider: .photonOSM, rawValue: "N0")
        )
        XCTAssertFalse(PlaceEnrichmentPolicy.isEligible(malformed))
    }

    // MARK: - Native traffic bands

    func testNativeTrafficBandsKeepStableIdentityAndFullWidthStyle() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        let end = NavigationMath.offset(point, bearingDegrees: 90, meters: 400)
        let slice = TrafficRouteSlicer.SlicedSegment(
            id: UUID(uuidString: "00000000-0000-4000-8000-000000000001")!,
            severity: .heavy,
            points: [point, end]
        )
        let routeID = UUID(uuidString: "00000000-0000-4000-8000-000000000002")!
        let paint = DrivingRoutePaint(congestion: [slice], traveled: [point, end])
        var first = RouteMapContent()
        first.appendDrivingBands(routeID: routeID, paints: [paint])
        var second = RouteMapContent()
        second.appendDrivingBands(routeID: routeID, paints: [paint])

        XCTAssertEqual(first.paths.map(\.id), second.paths.map(\.id))
        XCTAssertEqual(first.paths.count, 2)
        XCTAssertEqual(first.paths.first?.style,
                       RouteMapContent.Path.Style.trafficBand(severity: .heavy))
        XCTAssertEqual(first.paths.last?.style, RouteMapContent.Path.Style.traveled)
        XCTAssertEqual(RouteStyleSpec.drivingBandWidth, 9.5, accuracy: 0.01)
        XCTAssertGreaterThan(RouteStyleSpec.drivingBandWidth, RouteStyleSpec.drivingFillWidth)
        XCTAssertGreaterThan(RouteStyleSpec.drivingCasingWidth, RouteStyleSpec.drivingBandWidth)
    }

    func testCameraCorrectionPreservesTheZoomSpan() {
        let inflation = SearchCameraController.edgePaddingInflation(
            bounds: CGSize(width: 390, height: 844),
            padding: UIEdgeInsets(top: 64, left: 24, bottom: 300, right: 60)
        )
        XCTAssertGreaterThan(inflation, 1.0)
        XCTAssertLessThan(inflation, 4.0)
    }

    private func place(_ name: String, at point: GeoPoint) -> PlaceResult {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate))
        item.name = name
        return PlaceResult(item: item, point: point)
    }
}
