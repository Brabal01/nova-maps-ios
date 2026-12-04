# Nova Maps V6.5 - Navigation Engine 2.0

## 1. Baseline

- **Branch:** `feature/v6-5-navigation-radar-waze-intelligence`
- **Branched from:** `feature/v6-4-2-map-search-navigation-intelligence` at
  `0072e1be90f73f71e8eac3cbaf64e2c0c7f33645` (clean tree, matching `origin`).
- **Previous shipping IPA:** build 28, commit `e70cfd3`, Fast IPA
  [47228314697](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697),
  `1.6.2` build `28`, `NovaMaps-v1.6.2-SideStore.ipa`.
- **Target release:** `1.7.0`, builds `29`, `31`, `32`.
- **Verification state:** build 28 compiled and packaged only. Automated tests remain `NOT RUN`
  until the owner dispatches `Full Verification`. No physical-device claim is made here.
- **Out of scope:** Google Places, Overture, replacement basemap, public-transport redesign.

## 2. Approved Grill Me decisions (Round 1, closed)

| # | Decision |
| --- | --- |
| Q1 | **Waze is blocked.** No authorised keyless read source exists. Do not ship a fake provider, register accounts, spoof devices, use hidden WebViews or copy GPL code. Build a provider-independent `RoadAlertProvider` seam and keep Waze as a deferred roadmap item. |
| Q2 | **Enable GPS-derived current-road camera warnings during guided navigation** (Apple, OSRM, Valhalla) and Free Drive. Route-specific forward prediction stays limited to OSRM/Valhalla. Apple route geometry, step text and identifiers never enter OSM matching or external requests. |
| Q3 | **Implement multi-way average-speed sections** by stable enforcement relation identity, ordered directed membership, cumulative offsets, verified entry/exit. Reject incomplete or ambiguous sections. Label measurements as partial when entry was not observed. Never use predicted distance or instantaneous speed samples. |
| Q4 | **Add a canonical `mobileEnforcement` category** with no live provider in V6.5. No fake markers, no generic-police-to-camera conversion, no manual reporting. Report the provider gap honestly. |
| Q5 | **Adaptive camera warning distance:** `clamp(speed x 10 s, 150 m, 600 m) x preference`, Short `0.75`, Normal `1.0`, Long `1.3`; average-section entry gets `1.2x`; documented final cap. Preserve a manual fixed-distance mode and migrate existing `cameraDistance` without silently replacing deliberate settings. |
| Q6 | **Three Fast IPA checkpoints:** build 29 (navigation accuracy), build 31 (guidance + radar), build 32 (final V6.5). Checkpoint 2 may stay local. Do not cancel an in-flight Fast IPA; allow it to finish before pushing the next checkpoint. |
| Q7 | **Keep the conservative CZ/PL enforcement allowlist** as the initial policy. Improve country detection, unknown-jurisdiction handling, border behaviour, explanations and diagnostics. No new country without a documented legal review and no user override. |
| Q8 | **No unauthorised Czech live incident feed.** Keep existing authorised providers and implement a canonical alert model with reusable adapters. Czech live coverage remains a deferred provider workstream. |

## 3. Production pipeline audit

The production path is:

`Core Location -> NavigationLocationProvider -> NavigationSession.receive ->
NavigationLocationFilter/NavigationTracker -> RouteGeometryIndex.match ->
DeviationDetector -> NavigationSession.requestRoute -> provider ->
NavigationSession.install -> NavigationProgress -> NavigationScreen HUD/camera/voice ->
NavigationRoadIntelligence -> SpeedCameraProvider/AverageSpeedZoneTracker`

Ownership findings:

- `NavigationSession` is the main-actor lifecycle owner and the only route installer.
- `NavigationTracker` owns GPS filtering, route matching, progress, maneuver advancement and
  arrival. It has no UI or network dependency.
- `RouteGeometryIndex` owns route geometry, matching scores and maneuver anchoring.
- `NavigationVoice` owns audio playback and priority queueing; `NavigationCuePolicy` owns spoken
  stage deduplication.
- `MapCameraCoordinator` owns browse/search/planning authority. Active navigation and maneuver
  preview still use `NavigationCameraController` inside `NavigationScreen`; this is a known split
  and must not become a second independent camera writer.
- `NavigationRoadIntelligence` owns GPS-derived OSM tiles, current-road matching, enforcement and
  road objects. It is intentionally separate from route-provider geometry.
- `NavigationEventLog` owns bounded diagnostics and export.

Defects/gaps found before implementation:

1. `NavigationRoadIntelligence.cameraEvents` returned no camera approach whenever `guided` was
   true. That suppressed all guided Apple/OSRM/Valhalla camera warnings, even though the warning is
   derived only from the GPS fix and independently matched OSM way.
2. `SpeedCameraProvider` required `from`, `to` and all device nodes on one OSM way. Multi-way
   average-speed relations were rejected. `AverageSpeedZoneTracker` was also cleared whenever the
   matched way changed, so continuity across OSM way transitions was impossible.
3. `NavigationRequestGate` was shared by faster-route checks and replacement routing. An
   in-flight alternative request could delay a confirmed-deviation reroute by up to 12 seconds.
4. Replacement-route drift used only the request origin and a speed-scaled allowance. A slow
   provider response could reject a perfectly usable route that passes the current position.
5. `NavigationLocationFilter.estimatedPosition` existed but was never used. A short tunnel/dropout
   produced no display continuity.
6. There was no explicit GPS-quality model separate from route matching. A poor fix and an
   ambiguous match could be conflated in diagnostics.
7. Route-match confidence did not include progress plausibility. A geographically near future
   segment on a self-crossing route could score as usable.
8. High-speed missed turns used the same four-second confirmation window as urban driving.
9. Arrival required the pin to be inside the strict arrival radius even when the route endpoint
   was reached and the vehicle had stopped at a large venue.
10. Reroute latency and stale/cancelled responses were not measured or exported.

## 4. Checkpoint implementation

### Checkpoint 1 - Navigation Accuracy Foundation (build 29)

- Added `NavigationGPSQuality` (reliable, reduced accuracy, approximate, stale, estimated,
  unavailable) separate from `GPSValidityState` and `RouteMatchState`.
- Added plausible-travel scoring to `RouteGeometryIndex.match`. A forward jump that exceeds the
  elapsed-time/speed envelope is penalised and marked unreliable; it can no longer advance the
  confirmed cursor. Legitimate movement and short GPS gaps remain accepted.
- Added confidence continuity factor so a geometrically close but implausible match cannot present
  high confidence.
- `NavigationTracker` freezes progress, maneuver advancement and arrival when the match is
  implausible, while still displaying the reliable physical GPS position.
- `DeviationDetector` shortens confirmation to 3 seconds above 22 m/s (about 79 km/h), keeps the
  three-sample requirement, and records `missedTurn` when the vehicle has passed the pending
  maneuver.
- `NavigationSession` now distinguishes GPS quality, supports 5-second display-only dead
  reckoning during a short outage, and never uses the estimate for confirmed progress, maneuver
  advancement, arrival or average-speed distance.
- Replacement routing pre-empts an in-flight alternative check. Faster-route checks no longer
  consume the replacement request gate.
- Replacement responses are validated against the current position and the candidate route
  geometry, not only against elapsed origin drift.
- Added reroute attempt/success/failure/cancellation/stale-response counters and latency samples
  to `NavigationEventLog` and the diagnostics screen.
- Added a bounded venue-radius arrival fallback for stopped vehicles at large or imprecise
  destinations, with the strict radius retained while moving.
- Tests: `Tests/V65NavigationAccuracyTests.swift`.

### Checkpoint 2 - Guidance Experience (local commit, rides with build 31)

- Navigation marker: stable annotation identity is unchanged; added short-arc heading wraparound
  coverage so 359° to 1° never rotates through 180°.
- Camera: `MapCameraCoordinator` remains the authority for browse/search/planning. Active
  navigation continues to use the single `NavigationCameraController`; no second writer was added.
- Voice: Czech maneuver clauses now use natural "Za 500 metrů odbočte doprava" grammar (no comma),
  and camera warnings use explicit Czech phrases such as "Pozor, stacionární radar" and
  "Pozor, úsekové měření."
- Maneuvers/roundabouts: preserved the V6.4.2 canonical ordinal pipeline. No angle-only ordinals
  or cross-provider associations were introduced.
- ETA/alternatives/waypoints: preserved existing ETA smoothing and alternative thresholds. The
  reroute changes above stop an alternative check from delaying a deviation replacement. Arrival
  gains the bounded stopped-vehicle venue radius.
- Walking/cycling: preserved corridor, threshold, presentation and North Up/Heading Up behaviour.

### Checkpoint 3 - Radar Intelligence 2.0 (build 31)

- Removed the guided-navigation camera guard. GPS-derived current-road warnings now run in Apple,
  OSRM and Valhalla guidance and Free Drive.
- Replaced the per-way section provider with a graph-wide index and multi-way relation model.
- Average sections track by relation id and section offset; way transitions, tile refreshes and
  short gaps no longer reset a valid measurement.
- Adaptive warning distance with manual fixed-mode migration.
- Compact radar card, average-section progress HUD, distinct native markers and direction-aware
  relevance.
- Settings, country policy explanations and diagnostics.
- Tests: multi-way section identity, way-transition continuity, partial start, reversal, long gap,
  adaptive distance, alert store dedup/expiry.

### Checkpoint 4 - Road Alerts and final V6.5 (build 32)

- `RoadAlertProvider` architecture.
- Canonical alert model, freshness, expiration and deduplication.
- Authorised providers only; Waze remains unavailable and honestly reported.
- Performance, walking/cycling regression protection, background recovery, final IPA.

## 4a. Physical iPhone 14 acceptance checklist

1. Install the final `NovaMaps-v1.7.0-SideStore.ipa` via SideStore or LiveContainer and confirm
   version `1.7.0` with the expected build number.
2. Drive a normal urban route: confirm the marker follows the road, the camera keeps the vehicle in
   the lower unobstructed area, and the instruction/radar cards do not cover each other.
3. Approach a junction with a genuine missed turn: confirm the deviation is detected promptly,
   the old route remains visible during recalculation, and the replacement installs atomically.
   Check Settings -> Navigation diagnostics -> Rerouting for latency, stale and failure counts.
4. Drive under a short tunnel or GPS shadow: confirm the marker continues briefly, the HUD shows
   degraded/estimated status, confirmed progress does not jump, and recovery is smooth.
5. Approach a known fixed speed camera in guided navigation and in Free Drive: confirm the card,
   marker, optional sound and Czech speech. Repeat on the opposite carriageway and confirm no
   warning.
6. Approach a red-light camera: confirm the distinct icon and card.
7. Drive a verified multi-way average-speed section: confirm the section HUD, limit, current speed,
   observed average, remaining distance and progress bar. Confirm the measurement does not reset
   when the OSM way changes. Start a second run inside the section and confirm the partial label.
8. Stop inside a section and confirm the average does not advance; simulate a GPS gap and confirm
   the average becomes unavailable/partial rather than fabricated.
9. Check Czech voice: “Za 500 metrů odbočte doprava”, “Pozor, stacionární radar”,
   “Vjíždíte do úsekového měření”, “Úsekové měření skončilo”. Verify priority against a simultaneous
   maneuver instruction, Bluetooth, a phone call and music ducking.
10. Confirm a disabled camera category hides its markers and warnings, and an unsupported country
    disables enforcement warnings while keeping the ordinary speed limit.
11. Regression: search `Šantovka`, open a result, start Directions, close the planner, confirm the
    search batch/viewport returns. Confirm route rendering remains native blue with orange/red/dark
    red bands and a gray traveled prefix.
12. Test light/dark, standard/satellite/hybrid, 2D/3D, rotation, North Up/Heading Up/Course Up,
    Dynamic Type, Reduce Motion and VoiceOver.
13. Record actual device evidence separately from engineering estimates. Do not treat a successful
    compile or IPA package as runtime acceptance.

## 5. Test strategy

Executed locally: none (Windows host, no Xcode). The authoritative compile and XCTest signal is
GitHub Actions.

Unexecuted until `Full Verification`:

- `NovaMapsTests/V65NavigationAccuracyTests`
- existing `NavigationAccuracyTests`, `LiveNavigationAccuracyTests`, `NavigationEngineTests`,
  `NavigationEngineV5Tests`, `CityReplayScenariosTests`
- new V6.5 radar and alert suites (added with their checkpoints)
- UI smoke journeys and Release smoke tests.

## 6. Checkpoint log

### Checkpoint 0 - Branch and decisions

- **Branch:** `feature/v6-5-navigation-radar-waze-intelligence`
- **Commit:** `0072e1b` (baseline, no code changes yet).
- **Completed:** baseline recovery, branch creation, Grill Me Round 1, this document,
  `RADAR_INTELLIGENCE_2_0.md`, `WAZE_INTEGRATION.md`.
- **Next step:** implement Checkpoint 1, update version/build, run the Fast IPA.

### Checkpoint 1 - `c675ebd` (build 29, verified compile)

- **Completed:** GPS quality model, plausible-travel guard, confidence continuity, high-speed
  deviation window, display-only dead reckoning, reroute pre-emption, replacement connectivity,
  reroute metrics, venue arrival fallback, tests.
- **Changed files:** `Sources/Navigation/NavigationMotion.swift`,
  `Sources/Navigation/NavigationProgress.swift`, `Sources/Navigation/RouteGeometryIndex.swift`,
  `Sources/Navigation/NavigationSession.swift`, `Sources/Navigation/NavigationEventLog.swift`,
  `Sources/Design/NavigationDiagnosticsView.swift`,
  `Tests/V65NavigationAccuracyTests.swift`.
- **Fast IPA:** [run 47234112386](https://github.com/Brabal01/nova-maps-ios/actions/runs/47234112386)
  **succeeded** at `c675ebd` (4m 0s). Compile/package only; tests `NOT RUN`.
- **Next step:** Checkpoints 2-3, build 31.

### Checkpoint 2-3 - `167d5a3` (build 31, verified compile)

- **Completed:** heading wraparound, Czech clause grammar and camera speech; graph-wide multi-way
  enforcement model; relation-id section tracking; guided warning guard removal; adaptive warning
  distance; compact radar/average card; native category markers; country policy explanations and
  diagnostics; `RoadAlert` provider seam and store.
- **Changed files:** `Sources/RoadIntelligence/SpeedCameraProvider.swift`,
  `Sources/RoadIntelligence/NavigationRoadIntelligence.swift`,
  `Sources/RoadIntelligence/RoadAlert.swift`, `Sources/Navigation/NavigationSettings.swift`,
  `Sources/Navigation/NavigationSession.swift`, `Sources/Design/RoadIntelligenceViews.swift`,
  `Sources/Design/NavigationScreen.swift`, `Sources/Design/NavigationDiagnosticsView.swift`,
  `Sources/Map/RouteOverlayManager.swift`, `Tests/SpeedCameraTests.swift`,
  `Tests/V65NavigationAccuracyTests.swift`, localization files.
- **Fast IPA:** [run 47236128279](https://github.com/Brabal01/nova-maps-ios/actions/runs/47236128279)
  **succeeded** at `167d5a3` (4m 0s). Compile/package only; tests `NOT RUN`.
- **Next step:** final build 32 and handoff.

### Final build 32 - `67559a2` (verified compile)

- **Completed:** canonical `RoadAlertStore` integration with the OSM enforcement index;
  source-aware dedup/expiry diagnostics; short category titles; preference-filtered markers; final
  documentation and physical checklist.
- **Fast IPA:** [run 47237098683](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683)
  **succeeded** at `67559a2` (4m 14s). [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683/artifacts/15788409277)
  is `3,954,315` bytes, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Tests executed:** none locally. Fast IPA compiles the app target only.
- **Next step:** manual targeted `Full Verification` and the physical iPhone 14 checklist.
