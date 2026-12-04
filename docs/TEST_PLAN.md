# Test plan (V5)

## V6.7 targeted verification

- Run `NovaMapsTests/V67LaneGuidanceTests` first. It covers native Valhalla lane bitmasks, the
  top-level `turn_lanes` request, OSRM string/absent `valid`, `none` as unknown, direction-aware OSM
  arrays, count/access/destination validation, road-reference edge cases, independent graph
  association, straight-through compatible lanes, HUD identity rejection and Czech lane voice.
- Then run `V66ValhallaMetadataTests`, `V66RoadIntelligenceTests`, `RoutingArchitectureTests` and
  the existing unit/UI suites.
- In `Full Verification`, set `test_filter` and keep `run_release_smoke` enabled. The workflow now
  runs the targeted Debug test and Release Smoke in the same dispatch; it still withholds the
  Verified IPA because a test filter is not a complete verification run.
- Physical iPhone 14: category search → place → Directions → Valhalla route → multi-lane approach →
  signboard → preview → return → pass maneuver → recalculation. Confirm stale lanes disappear and
  Czech lane speech is not repeated.

## V5.1

Run RedesignJourneyTests with the existing UI suites. Inspect screenshots 40–45 for map styles, cycling, transit and structured driving guidance. Compare V5 and V5.1 at identical font size and orientation, verify 44 pt touch targets, VoiceOver focus, keyboard bounds, safe map attribution and background/foreground transitions.

## 1. Automated Unit Tests (`Tests/`)
- **`RoutingArchitectureTests.swift`**: Polyline6 & Polyline7 decoding, Valhalla structured roundabout/signpost decoding, OSRM lane guidance decoding, Transitous Prague PID real-time transit decoding, `RouteValidator` straight-line rejection, `CompositeRoutingProvider` fallback chain & metadata tracking.
- **`NavigationEngineV5Tests.swift`**: Directed map matching (180° opposite-direction rejection), stationary heading lock, `OffRouteState` single-spike immunity vs sustained deviation + return, 4-stage adaptive `NavigationCuePolicy` (highway vs urban vs walking), `TransitNavigationTracker` underground subway estimation.
- **`CityReplayScenariosTests.swift`**: Deterministic synthetic GPS traces for Olomouc (roundabout), Valašské Meziříčí (highway exit + arrival), Brno (parallel out-and-back carriageways), Prague (walking corridor), Vienna (multi-lane guidance + post-turn clearing), and London (detour + off-route detection).
- **Retained V1–V4.1 suites**: `GeoPointTests`, `ExplorerPresentationTests`, `SearchEngineTests`, `SettingsAndLibraryTests`, `RoutePlanningTests`, `RouteLibraryAndSpatialTests`, `NavigationEngineTests`, `NavigationAccuracyTests`, `RoadIntelligenceTests`, `SpeedCameraTests`.

## 2. Automated UI Tests (`UITests/`)
- `ExplorerSmokeTests`, `RoutePlannerSmokeTests`, `NavigationSmokeTests`, `InterfaceJourneyTests` — verified via Xcode 27.2 iPhone simulator in GitHub Actions, exporting simulator screenshots as CI artifacts.

## 3. Local Windows Static Checks
- 1:1 localization key parity & syntax check (`en.lproj` vs `cs.lproj`).
- Swift balanced delimiters & secret/private-API scan.
- Live schema probe against Valhalla, OSRM, and Transitous public endpoints (completed 2026-12-02).

## 4. Physical iPhone Verification Checklist (Pending Hardware)
- Install SideStore IPA on physical iPhone.
- Live driving test (Olomouc / Valašské Meziříčí / Brno / Prague): verify turn timing, roundabout exit count, lane guidance clearing, highway rerouting without U-turn, tunnel recovery, and Czech voice ducking over Bluetooth/Car audio.
- Live walking, cycling (Valhalla), and public transit (Transitous PID/IDOS) trips.
- Keyboard & scroll ergonomics in Search on small (SE/mini) and large (Pro Max) iPhones in light & dark mode.
