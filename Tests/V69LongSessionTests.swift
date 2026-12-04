import XCTest
@testable import NovaMaps

@MainActor
final class V69LongSessionTests: XCTestCase {
    func testEventLogStaysBoundedAcrossALongSession() {
        let log = NavigationEventLog()
        log.enabled = true
        for index in 0..<1_200 {
            log.note(state: .navigating, progress: nil, event: "event-\(index)")
        }
        XCTAssertEqual(log.entries.count, 300)
        XCTAssertEqual(log.entries.last?.event, "event-1199")
    }

    func testRuntimeHealthIsPrivacySafeAndCountsTransitions() {
        let log = NavigationEventLog()
        log.recordForegroundTransition(true)
        log.recordForegroundTransition(false)
        log.recordMemoryPressure()
        log.recordRecoveryWrite(.preservedPrevious(missingTitles: ["Private stop"]))
        log.recordAudioInterruption()
        log.recordAudioRouteChange()
        log.recordLocationFix(accepted: true)
        log.recordLocationFix(accepted: false)

        XCTAssertEqual(log.runtimeHealth.foregroundTransitions, 1)
        XCTAssertEqual(log.runtimeHealth.backgroundTransitions, 1)
        XCTAssertEqual(log.runtimeHealth.memoryPressureEvents, 1)
        XCTAssertEqual(log.runtimeHealth.recoveryWriteFailures, 1)
        XCTAssertEqual(log.runtimeHealth.audioInterruptions, 1)
        XCTAssertEqual(log.runtimeHealth.audioRouteChanges, 1)
        XCTAssertEqual(log.runtimeHealth.locationFixesAccepted, 1)
        XCTAssertEqual(log.runtimeHealth.locationFixesRejected, 1)

        let data = try? log.export()
        XCTAssertNotNil(data)
        let text = String(data: data ?? Data(), encoding: .utf8) ?? ""
        XCTAssertFalse(text.contains("Private stop"))
    }

    func testTrafficCacheAndPreviewTargetsAreBoundedConstants() {
        // These values are part of the documented long-session budget; the tests fail if a future
        // change silently raises them without a review.
        XCTAssertEqual(ManeuverPreviewIndex.maximumCachedTargetsForTesting, 12)
        XCTAssertEqual(NavigationEventLog.maximumEntriesForTesting, 300)
    }
}
