import CoreLocation
import MapKit
import SwiftUI
import UIKit
import XCTest
@testable import NovaMaps

@MainActor
final class AuroraPanelAndWazeTests: XCTestCase {
    // MARK: - P0 Priority 1: Continuous Panel State Machine & Arithmetic

    func testPanelReleaseHoldsArbitraryHeightsWithinTwoPoints() {
        let heights: [CGFloat] = [220, 340, 560]
        let lower: CGFloat = 220
        let upper: CGFloat = 560
        let span = upper - lower

        for fraction in [0.17, 0.43, 0.71] as [CGFloat] {
            let targetHeight = lower + span * fraction
            let dragDelta = -(targetHeight - lower) // bottom-anchored: upward drag is negative Y
            var session = PanelDragSession()
            let context = AnyHashable("home")

            let live = session.update(
                locationY: 500 + dragDelta,
                startLocationY: 500,
                translation: CGSize(width: 2, height: dragDelta),
                currentSettledHeight: lower,
                bounds: lower...upper,
                fromScroll: false,
                scrollOffsetY: 0,
                inverted: false,
                contextID: context
            )
            XCTAssertNotNil(live)
            XCTAssertEqual(live ?? -1, targetHeight, accuracy: 0.01)

            let commit = session.end(heights: heights, inverted: false, contextID: context)
            XCTAssertNotNil(commit)
            let settled = PanelDrag.settledHeight(
                heights: heights,
                selection: commit?.preset ?? 0,
                position: commit?.position
            )
            XCTAssertLessThanOrEqual(abs(settled - targetHeight), 2.0,
                                     "Release at \(Int(fraction * 100))% must settle within 2 pt")
            XCTAssertEqual(settled, targetHeight, accuracy: 0.01)
            XCTAssertEqual(session.phase, .idle)
        }
    }

    func testTwentyConsecutivePanelCyclesHaveZeroCumulativeDrift() {
        let heights: [CGFloat] = [58, 280, 540]
        let bounds = PanelDrag.bounds(for: heights)
        let context = AnyHashable("results")

        var selection = 0
        var freePosition: CGFloat? = nil
        var expectedHeight: CGFloat = 58
        let deltas: [CGFloat] = [-115, -83, 42, -91, 130, -64, 51, -110, 77, -38,
                                 -55, 89, -46, -72, 104, -33, 61, -88, 25, -49]

        for delta in deltas {
            let start = PanelDrag.settledHeight(heights: heights, selection: selection, position: freePosition)
            XCTAssertEqual(start, expectedHeight, accuracy: 0.01)

            var session = PanelDragSession()
            let live = session.update(
                locationY: 600 + delta,
                startLocationY: 600,
                translation: CGSize(width: 0, height: delta),
                currentSettledHeight: start,
                bounds: bounds,
                fromScroll: false,
                scrollOffsetY: 0,
                inverted: false,
                contextID: context
            )
            expectedHeight = min(bounds.upperBound, max(bounds.lowerBound, start - delta))
            XCTAssertEqual(live ?? -1, expectedHeight, accuracy: 0.01)

            let commit = session.end(heights: heights, inverted: false, contextID: context)
            XCTAssertNotNil(commit)
            selection = commit?.preset ?? selection
            freePosition = commit?.position

            let settled = PanelDrag.settledHeight(heights: heights, selection: selection, position: freePosition)
            XCTAssertEqual(settled, expectedHeight, accuracy: 0.5)
        }
    }

    func testTopAnchoredPanelInvertsDragDirectionCleanly() {
        let heights: [CGFloat] = [120, 280, 480]
        let bounds = PanelDrag.bounds(for: heights)
        let context = AnyHashable("light-search-results")

        var session = PanelDragSession()
        // Top-anchored (Light Search R10): dragging DOWN (+90pt) expands height from 120 -> 210
        let live = session.update(
            locationY: 390,
            startLocationY: 300,
            translation: CGSize(width: 0, height: 90),
            currentSettledHeight: 120,
            bounds: bounds,
            fromScroll: false,
            scrollOffsetY: 0,
            inverted: true,
            contextID: context
        )
        XCTAssertEqual(live ?? -1, 210, accuracy: 0.01)

        let commit = session.end(heights: heights, inverted: true, contextID: context)
        XCTAssertNotNil(commit)
        let settled = PanelDrag.settledHeight(heights: heights, selection: commit?.preset ?? 0, position: commit?.position)
        XCTAssertEqual(settled, 210, accuracy: 0.01)
    }

    func testScrollHandoffRebasesOriginWithoutJumpAndRespectsScrolledList() {
        let heights: [CGFloat] = [58, 280, 520]
        let bounds = PanelDrag.bounds(for: heights)
        let context = AnyHashable("search")

        var session = PanelDragSession()
        // While scrolled down (offset 80), downward drag belongs exclusively to scroll view
        let duringScroll = session.update(
            locationY: 420,
            startLocationY: 380,
            translation: CGSize(width: 0, height: 40),
            currentSettledHeight: 400,
            bounds: bounds,
            fromScroll: true,
            scrollOffsetY: 80,
            inverted: false,
            contextID: context
        )
        XCTAssertNil(duringScroll)
        XCTAssertFalse(session.isDraggingPanel)

        // List reaches top (scrollOffsetY == 0) at locationY == 460 -> takeover rebases origin to 460 (zero jump!)
        let handoff = session.update(
            locationY: 460,
            startLocationY: 380,
            translation: CGSize(width: 0, height: 80),
            currentSettledHeight: 400,
            bounds: bounds,
            fromScroll: true,
            scrollOffsetY: 0,
            inverted: false,
            contextID: context
        )
        XCTAssertEqual(handoff ?? -1, 400, accuracy: 0.01, "Scroll handoff must rebase origin without jumping")
        XCTAssertTrue(session.isDraggingPanel)

        // Continuing down 50pt after handoff shrinks panel by exactly 50pt (400 -> 350)
        let afterHandoff = session.update(
            locationY: 510,
            startLocationY: 380,
            translation: CGSize(width: 0, height: 130),
            currentSettledHeight: 400,
            bounds: bounds,
            fromScroll: true,
            scrollOffsetY: 0,
            inverted: false,
            contextID: context
        )
        XCTAssertEqual(afterHandoff ?? -1, 350, accuracy: 0.01)

        // Mid-drag context change cancels cleanly without committing to the new context
        let cancelled = session.end(heights: heights, inverted: false, contextID: AnyHashable("place"))
        XCTAssertNil(cancelled)
        XCTAssertEqual(session.phase, .idle)
    }

    func testDegenerateAndNonFinitePanelBoundsRemainSafe() {
        XCTAssertEqual(PanelDrag.bounds(for: []), 0...0)
        XCTAssertEqual(PanelDrag.bounds(for: [200, 200]), 200...200)
        XCTAssertEqual(PanelDrag.bounds(for: [.nan, -10, 120]), 120...120)
        let commit = PanelDrag.commit(targetHeight: .nan, heights: [200, 200])
        XCTAssertEqual(commit.height, 200)
        XCTAssertEqual(commit.preset, 0)
        XCTAssertNil(commit.position)
    }

    // MARK: - P0 Priority 2: Solid Blue Walking Line & Directional Navigation Arrow

    func testWalkingRouteIsSolidContinuousAcrossStandardAndHybridStyles() {
        let coords = [
            GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            GeoPoint(latitude: 49.5968, longitude: 17.2549)!
        ]
        for mapStyle in [MapStyle.standard, MapStyle.hybrid] {
            let manager = RouteOverlayManager()
            let map = MKMapView(frame: CGRect(x: 0, y: 0, width: 390, height: 844))
            let content = RouteMapContent(paths: [
                .init(id: UUID(), geometry: [coords], style: .walking)
            ])
            manager.update(on: map, content: content, mapStyle: mapStyle, provider: .apple,
                           trafficState: .disabled, trafficSource: .none)

            XCTAssertGreaterThanOrEqual(map.overlays.count, 2)
            for overlay in map.overlays {
                guard let renderer = manager.renderer(for: overlay) as? MKPolylineRenderer else {
                    XCTFail("Expected MKPolylineRenderer for walking overlay")
                    continue
                }
                XCTAssertTrue(renderer.lineDashPattern == nil || renderer.lineDashPattern?.isEmpty == true,
                              "Walking route must be continuous solid line on \(mapStyle)")
                XCTAssertEqual(renderer.lineCap, .round)
                XCTAssertEqual(renderer.lineJoin, .round)
            }
        }
    }

    func testWalkingNavigationPinUsesDirectionalArrowAndRotatesWithHeading() {
        let frame = NavigationCameraFrame(
            point: GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            heading: 90,
            speed: 1.3,
            maneuverDistance: 120,
            walking: true,
            follows: true,
            pitch: false,
            autoZoom: true,
            fresh: true,
            renderMotion: true,
            mode: .walking
        )
        let pin = NavigationMapPin(frame)
        let pinView = NavigationMapPinView(annotation: pin, reuseIdentifier: "navPin")

        XCTAssertEqual(pinView.appliedSymbolName, NavigationMapPinView.directionalSymbolName)
        pinView.rotate(relativeHeading: 90)
        XCTAssertEqual(pinView.appliedRelativeHeading, 90, accuracy: 0.01)
        XCTAssertNotEqual(pinView.glyphTransform, .identity, "Walking directional arrow must rotate with heading")

        // Stationary walking arrow uses verified device compass without moving location
        XCTAssertEqual(
            NavigationCameraController.resolvedPinBearing(
                walking: true, isStationary: true, travelHeading: 10, deviceHeading: 215, lastReliableHeading: 10
            ),
            215,
            accuracy: 0.01
        )
        // Unreliable/missing compass falls back cleanly to last reliable heading
        XCTAssertEqual(
            NavigationCameraController.resolvedPinBearing(
                walking: true, isStationary: true, travelHeading: 10, deviceHeading: nil, lastReliableHeading: 42
            ),
            42,
            accuracy: 0.01
        )
        // Stationary driving holds last reliable heading (ignores phone compass rotation)
        XCTAssertEqual(
            NavigationCameraController.resolvedPinBearing(
                walking: false, isStationary: true, travelHeading: 10, deviceHeading: 215, lastReliableHeading: 42
            ),
            42,
            accuracy: 0.01
        )
    }

    // MARK: - P0 Priority 3: Validated Waze Destination Handoff

    func testWazeHandoffURLValidationPosixFormattingAndMultiStopNotice() throws {
        let point = try XCTUnwrap(GeoPoint(latitude: 49.593812, longitude: 17.250934))
        let url = try XCTUnwrap(WazeHandoff.navigationURL(for: point))
        XCTAssertEqual(url.scheme, "https")
        XCTAssertEqual(url.host, "waze.com")
        XCTAssertEqual(url.path, "/ul")

        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["ll"], "49.593812,17.250934")
        XCTAssertEqual(items["navigate"], "yes")
        XCTAssertEqual(items["utm_source"], WazeHandoff.utmSource)
        XCTAssertNil(items["from"], "Waze handoff must never transmit user current location")

        // Southern / Western hemisphere coordinates retain POSIX decimal dots and minus signs
        let sydney = try XCTUnwrap(GeoPoint(latitude: -33.868820, longitude: -151.209290))
        let sydneyURL = try XCTUnwrap(WazeHandoff.navigationURL(for: sydney))
        XCTAssertTrue((sydneyURL.query ?? "").contains("ll=-33.868820,-151.209290"))

        // Multi-stop itinerary reports intermediate stops and selects final destination
        let start = RouteWaypoint.coordinate(GeoPoint(latitude: 49.59, longitude: 17.24)!, title: "Start")
        let stop = RouteWaypoint.coordinate(GeoPoint(latitude: 49.60, longitude: 17.25)!, title: "Stop")
        let finish = RouteWaypoint.coordinate(point, title: "Finish")
        let multi = try XCTUnwrap(WazeHandoff.destination(for: [start, stop, finish]))
        XCTAssertEqual(multi.point, point)
        XCTAssertTrue(multi.hasIntermediateStops)

        let direct = try XCTUnwrap(WazeHandoff.destination(for: [start, finish]))
        XCTAssertFalse(direct.hasIntermediateStops)
    }

    // MARK: - M1: Aurora Design System WCAG Contrast

    func testAuroraPaletteMeetsWCAGContrastInLightAndDarkModes() {
        let textPrimary = UIColor(NovaPalette.textPrimary)
        let textSecondary = UIColor(NovaPalette.textSecondary)
        let panel = UIColor(NovaPalette.panel)
        let card = UIColor(NovaPalette.card)
        let actionFill = UIColor(NovaPalette.actionFill)

        for style in [UIUserInterfaceStyle.light, UIUserInterfaceStyle.dark] {
            XCTAssertGreaterThanOrEqual(
                AuroraContrast.ratio(foreground: textPrimary, background: panel, style: style),
                7.0,
                "Primary text on panel must have high contrast in \(style == .dark ? "dark" : "light") mode"
            )
            XCTAssertGreaterThanOrEqual(
                AuroraContrast.ratio(foreground: textSecondary, background: panel, style: style),
                4.5,
                "Secondary text on panel must satisfy WCAG AA 4.5:1 in \(style == .dark ? "dark" : "light") mode"
            )
            XCTAssertGreaterThanOrEqual(
                AuroraContrast.ratio(foreground: textPrimary, background: card, style: style),
                7.0,
                "Primary text on card must have high contrast in \(style == .dark ? "dark" : "light") mode"
            )
            XCTAssertGreaterThanOrEqual(
                AuroraContrast.ratio(foreground: .white, background: actionFill, style: style),
                4.5,
                "White foreground on primary action fill must satisfy WCAG AA 4.5:1"
            )
        }

        // Dark-mode mint surface with dark ink (Ref 04 / 06)
        XCTAssertGreaterThanOrEqual(
            AuroraContrast.ratio(foreground: UIColor(NovaPalette.mintOnFill),
                                 background: UIColor(NovaPalette.mintBright),
                                 style: .dark),
            8.0
        )
    }
}
