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

    /// Regression: a short or landscape viewport produced the descending detent list
    /// `[220, 280, 192]`. `PanelDrag.bounds` read its range from the first and the last
    /// element, so the range collapsed to a single point and the panel could no longer be
    /// dragged to either end.
    func testDescendingDetentListStillYieldsAUsableDragRange() {
        let bounds = PanelDrag.bounds(for: [220, 280, 192])
        XCTAssertEqual(bounds.lowerBound, 192)
        XCTAssertEqual(bounds.upperBound, 280)
        XCTAssertGreaterThan(bounds.upperBound - bounds.lowerBound, 0,
                             "A descending detent list must not freeze the drag range")
    }

    /// Regression: every context must produce an ascending detent sequence, otherwise the
    /// panel freezes half collapsed in landscape or on a short device.
    func testPanelDetentsAreAscendingInEveryContextAndViewport() {
        let viewports: [CGFloat] = [320, 375, 430, 568, 667, 736, 844, 932, 1_200]
        let contexts: [(results: Bool, home: Bool, place: Bool, routePreview: Bool)] = [
            (false, true, false, false),
            (true, false, false, false),
            (false, false, true, false),
            (false, false, false, true),
            (false, false, false, false)
        ]

        for available in viewports {
            for editing in [false, true] {
                for context in contexts {
                    let detents = PanelHeight.detents(
                        in: available,
                        editing: editing,
                        results: context.results,
                        home: context.home,
                        place: context.place,
                        routePreview: context.routePreview
                    )
                    XCTAssertEqual(detents.count, 3)
                    XCTAssertLessThanOrEqual(detents[0], detents[1],
                        "compact must not exceed middle (available \(available))")
                    XCTAssertLessThanOrEqual(detents[1], detents[2],
                        "middle must not exceed expanded (available \(available))")
                    let bounds = PanelDrag.bounds(for: detents)
                    XCTAssertGreaterThanOrEqual(bounds.upperBound - bounds.lowerBound, 0)
                    XCTAssertLessThanOrEqual(detents[2], available + 1,
                        "expanded must fit the available height (available \(available))")
                }
            }
        }
    }

    /// Regression: the collapsed Home position must be a real compact position. It used to
    /// reserve 220-310 pt of content before the mandatory header was added, which left the
    /// map covered by an oversized sheet.
    func testCompactHomePositionIsLowAndKeepsASingleContextRow() {
        let detents = PanelHeight.detents(in: 844, editing: false, results: false, home: true)
        XCTAssertEqual(detents[0], PanelHeight.compactHomeContentHeight, accuracy: 0.01)

        // The mandatory drag handle is 28 pt tall, so the collapsed panel stays inside the
        // 56-84 pt target range without the bottom system safe area.
        let handleHeight: CGFloat = 28
        let total = detents[0] + handleHeight
        XCTAssertGreaterThanOrEqual(total, 56)
        XCTAssertLessThanOrEqual(total, 84)

        // The full Home look stays available in the middle position.
        XCTAssertGreaterThan(detents[1], detents[0] + 120,
                             "The fuller Home layout must remain reachable in the middle position")
    }

    /// Regression: one continuous drag from the maximum detent must reach the compact minimum
    /// and commit exactly once.
    func testContinuousDragFromMaximumReachesCompactMinimum() {
        let detents = PanelHeight.detents(in: 844, editing: false, results: false, home: true)
        let bounds = PanelDrag.bounds(for: detents)
        let context = AnyHashable("home")
        var session = PanelDragSession()

        // Start at the maximum and drag far past the compact minimum.
        let start = detents[2]
        var location: CGFloat = 300
        location += 5
        var live = session.update(
            locationY: location,
            startLocationY: 300,
            translation: CGSize(width: 0, height: 5),
            currentSettledHeight: start,
            bounds: bounds,
            fromScroll: false,
            scrollOffsetY: 0,
            inverted: false,
            contextID: context
        )
        XCTAssertEqual(live ?? -1, start - 5, accuracy: 0.01)

        for _ in 0..<20 {
            location += 40
            live = session.update(
                locationY: location,
                startLocationY: 300,
                translation: CGSize(width: 0, height: location - 300),
                currentSettledHeight: start,
                bounds: bounds,
                fromScroll: false,
                scrollOffsetY: 0,
                inverted: false,
                contextID: context
            )
        }
        XCTAssertEqual(live ?? -1, bounds.lowerBound, accuracy: 0.01)

        let commit = session.end(heights: detents, inverted: false, contextID: context)
        XCTAssertNotNil(commit)
        XCTAssertEqual(commit?.height ?? -1, bounds.lowerBound, accuracy: 0.01)
        XCTAssertEqual(commit?.preset, 0)
        XCTAssertNil(commit?.position)

        let settled = PanelDrag.settledHeight(
            heights: detents,
            selection: commit?.preset ?? 0,
            position: commit?.position
        )
        XCTAssertEqual(settled, bounds.lowerBound, accuracy: 0.01)
        XCTAssertEqual(session.phase, .idle)
    }

    /// Regression: the drag handle must reach the compact minimum in a short landscape
    /// viewport too. This is the case that used to freeze the panel.
    func testCompactMinimumIsReachableInLandscapeViewport() {
        let detents = PanelHeight.detents(in: 375, editing: false, results: false, home: true)
        let bounds = PanelDrag.bounds(for: detents)
        XCTAssertGreaterThan(bounds.upperBound - bounds.lowerBound, 100,
                             "Landscape viewport must keep a usable drag range")

        let context = AnyHashable("home")
        var session = PanelDragSession()
        var location: CGFloat = 200
        for _ in 0..<12 {
            location += 30
            _ = session.update(
                locationY: location,
                startLocationY: 200,
                translation: CGSize(width: 0, height: location - 200),
                currentSettledHeight: bounds.upperBound,
                bounds: bounds,
                fromScroll: false,
                scrollOffsetY: 0,
                inverted: false,
                contextID: context
            )
        }
        let commit = session.end(heights: detents, inverted: false, contextID: context)
        XCTAssertEqual(commit?.height ?? -1, bounds.lowerBound, accuracy: 0.01)
        XCTAssertEqual(commit?.preset, 0)
    }

    func testTopAnchoredLightSearchScrollAllowsDownwardScrollAndHandsOffOnlyAtBottom() {
        let heights: [CGFloat] = [120, 280, 480]
        let bounds = PanelDrag.bounds(for: heights)
        let context = AnyHashable("light-search-results")

        var session = PanelDragSession()
        // At top of a scrollable top-anchored list (distanceToBottom = 320), swiping UP scrolls the list
        // and MUST NOT collapse the Light Search panel.
        let scrollFromTop = session.update(
            locationY: 360,
            startLocationY: 400,
            translation: CGSize(width: 0, height: -40),
            currentSettledHeight: 360,
            bounds: bounds,
            fromScroll: true,
            scrollOffsetY: 0,
            scrollDistanceToBottom: 320,
            inverted: true,
            contextID: context
        )
        XCTAssertNil(scrollFromTop, "Swiping up at top of top-anchored Light Search list must scroll, not collapse")
        XCTAssertFalse(session.isDraggingPanel)

        // Once user reaches the bottom of the list (distanceToBottom == 0), continued upward pull
        // smoothly hands off to panel collapse with origin rebase (zero jump).
        let bottomHandoff = session.update(
            locationY: 300,
            startLocationY: 400,
            translation: CGSize(width: 0, height: -100),
            currentSettledHeight: 360,
            bounds: bounds,
            fromScroll: true,
            scrollOffsetY: 320,
            scrollDistanceToBottom: 0,
            inverted: true,
            contextID: context
        )
        XCTAssertEqual(bottomHandoff ?? -1, 360, accuracy: 0.01, "Bottom handoff must rebase without jumping")
        XCTAssertTrue(session.isDraggingPanel)

        // Pulling up another 60pt after bottom handoff collapses height by 60pt (360 -> 300).
        let collapsed = session.update(
            locationY: 240,
            startLocationY: 400,
            translation: CGSize(width: 0, height: -160),
            currentSettledHeight: 360,
            bounds: bounds,
            fromScroll: true,
            scrollOffsetY: 320,
            scrollDistanceToBottom: 0,
            inverted: true,
            contextID: context
        )
        XCTAssertEqual(collapsed ?? -1, 300, accuracy: 0.01)
    }

    func testPanelOvershootClampRebasesOriginForZeroDeadZoneOnReversal() {
        let bounds: ClosedRange<CGFloat> = 220...560
        let context = AnyHashable("home")
        var session = PanelDragSession()

        // Drag up 420pt from 220 (overshoots upperBound 560 by 80pt).
        let overshot = session.update(
            locationY: 280,
            startLocationY: 700,
            translation: CGSize(width: 0, height: -420),
            currentSettledHeight: 220,
            bounds: bounds,
            fromScroll: false,
            scrollOffsetY: 0,
            inverted: false,
            contextID: context
        )
        XCTAssertEqual(overshot ?? -1, 560, accuracy: 0.01)

        // Immediately reversing downward by 30pt must shrink panel 560 -> 530 with zero dead-zone.
        let reversed = session.update(
            locationY: 310,
            startLocationY: 700,
            translation: CGSize(width: 0, height: -390),
            currentSettledHeight: 220,
            bounds: bounds,
            fromScroll: false,
            scrollOffsetY: 0,
            inverted: false,
            contextID: context
        )
        XCTAssertEqual(reversed ?? -1, 530, accuracy: 0.01, "Reversing after overshoot must respond 1:1 without dead-zone")
    }

    func testFastShortDragTransitionsFromResolvingAndCommitsCleanly() {
        let heights: [CGFloat] = [220, 340, 560]
        let bounds = PanelDrag.bounds(for: heights)
        let context = AnyHashable("home")
        var session = PanelDragSession()

        // Tiny initial sample stays in .resolving
        let initial = session.update(
            locationY: 498,
            startLocationY: 500,
            translation: CGSize(width: 0, height: -2),
            currentSettledHeight: 220,
            bounds: bounds,
            fromScroll: false,
            scrollOffsetY: 0,
            inverted: false,
            contextID: context
        )
        XCTAssertNil(initial)
        XCTAssertFalse(session.isDraggingPanel)

        // Final gesture sample on release transitions to .draggingPanel and commits exact height
        let finalSample = session.update(
            locationY: 460,
            startLocationY: 500,
            translation: CGSize(width: 0, height: -40),
            currentSettledHeight: 220,
            bounds: bounds,
            fromScroll: false,
            scrollOffsetY: 0,
            inverted: false,
            contextID: context
        )
        XCTAssertEqual(finalSample ?? -1, 260, accuracy: 0.01)
        let commit = session.end(heights: heights, inverted: false, contextID: context)
        XCTAssertEqual(commit?.height ?? -1, 260, accuracy: 0.01)
    }

    // MARK: - P0 Priority 2: Solid Blue Walking Line & Directional Navigation Arrow

    func testWalkingRouteIsSolidContinuousAcrossStandardAndHybridStyles() {
        let coords = [
            GeoPoint(latitude: 49.5938, longitude: 17.2509)!,
            GeoPoint(latitude: 49.5968, longitude: 17.2549)!
        ]
        for mapStyle in [NovaMaps.MapStyle.standard, NovaMaps.MapStyle.hybrid] {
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
        // Exact 360.0° boundary compass heading normalizes cleanly to 0° instead of falling back
        XCTAssertEqual(
            NavigationCameraController.resolvedPinBearing(
                walking: true, isStationary: true, travelHeading: 10, deviceHeading: 360.0, lastReliableHeading: 42
            ),
            0,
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
