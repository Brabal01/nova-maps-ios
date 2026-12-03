# Test plan

## V6.3 Search Experience 2.0 & Navigation Experience (`1.5.3` build `14`)

- **Default CI vs Full Verification:** Automatic pushes run `Fast IPA Build` (automated tests `NOT RUN`, artifact `NovaMaps-SideStore-Fast` labeled `UNVERIFIED — DEVICE TEST BUILD`). All unit, UI, Release smoke, and screenshot suites remain intact in the repository and are executed on demand via manual `Full Verification` (`workflow_dispatch`, with optional `test_filter`).
- **New unit suites:**
  - `V63NavigationAndRenderingTests`: solid `#007AFF` driving route default, V6.2 upgrade migration preserving explicit user opt-in, `TranslucentTrafficCorridorRenderer` continuous translucent fill, full-width traffic & solid cyan walking line, `NavigationCameraController` single-animation recenter + GPS coalescing + manual interruption, per-mode compass orientation defaults & strict North Up / Course Up / Heading Up resolution, `HeadingFilter` 0°/360° wraparound + `UserLocationConeMath` zero-double-rotation & real accuracy halo, and `ManeuverPreviewController` + `ManeuverPreviewAutoReturnPolicy`.
  - `V63PedestrianMapMatchingTests`: all 17 mandatory deterministic pedestrian replay scenarios (on route, 5 m/10 m/16 m/18 m parallel sidewalks, crossing street, obstacle detour, stationary phone spin, 24 m noisy GPS without false `gpsUnavailable`, wrong turn, opposite direction, missed maneuver, genuine GPS timeout, incompatible parallel road, underpass recovery, parallel-sidewalk arrival, backwards phone hold) + driving profile non-regression.
  - `V63SearchAndGlobalMatrixTests`: `PlaceSelectionCoordinator` 1-tap resolution & batch paging, **F-006** true Apple+Photon hybrid augmentation, **F-007** official Photon `osm_tag` category filters, **F-024** safe multi-attribute deduplication, global ranking of exact distant destinations, 16-city Global Verification Matrix (Olomouc, Prague, London, Paris, Rome, Berlin, Warsaw, Barcelona, New York, Toronto, Tokyo, Seoul, Dubai, Sydney, São Paulo, Cape Town), persistence safety, and `PlaceEnrichmentPolicy.isTemporarilySuspended == true`.

## V6.2 Global Traffic, Route Rendering & Navigation Experience (`1.5.2` build `13`)

- **New unit suites:**
  - `GlobalTrafficAndRenderingV62Tests`: F-001 (no fake segments in Release, stale/opposite-direction/parallel/grade-separated rejection, cross-border CZ–DE), F-002 & F-012 (pixel-level RGBA `CGContext` verification that `HollowRouteCorridorRenderer` has `alpha == 0` at route center and opaque outer rails), full-width traffic segments, continuous solid cyan walking route (`lineDashPattern == nil`), F-014 duplicate overlay ID deduplication, F-015 overlay+annotation desync repair, F-016 timestamp-invariant visual equality, and F-022 ETA bubble unique placement & collision solver.
  - `NavigationCameraAndStreetNamesV62Tests`: Navigation Camera 2.0 70–80% forward look-ahead with insets across 2D/3D, speed & roundabout adaptive zoom, stationary/GPS-loss hold, Czech & international street name extraction (`"Na kruhovém objezdu pokračujte na Vejdovského"` → `"Vejdovského"`), `"2 min"` duration formatting, F-008 OSRM fallback preference warnings, and F-013 voice priority queue.
  - `RoundaboutLaneAndRoadObjectsV62Tests`: Olomouc Vejdovského 130m 1st-exit regression, exits 1–5 & LHD London clockwise roundabouts, topological OSM exit counting (ignoring incoming one-ways & service ways), `OSMLaneParser` straight-through multi-lane highlighting (`left;through|through|right`, `left|through|through;right|right`) & follow-up preferred lane, `RoadObjectsEngine` (on-route signals/crossings/stops vs opposite-direction/bridge exclusion), and 15-city Global Verification Matrix (Olomouc, Prague, London, Paris, Berlin, Rome, Warsaw, Vienna, New York, Toronto, Tokyo, Seoul, Sydney, São Paulo, Cape Town).
- **New UI visual verification suite:** `UITests/V62VisualVerificationTests.swift` captures real iPhone 14 simulator screenshots (`50`–`54`) covering traffic preview & ETA bubbles, continuous solid walking route, active driving camera 2.0, roundabout exit number inside ring + lanes below instruction, and Traffic settings with Apple fallback disclosure.

## V6.1 Foundation & Release Safety (`1.5.1` build `12`)

- **New unit suites:** `PersistenceSafetyAndImportTests` (19 scenarios covering F-003 corruption quarantine, partial recovery, legacy v1 migration, downgrade protection, Home/Work/collection integrity, `RouteLibrary` corruption guard, and F-019 import limits, invalid coordinates, schema rejection, atomic partial confirmation, exact deduplication, and replace-backup-restore) and `POIDataSafetyTests` (5 scenarios verifying F-004/F-005 temporary hard suspension of unverified external enrichment with zero network calls while preserving Apple/Photon search and native details).
- **Release (`SideStore`) simulator smoke tests:** `NovaMaps-ReleaseSmoke` scheme runs `UITests/ReleaseSmokeTests.swift` against the actual `SideStore` Release configuration via `bash scripts/test-release-smoke.sh` (zero Debug fixtures, zero retries).
- **Flaky-test reporting & Release quality gate:** `scripts/analyze-test-results.py` parses simulator test logs, publishes failed and retried-flaky test tables to GitHub Step Summary, and blocks `NovaMaps-SideStore-Verified` publication if any test fails or retries.

## V4.1 guidance accuracy

The main CI runs the existing regression suite, new maneuver, values and diagnostics cases, and labeled right/left simulator screenshots. Optional `smoke_apple=true` runs actual `MKDirections` requests on a simulator after the regression suite. It records counts, classification summaries and confidence conflicts without persisting Apple geometry or original instruction text. Fields from a live route do not prove which real-world maneuver the driver reached. Follow the [supervised iPhone test plan](docs/V4_1_NAVIGATION_ACCURACY.md#practical-verification).

## V4 simulator and device acceptance

Run the `NovaMaps` scheme as described below. Road unit tests exercise parser integrity, GPS ambiguity, speed conditions, policy, camera anchors, monotonic zone tracking and cache handling. The separately dispatched OSM smoke test exercises the external provider. The speed and camera simulator captures use labeled Debug fixtures.

Use the [V3.2 device checks](#v32-acceptance) and confirm a SideStore update preserves favorites, settings, app data and route history. First check with OSM disabled and with the network disconnected. With OSM enabled, have a passenger operate the phone while checking urban roads, different posted limits, parallel roads, a ramp, a roundabout, bridges, tunnels, route recalculation, GPS gaps and Free Drive. A legal route through a mapped section can verify camera relevance and the zone estimate during a normal-speed passage. Test lock screen, Bluetooth, Spotify/audio ducking, localization, Dynamic Type and the iOS 18 material fallback. Use the simulator for over-limit demonstrations. Record observed features, mapped coverage, conditions and any disagreement with on-site signage.

## Automated

| Suite | Coverage |
| --- | --- |
| GeoPointTests | English and Czech coordinate formats, bounds, date-line distance |
| SettingsAndLibraryTests | Night schedule, units, defaults, saved roles, deduplication and deletion |
| SearchEngineTests | Late or cancelled results cannot replace a newer query. Region scope travels with the active request |
| ExplorerSmokeTests | Launch, enter coordinates, render a dropped pin, open Settings |
| RoutePlanningTests | Request flags, forward and backward schedules, totals, alternative selection, partial failure, cancellation, offline state, waypoint order and toll facts |
| RouteLibraryAndSpatialTests | Preferences, persistence, route-history deduplication, GPS privacy, corridor filtering, date-line geometry and handoff URLs |
| RoutePlannerSmokeTests | Open the planner, replace current location with typed coordinates, open route history and return to the explorer |
| NavigationEngineTests | Geometry, crossing and parallel candidates, route progress, GPS quality, heading, deviation and reverse travel, arrival, request backoff, faster alternatives, speech stages, stored itinerary and source isolation. Session tests cover precise startup, stop edits, failed replacement, cancellation, recovery, Free Drive and manual or automatic waypoint continuation |
| NavigationSmokeTests | Start the isolated Debug simulation, check the panel and permanent simulation label, switch 2D/3D, open remaining-route overview, resume follow, change voice mode and return to the explorer |
| ExplorerPresentationTests | Panel context, result and detail return, single sheet state, measurement isolation, stable annotation IDs, selection and cleanup |
| InterfaceJourneyTests | Debug-only fixture results, map annotation to detail and back, search error recovery, driving draft, alternatives, maneuver preview and waypoint editor |

Run `bash scripts/test-ios.sh` after XcodeGen generation. The script waits for simulator boot and lets Xcode retry a failed test once. Review both attempts in the log if a retry occurs. Automated search tests use a controlled response fixture and make no live requests. The coordinate UI smoke test can run without a place service response. Consult [project status](docs/PROJECT_STATUS.md) for executed results.

## Simulated location

Import `fixtures/PragueWalk.gpx` through Xcode's **Debug > Simulate Location** menu during an attached simulator session. Check the permission prompt, follow mode, stopping follow by panning and camera behavior when fixes stop. The fixture is a short sequence of manually authored positions for QA. It does not model compass hardware or car-speed behavior.

## Physical iPhone

1. Install through SideStore and launch at least once on iOS 18 and once on the current iOS when devices are available.
2. Check permission denial, allowing later in Settings, approximate location and location recovery after backgrounding. Walk outdoors to check the course camera. Test vehicle motion only as a passenger.
3. Switch all map styles, toggle traffic, tilt to 3D, restore north, drop a pin and measure between two points. Try an area with and without Look Around coverage. Test airplane mode and reconnection.
4. Switch to Czech and English. Exercise VoiceOver, Reduce Motion, accessibility text sizes, portrait and landscape, dark mode and local expiry/reinstallation through SideStore.
5. Search for an address, business, city and transit stop. Inspect a detail with available contacts and one with sparse data. Save and reopen a named place and a coordinate pin. Verify history deletion.

| Location | Foundation check | Later travel regression |
| --- | --- | --- |
| Olomouc | Search Horní náměstí, save a named pin, check traffic and categories | City traffic, tram transfers, roundabouts |
| Prague | Search Malostranské náměstí and compare map styles | Complex junctions, pedestrian routing, metro without GPS |
| Brno | Find Brno hlavní nádraží and search within the viewport | Urban driving and transfers from train to tram |
| Valašské Meziříčí | Search with diacritics, place a pin and test sparse coverage | Roundabout approach and regional bus/train interchange |
| Vienna | Search Wien Hauptbahnhof and Austrian addresses | Motorway transitions and rail/metro connections |
| London | Search Waterloo, test UK number/address display and Look Around availability | Dense pedestrian access, complex junctions and interchange |

The later travel regression column describes future test cases for route and transit functionality.

## V2 live integration and device checks

The following checks use MapKit's live data or physical hardware. Use the iOS 18 minimum and a current iPhone where available. Dates, alternatives and toll data can vary. Fixed fixtures cover the planning and persistence logic in CI.

| Scenario | Check |
| --- | --- |
| Olomouc → Prague by car | Request a real route, compare available alternatives by card and map line, and confirm the selected route stays prominent on shared segments |
| Olomouc → Brno by car | Compare default, avoid highways and avoid tolls. Verify warnings for any returned route that still includes them |
| Valašské Meziříčí → Olomouc | Compare leave-now with a future departure. Confirm the local display time and update timestamp behavior |
| Olomouc → Brno → Vienna | Add, edit, remove and drag intermediate stops. Compare arrivals at each stop and work backward from a chosen arrival time |
| Central Olomouc walk | Inspect a short route and maneuver focus. Try identical endpoints. On iOS 26+ also check cycling coverage with Apple |
| Search along the route | Find a restaurant, petrol station and parking. Verify map markers, open details and add a restaurant and petrol station to the correct legs |
| Pick points on the map | Choose and confirm start, destination and intermediate stops with a long press or the center tool. Test address fallback and cancellation |
| Saved trips and history | Save, rename, delete, reopen and edit a saved itinerary. Verify history deduplication, individual deletion, clear and opt-out |
| Share and open in Apple Maps | Verify the Share Sheet, optional current GPS sharing, stop order on iOS 18.4+ and endpoint fallback on older iOS releases |
| GPS, offline and cancellation | Deny location, plan from a different start, enable airplane mode and retry after reconnection. Make rapid changes and verify that stale results cannot reappear |
| Return to the explorer | Close the planner, verify route layers disappear and repeat the Foundation checks on all map styles. Exercise VoiceOver, Dynamic Type and the keyboard |

## V3 manual simulation

Use the Debug fixture in [Navigation simulation](docs/NAVIGATION_SIMULATION.md). Check progression past the intermediate stop and arrival at normal speed. Then check low accuracy and signal loss, stationary heading, reverse travel, sideways deviation and signal recovery. The point sequence and controls are synthetic and use no Apple routing service. Hardware, audio routing and true GPS authorization are outside this exercise.

## V3.1 screenshot workflow

The iOS build keeps named PNG attachments from the actual application running under XCTest. CI exports them to **NovaMaps-Simulator-Screenshots**. The standard test action covers the explorer, search, place card, planner, alternatives, waypoint editor, maneuver preview, driving and walking simulations, Free Drive, measurement, settings, dark appearance and landscape. When the runner offers them, the compact and large device profiles repeat the explorer checks with the already built simulator product.

Fixture-backed screenshots use Debug place and route providers with a visible test label. Driving and walking playback have a permanent **SIMULATION** banner. The other screens use the app's normal presentation, with a Core Simulator location for the Free Drive check. Download the PNG artifact and review map attribution, toolbar positions, panel height, text clipping and the device profiles. A simulator can show blank basemap tiles while Apple map content loads. The tile service and real POI coverage depend on the physical environment and network.

On a physical iPhone, repeat the complete explorer and place-to-route journey in Czech and English. Compare Standard, Hybrid and Satellite at a city zoom. Check native POI handling, result markers, keyboard dismissal and saved-place return. Test Reduce Motion, Reduce Transparency, Increase Contrast, VoiceOver and the largest Dynamic Type sizes on iOS 18 and on an iOS version with native Liquid Glass when available. Run logging-free SideStore update and on-road checks from the V3 sections.

## V3.2 acceptance

- In Olomouc, type **Restaurace** before submitting. Suggestions belong only in the list. Tap the keyboard Search key and check that the keyboard dismisses, the sheet lowers and the native map fits colored Apple restaurant pins without another action.
- Tap a pin, compare its name with the selected place, and tap Back. Check the query, panel height and map viewport against the earlier results. Open Directions, choose a real route and start navigation. Run the same journey in the simulator with labeled Debug results and guidance playback, and on an iPhone with actual Apple data and location.
- Pan across the city. Existing results should remain until tapping **Search this area**. Check that the earlier pins leave once the new result batch is committed. A small motion should leave the refresh action hidden.
- Try **Restaurace v Praze**, **Čerpací stanice** in Brno, **Parkoviště** in Valašské Meziříčí, and a specific address completion. The typed city-qualified text remains a text search. Results depend on Apple coverage.
- Compare light, dark and satellite map configurations. Check Apple attribution at the edge, hit targets on a compact device, fit around the keyboard and safe areas, orientation, Dynamic Type, VoiceOver, Reduce Motion and Reduce Transparency.

The simulator also attempts a live generic restaurant search in the Olomouc viewport with the production Apple provider. When the provider confirms an empty or unavailable response, XCTest records a skip. A live response with rows and missing visible markers fails the test. The labeled Debug suite separately controls restaurant responses, tests the area action and drives the route selection and Start journey.

## V3 physical iPhone checks

These are pending hardware scenarios. Start as a passenger with a conventional navigation app available. Have the passenger operate Nova Maps during road tests and stop safely to edit a route. Record iOS version, app build, expected behavior, observed timestamps and whether location was precise. Keep raw coordinates and personal destinations out of GitHub.

| Route or condition | Acceptance check |
| --- | --- |
| Short city drive in Olomouc | Launch from the chosen V2 option. Check the first cue, remaining route, traffic, ETA and the end action. Start away from the plan origin and confirm that the explicit replan keeps all stops |
| Olomouc to Brno motorway | Check speed units, highway camera distance, zoom before an exit and stable guidance at speed |
| Olomouc to Prague | Check long-route progress, usability and positioning. Observe temperature, energy use and memory over time |
| Route to Valašské Meziříčí | Compare the GPS marker, step advances and estimate freshness across urban and rural sections |
| Olomouc via Brno to Vienna | Verify stop order, arrival confirmation, pause at a waypoint, automatic continuation, skip, and overall ETA |
| Central Olomouc walk | Check compass stability, walking zoom and cues. Verify recalculation and arrivals with an intermediate stop |
| Roundabout and a red traffic light | Follow the planned exit. While stopped, verify that the map heading holds and no deviation or arrival is spoken falsely |
| Parallel frontage road and multi-level crossing | Observe raw-versus-matched behavior and the uncertainty state. Record any false trigger or jump to the wrong part of the route |
| Legal detour and legal turnaround | Check that the app waits for credible movement, updates to a replacement when connected and preserves stops. In airplane mode observe the failure, reconnect, and retry |
| Tunnel or shielded GPS | Verify the warning and fix age. Check that displayed motion stops and no arrival or stale cue fires. Verify recovery after a fresh fix |
| Locked screen and app backgrounding | Check spoken turns, location indicator, return to the right state, privacy settings, background toggle and stopping updates on End |
| Spotify or another media app | Compare ducking enabled and disabled. Verify that media volume restores after speech and that repeat and the three voice modes work |
| Phone call and Bluetooth | Start or receive a call safely as a passenger. Verify stale instructions clear, routing continues where supported and media or hands-free routing restores cleanly |
| Add a fuel, food or favorite stop | While stopped, preview insertion position and remaining order. Check that a successful route replaces the old one and that a failed edit preserves it |
| Parking at destination | Enable suggestions, test one search per approach, then target parking directly and check that suggestions remain suppressed. Select parking, arrive and reopen a walking plan toward the original destination |
| Faster-route card | Use a long drive with a qualifying Apple alternative, compare the displayed deltas, reject once and accept a fresh offer. A qualifying result depends on Apple coverage and current conditions |
| End and recovery | End explicitly, reopen, and check that recovery is cleared. For an unfinished session, relaunch and decline or accept a fresh route from a verified location |
| Free Drive | Start directly from the explorer, check current speed and orientation when stationary and moving, switch 2D/3D, pan, resume follow and end |
