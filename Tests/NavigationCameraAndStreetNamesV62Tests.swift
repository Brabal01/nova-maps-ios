import Foundation
import XCTest
@testable import NovaMaps

@MainActor
final class NavigationCameraAndStreetNamesV62Tests: XCTestCase {
    // MARK: - Navigation Camera 2.0 (Milestone 6)

    func testCameraLookAheadPlacesArrowInLowerBandWithGenerousForwardRoom() {
        let distance = 600.0
        let ahead3D = NavigationCameraMath.forwardLookAheadMeters(
            distance: distance,
            pitchDegrees: 52,
            viewportHeight: 844,
            topInset: 130,
            bottomInset: 110
        )
        let ahead2D = NavigationCameraMath.forwardLookAheadMeters(
            distance: distance,
            pitchDegrees: 0,
            viewportHeight: 844,
            topInset: 130,
            bottomInset: 110
        )
        // Substantial forward look-ahead (much greater than legacy 0.11 * distance = 66m!)
        XCTAssertGreaterThan(ahead3D, 130)
        XCTAssertGreaterThan(ahead2D, 95)
        XCTAssertLessThan(ahead3D, distance * 0.45)
    }

    func testCameraAdaptiveDistanceScalesForCityHighwayAndRoundaboutApproach() {
        let cityDist = NavigationCameraMath.adaptiveDistance(
            mode: .driving, speed: 11.0, maneuverDistance: 800, maneuverKind: .straight, autoZoom: true
        )
        let highwayDist = NavigationCameraMath.adaptiveDistance(
            mode: .driving, speed: 34.0, maneuverDistance: 2_000, maneuverKind: .straight, autoZoom: true
        )
        let roundaboutClose = NavigationCameraMath.adaptiveDistance(
            mode: .driving, speed: 11.0, maneuverDistance: 90, maneuverKind: .roundabout, autoZoom: true
        )
        XCTAssertGreaterThan(highwayDist, cityDist * 1.8)
        XCTAssertLessThan(roundaboutClose, cityDist)
    }

    func testStationaryAndGPSLossFreezeVisualPointLead() {
        let origin = GeoPoint(latitude: 49.5938, longitude: 17.2509)!
        let stationaryFrame = NavigationCameraFrame(
            point: origin, heading: 90, speed: 0.2, maneuverDistance: 120,
            walking: false, follows: true, pitch: true, autoZoom: true,
            fresh: true, renderMotion: true, isStationary: true, gpsSignalLost: false
        )
        let lostGPSFrame = NavigationCameraFrame(
            point: origin, heading: 90, speed: 15.0, maneuverDistance: 120,
            walking: false, follows: true, pitch: true, autoZoom: true,
            fresh: false, renderMotion: true, isStationary: false, gpsSignalLost: true
        )
        XCTAssertEqual(stationaryFrame.visualPoint, origin)
        XCTAssertEqual(lostGPSFrame.visualPoint, origin)
    }

    // MARK: - Street Name Extraction & Global Scripts (Milestone 7)

    func testCzechRoundaboutInstructionExtractsPureStreetNameOnly() {
        let extracted = ManeuverResolver.extractRoadName(from: "Na kruhovém objezdu pokračujte na Vejdovského")
        XCTAssertEqual(extracted, "Vejdovského")

        let extracted2 = ManeuverResolver.extractRoadName(from: "Na kruhovém objezdu použijte 1. výjezd na ulici Vejdovského.")
        XCTAssertEqual(extracted2, "Vejdovského")
    }

    func testGlobalStreetNameExtractionSupportsInternationalScriptsAndRoadRefs() {
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Turn right onto Oxford Street"), "Oxford Street")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Tournez à gauche sur Champs-Élysées"), "Champs-Élysées")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Links abbiegen auf Berliner Straße"), "Berliner Straße")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Continue onto Avenida Paulista"), "Avenida Paulista")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Continue — 国道1号"), "国道1号")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Merge onto Interstate 95"), "Interstate 95")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Take exit onto M25"), "M25")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Najeďte na D1"), "D1")
        XCTAssertEqual(ManeuverResolver.extractRoadName(from: "Weiter auf A4"), "A4")
    }

    func testManeuverPhrasesAreNeverReturnedAsStreetNames() {
        XCTAssertNil(ManeuverResolver.extractRoadName(from: "At the roundabout, take the 1st exit"))
        XCTAssertNil(ManeuverResolver.extractRoadName(from: "Na kruhovém objezdu použijte 2. výjezd"))
    }

    // MARK: - Formatting, Fallback Preference Warning (F-008) & Voice Priority (F-013)

    func testDurationFormattingUsesUnambiguousMinNotSingleLetterM() {
        let en = NavigationValueFormatter.duration(120, locale: Locale(identifier: "en_US"))
        XCTAssertTrue(en.contains("min"), "Expected '2 min' instead of ambiguous '2m', got '\(en)'")
        let cs = NavigationValueFormatter.duration(120, locale: Locale(identifier: "cs_CZ"))
        XCTAssertTrue(cs.contains("min"), "Expected Czech '2 min', got '\(cs)'")
    }

    func testFallbackOSRMReportsUnhonoredAvoidancePreferences() {
        let prefs = RoutePreferences(avoidHighways: true, avoidTolls: true, avoidFerries: false)
        let lostOSRM = CompositeRoutingProvider.unhonoredPreferences(for: .osrm, mode: .driving, preferences: prefs)
        XCTAssertEqual(Set(lostOSRM), Set(["highways", "tolls"]))

        let lostValhalla = CompositeRoutingProvider.unhonoredPreferences(for: .valhalla, mode: .driving, preferences: prefs)
        XCTAssertTrue(lostValhalla.isEmpty)
    }

    func testVoicePriorityQueueDoesNotInterruptEqualOrLowerPrioritySpeech() {
        XCTAssertFalse(NavigationVoice.shouldInterrupt(current: .normal, incoming: .normal))
        XCTAssertFalse(NavigationVoice.shouldInterrupt(current: .immediate, incoming: .normal))
        XCTAssertTrue(NavigationVoice.shouldInterrupt(current: .normal, incoming: .immediate))
        XCTAssertTrue(NavigationVoice.shouldInterrupt(current: .immediate, incoming: .critical))
    }
}
