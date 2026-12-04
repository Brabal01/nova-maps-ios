import XCTest
import CoreLocation
@testable import NovaMaps

final class V69ResourcePolicyTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1_800_000_000)

    func testLowPowerAppliesBatterySaverImmediately() {
        var policy = NavigationResourcePolicy()
        let decision = policy.update(input(lowPower: true), now: start)
        XCTAssertEqual(decision.profile, .batterySaver)
        XCTAssertFalse(decision.allowsTrafficRefresh)
        XCTAssertFalse(decision.allowsAlternativeChecks)
    }

    func testSeriousThermalPressureAppliesBatterySaverImmediately() {
        var policy = NavigationResourcePolicy()
        let decision = policy.update(input(thermal: 2), now: start)
        XCTAssertEqual(decision.profile, .batterySaver)
    }

    func testNearManeuverRaisesMaximumAccuracyAfterHysteresis() {
        var policy = NavigationResourcePolicy()
        let near = input(maneuverDistance: 220)
        XCTAssertEqual(policy.update(near, now: start).profile, .balanced)
        XCTAssertEqual(policy.update(near, now: start.addingTimeInterval(3)).profile, .balanced)
        let raised = policy.update(near, now: start.addingTimeInterval(6))
        XCTAssertEqual(raised.profile, .maximumAccuracy)
        XCTAssertEqual(raised.desiredAccuracy, kCLLocationAccuracyBestForNavigation)
    }

    func testRecoveryFromMaximumAccuracyUsesHysteresis() {
        var policy = NavigationResourcePolicy()
        let near = input(maneuverDistance: 220)
        _ = policy.update(near, now: start)
        XCTAssertEqual(policy.update(near, now: start.addingTimeInterval(6)).profile, .maximumAccuracy)
        let far = input(maneuverDistance: 5_000)
        XCTAssertEqual(policy.update(far, now: start.addingTimeInterval(7)).profile, .maximumAccuracy)
        XCTAssertEqual(policy.update(far, now: start.addingTimeInterval(26)).profile, .maximumAccuracy)
        XCTAssertEqual(policy.update(far, now: start.addingTimeInterval(28)).profile, .balanced)
    }

    func testWalkingKeepsNavigationAccuracyAndOnlyUsesHeadingInForeground() {
        var policy = NavigationResourcePolicy()
        let foreground = policy.update(input(mode: .walking), now: start)
        XCTAssertEqual(foreground.desiredAccuracy, kCLLocationAccuracyBestForNavigation)
        XCTAssertTrue(foreground.headingActive)

        var backgroundPolicy = NavigationResourcePolicy()
        let background = backgroundPolicy.update(input(mode: .walking, foreground: false), now: start)
        XCTAssertEqual(background.desiredAccuracy, kCLLocationAccuracyBest)
        XCTAssertFalse(background.headingActive)
    }

    func testBatterySaverNeverReducesAccuracyNearAManeuver() {
        var policy = NavigationResourcePolicy()
        let decision = policy.update(input(lowPower: true, maneuverDistance: 120), now: start)
        XCTAssertEqual(decision.profile, .batterySaver)
        XCTAssertEqual(decision.desiredAccuracy, kCLLocationAccuracyBestForNavigation)
        XCTAssertTrue(decision.allowsPreviewCapture)
        XCTAssertFalse(decision.headingActive)
    }

    func testBackgroundBatterySaverKeepsUnfilteredUpdatesForArrivalEvidence() {
        var policy = NavigationResourcePolicy()
        let decision = policy.update(input(lowPower: true, foreground: false), now: start)
        XCTAssertEqual(decision.profile, .batterySaver)
        XCTAssertEqual(decision.distanceFilter, kCLDistanceFilterNone)
    }

    func testMemoryPressureSelectsBatterySaver() {
        var policy = NavigationResourcePolicy()
        let decision = policy.update(input(memoryPressure: true), now: start)
        XCTAssertEqual(decision.profile, .batterySaver)
    }

    private func input(mode: RouteMode = .driving, guided: Bool = true, foreground: Bool = true,
                       backgroundPreference: Bool = true, lowPower: Bool = false,
                       thermal: Int = 0, memoryPressure: Bool = false,
                       gpsQuality: NavigationGPSQuality = .reliable,
                       speed: Double = 12, maneuverDistance: Double? = 2_000) -> NavigationResourceInput {
        NavigationResourceInput(mode: mode, guided: guided, foreground: foreground,
                                backgroundPreference: backgroundPreference, lowPower: lowPower,
                                thermalRawValue: thermal, memoryPressure: memoryPressure,
                                gpsQuality: gpsQuality, speed: speed,
                                maneuverDistance: maneuverDistance)
    }
}
