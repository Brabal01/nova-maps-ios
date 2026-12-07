# Nova Maps - Aurora UI Progress Log

- **Date**: 2026-12-07
- **Branch**: `feature/aurora-ui-complete-redesign` (branched from V7 baseline `feature/v7-radar-engine-public-transport` at `7bf6c4b6b91478430727ec39de1f01d7e9c7faa2`)
- **Version / Build**: `3.0.0 (54)`
- **Compiled Code SHA**: `b1694550cc402a062a807e3b96ba489c1659802d` (audit baseline; see build 54 entry below)

## Build 54 - Radars, panel freeze, authorized photos, fuel prices and parking fees

### 0. Baseline audit and the first real failure

- The remote `feature/aurora-ui-complete-redesign` was verified at
  `b1694550cc402a062a807e3b96ba489c1659802d` with `3.0.0 (53)`. The local uncommitted audit
  references and the design reference images stay untracked and untouched.
- The earlier development notes still referenced the older SHA `7ee51ab`. The audit was redone
  against the actual source and CI.
- The **first real failure** was found in the Full Verification run `47715648976`: the Debug
  unit test target did not compile because `Tests/AuroraPanelAndWazeTests.swift` used a bare
  `MapStyle` that is ambiguous between `MapKit.MapStyle` and the app `MapStyle`. The step
  reported `success` only because it carries `continue-on-error`, so the quality gate withheld
  the Verified IPA. The test now qualifies the app type.
- Build 54 Fast IPA: [Run 47722217904](https://github.com/Brabal01/nova-maps-ios/actions/runs/47722217904)
  - succeeded for `a14f548` (`UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`).
- The Full Verification run `47722239151` was dispatched manually for the same branch with
  `run_unit_tests=true`, `run_ui_tests=true`, `run_release_smoke=true` and an empty
  `test_filter`.

### 1. Radars appear late or never

- **Root cause of the missing layer.** `RadarLayerStore.fail` scheduled a single automatic
  retry with a hard 30 s ceiling. A longer `Retry-After` from the public Overpass service
  therefore consumed the only retry before the cooldown ended, and the layer stayed
  `unavailable` forever. An HTTP `429`, `503` or `504` was not retried at all.
- The retry now waits for the provider's real `nextAllowedRequestDate`, the budget is bounded
  and renewable, and a rate limited or temporarily unavailable response is treated as a
  transient state.
- **Cache first.** The layer now paints a covering batch from the on-disk cache on a cold
  start instead of waiting for the network, and a fresher network result always wins.
- **Stable acquisition key.** The acquisition box is snapped outward onto a 0.01 degree grid,
  so a small pan reuses the cached request instead of issuing another Overpass request. A
  viewport across the anti-meridian reports reduced coverage honestly.
- **Refresh keeps the usable points.** A failed refresh keeps the visible allowed points on
  the map and reports stale data instead of emptying the layer.
- A slow load shows a distinct state and never clears the cached batch.
- Regression coverage: `Tests/Build50RadarIntegrityTests.swift`.

### 2. The bottom panel only collapsed partly

- **Root cause.** `PanelDrag.bounds` derived its range from the first and the last detent
  only. In a short or landscape viewport the detents were not ascending (`[220, 280, 192]`),
  because the expanded height used a proportional formula while compact and middle had hard
  floors. The range collapsed to a single point and the panel froze half collapsed.
- The range is now derived from the extreme detents and `PanelHeight.detents(...)` guarantees an
  ascending sequence that fits the viewport including the mandatory header.
- **A real compact Home position.** `PanelHeight.contentHeight` reserved 220-310 pt of content
  for the collapsed Home position before the header was added. The collapsed Home position now
  keeps the drag handle plus one short contextual row (about 60 pt in total) and the full Home
  layout stays in the middle position.
- Regression coverage: `Tests/AuroraPanelAndWazeTests.swift`.

### 3. Authorized photos in the search results

- Only a result with an exact OpenStreetMap identity may carry an image, and the image comes
  from Wikimedia Commons, so its author and its license are always known.
- One narrow OpenStreetMap lookup covers the whole visible window instead of one lookup per
  row. The per-identity cache is shared with the place detail, a confirmed miss is cached
  briefly and a session budget bounds the number of lookups.
- The result row keeps the category artwork as the base layer, so a missing or failed image
  never shifts the layout. Thumbnails are downsampled to the real slot size.
- Regression coverage: `Tests/Build50SearchIntegrityTests.swift`.

### 4. Fuel prices at a specific station

- The first authorised region is France. The adapter asks the documented Records API for a
  small area around one place and never downloads a nationwide snapshot into the app. The
  user's own location is never sent and the source is selected by the region of the place.
- Every fuel kind keeps its own identity, price, unit, publication time and source condition.
  E10, SP95, SP98, diesel, E85 and LPG are never merged, and a sold out fuel carries no price.
- A station is matched by a close position, and several equally close candidates have to be
  separated by the address. Two neighbouring branches of the same brand are never joined by
  name alone, and an ambiguous match stays unknown.
- The place detail shows the confirmed prices with their own freshness, the source attribution
  and the license.
- Regression coverage: `Tests/FuelPriceTests.swift`.

### 5. Parking search and fees

- The fee state is typed as free, paid, conditional or unknown and is only derived from an
  explicit OpenStreetMap fee tag. A missing or an old tag never means free, a conditional
  tariff overrides a free tag, and a charge makes a place paid even when the amount is
  unknown.
- A charge is only parsed into a currency and a time unit when the source used a format the
  code understands. Everything else keeps the original wording.
- The result list offers the filters All, Free, Paid, Parking garages and Park and ride. The
  Free filter keeps confirmed facts only, and the Paid filter also keeps a conditional tariff.
- The parking kind comes from the OpenStreetMap key and value, so a garage and a park and ride
  are recognised without a second request.
- Regression coverage: `Tests/ParkingFeeTests.swift`.

### Still open

- **Transit trip geometry on the map** (checkpoint for the stop detail): the concrete trip with
  its `legGeometry` is not yet attached to the map. The block is the exact trip identity and the
  provider capability, not the map renderer.
- **Waze in-app alerts**: there is still no authorised partner feed, so the app must state the
  real coverage instead of implying live Waze data. The official destination handoff stays live.
- **Other regions for fuel prices**: Czechia needs a documented open feed or an explicit
  permission, Spain and the UK need their own documented licence and unit handling, Germany
  needs a key and an attribution, Austria has an online calculator rather than an approved
  feed.
- **Physical iPhone 14 checklist** and the physical Waze hand-off remain open, see
  [AURORA_TEST_PLAN.md](AURORA_TEST_PLAN.md).

### Regressions found by the build 54 verification and fixed

The build 54 Full Verification run on the panel candidate reached the Debug suite for the
first time since the test target stopped compiling. The first complete run reported
**579 Debug tests: 563 passed, 15 failed, 1 skipped, 0 flaky**, plus 1 failed Release smoke
case. A second run with targeted fixes reported **570 passed, 15 distinct failures**, and it
confirmed three of the four attempted fixes:

1. **`FuelPriceTests.testTwoOppositeStationsAreNeverMergedByNameAlone`** encoded the wrong
   expectation. The address does separate two neighbouring branches, which is the intended
   rule. The regression now asserts the separated match, and a new regression covers the
   genuinely ambiguous case. **Fixed and confirmed.**
2. **`routeStart` matched several elements** (`ReleaseSmokeTests`, `RoutePlannerSmokeTests`).
   The visible origin field of the Aurora route endpoints bar keeps the identifier, and the
   planner controls get their own identifiers. **Fixed and confirmed.**
3. **A submitted search landing on the compact result summary** was attempted and reverted.
   The measured run showed the change fixed no test and broke two: the unit regression for the
   result batch and the live Apple restaurant search both expect the submitted search on the
   middle position. The submitted search therefore stays on the middle position.
4. **The keyboard covering the search editing surface** was attempted. The panel now keeps the
   keyboard safe area, but the two keyboard journeys still fail on the same assertions, so the
   root cause is elsewhere and the change alone is not the fix.

### Transit trip route on the map

The trip details already carried the timeline, the selected stop and the attribution, but
not the path of the ride. The trip request now asks for the detailed legs, which carry the
exact path of every ride, and the geometry is decoded from the provider formats. With
`joinInterlinedLegs=false` every provider segment keeps its own geometry, so a transfer is
never merged into one line.

The trip detail gained a map with the route in the line colour, the stops as small markers
and the boarding stop highlighted by its stop identity and the planned time. A manual camera
movement is preserved and the whole route is an explicit action. When the provider does not
publish the path, the verified stops stay on the map and the missing geometry is stated as
`The exact route is not available` instead of drawing a guessed straight line. The stop detail
gained a visible `Show lines` action next to its header. Regressions live in
`Tests/TransitTripGeometryTests.swift`.

### Still open in the UI suite
Fifteen UI regressions remain unfixed and are documented rather than hidden:

| Test | Failing assertion |
| --- | --- |
| `InterfaceJourneyTests.testSearchMapDetailAndFixtureRoute` | the panel reads "Half height" where "Compact" is expected, and the `expandSearchResults` control is missing |
| `InterfaceJourneyTests.testAreaSearchKeepsResultsUntilExplicitRefresh` | the `expandSearchResults` control is missing |
| `InterfaceJourneyTests.testLiveAppleRestaurantSearchWhenServiceResponds` | the search result surface is missing |
| `SearchJourneyTests.testZeroOneAndManyResultsKeepBatchAndReturnContext` | the committed result batch is not preserved |
| `RedesignJourneyTests.testCzechDarkSearchKeyboardScrollAndSelect` | the editing surface reaches the screen bottom instead of stopping above the keyboard, and `explorerPanelScroll` is missing |
| `RedesignJourneyTests.testKeyboardDoesNotCoverSearchListAndCloseRestoresDock` | the same keyboard overlap |
| `V7LayerJourneyUITests.testRadarMarkersAreVisibleAndSelectableWithoutGuidance` | the `TEST FIXTURE` navigation bar and the "Mapped speed limit" row never appear after the radar marker is tapped |
| `V7LayerJourneyUITests.testTransitStopDepartureAndTripUseProductionPresentation` | the `Fixture Central` navigation bar and the `transitDepartureTrip` button never appear after the stop marker is tapped |
| `V8EndToEndJourneyTests.testUninterruptedTransitStopBoardTripAndReturn` | the `transitDepartureTrip` button never appears |
| `V8EndToEndJourneyTests.testUninterruptedFreeDriveWithRadarLayerAndDetail` | the `Done` button never appears |
| `V62VisualVerificationTests.testV62TrafficPreviewSolidWalkingAndETABubbles` | the `routeAlternative` button never appears after the directions action |
| `V68ManeuverPreviewUITests.testManualZoomOutSurvivesGestureCompletionAndRecenterKeepsSelection` | the manual zoom out leaves the camera at 90 instead of more than 143 |

The common shape is that a surface is laid out in the view hierarchy but does not reach the
accessibility tree, so the UI test cannot find or tap it, and that the search panel does not
report the compact position. These journeys need a focused reproduction on a simulator before
they can be fixed with confidence.






## Completed in Build 53 (`7ee51ab`)

1. **M0 — Audit & Baseline**: Verified remote branch, CI history, all 10 local reference PNGs (`docs/design/references/owner-map-redesign/01..10`, kept untracked pending publication clearance), and confirmed exact root causes in `InteractivePanel.swift`, `ExplorerView.swift`, `NavigationScreen.swift`, `RouteOverlayManager.swift`, and `NavigationMap.swift`.
2. **M1 — Aurora Design System (`ed02f67`)**: Aligned `NovaPalette` light/dark surfaces and text roles (`#F8F7FC`/`#0A1327`, `#FFFFFF`/`#14233F`, `#F0F2FC`/`#192C4A`, `#10132D`/`#F5F7FF`, `#505477`/`#B7C7E4`), added deterministic `AuroraContrast` WCAG 2.1 ratio helper, added fixed-height `NovaSkeletonRow` and non-blocking `AuroraQuickGuideView`, bumped `project.yml` and `SettingsView.swift` to `3.0.0 (53)`, and verified 100% EN/CS localization parity (`1,459 / 1,459` keys, `0` duplicates, `0` syntax errors).
3. **M2 — P0 Continuous Bottom & Top Panel (`9fbd416`)**:
   - Replaced dual `@GestureState` commit logic in `Sources/Design/InteractivePanel.swift` with a single-owner `PanelDragSession` state machine stored in `@State`, plus `@GestureState` cancellation watchdog.
   - Added scroll-to-panel handoff origin rebasing (`scrollOffsetY <= 1`) and `.scrollDisabled(dragSession.isDraggingPanel)` to eliminate jump and simultaneous double-motion.
   - Separated non-animated `onDragCommit(preset, position)` from preset `onSelection`, fixing the `ExplorerView.resize` and `NavigationScreen.setDrawerExpanded` bug that wiped `freePosition = nil` and animated back to detents.
   - Wired top-anchored Light Search settled height into `ExplorerView.effectiveTopInset`, guarded `NavigationScreen.drawerHeight` geometry updates during drag, added `NovaSignposts.panel`, and added `"Expand panel"` / `"Collapse panel"` VoiceOver actions on `PanelHandle`.
4. **M6 & M7 — P0 Solid Blue Walking Line & Rotating Directional Arrow (`9fbd416`)**:
   - Removed `[1, 13]` dash pattern from `.walking` in `Sources/Map/RouteOverlayManager.swift` so walking routes and active transit walking legs draw a continuous solid Aurora blue polyline with rounded caps/joins and high-contrast casing.
   - Replaced `figure.walk` substitution and identity-transform freeze in `NavigationMapPinView` (`Sources/Map/NavigationMap.swift`) with the standard directional arrow (`location.north.fill`) rotating smoothly on both walking and active transit walking legs (`NavigationScreen.swift`).
   - Added `NavigationCameraController.resolvedPinBearing(...)` for stationary pedestrian compass orientation without moving position or triggering reroute.
5. **M3, M4, M5, M8 — P0 Expanded Validated Waze Destination Handoff (`9fbd416`)**:
   - Extracted shared `Sources/Routing/WazeHandoff.swift` (`https://waze.com/ul?ll=lat,lon&navigate=yes&utm_source=nova_maps_ios`, POSIX decimal dot, strict coordinate bounds, multi-stop final-destination disclosure, zero user location/history/geometry transmission).
   - Wired into Place Detail (`PlaceDetailView.swift`), Driving Route Preview (`RoutePreviewViews.swift`), Saved Place menu (`SavedPlacesView.swift`), and Active Driving drawer (`NavigationScreen.swift`, preserving active Nova Maps navigation on return).
6. **M3, M9, M10 — Skeletons & Optional Quick Guide (`ed02f67`)**:
   - Added fixed-height `NovaSkeletonRow` loading placeholders to `SearchContents.swift` and optional `AuroraQuickGuideView` entry in `SettingsView.swift`.
7. **Tests Added & Updated (`7ee51ab`)**:
   - Updated `Tests/V63NavigationAndRenderingTests.swift` and `UITests/RedesignJourneyTests.swift` for continuous solid walking lines.
   - Added `Tests/AuroraPanelAndWazeTests.swift` covering panel 17/43/71% release (`<= 2 pt`), 20-cycle zero drift, top-anchor inversion, scroll handoff rebase, degenerate bounds, solid walking polylines (standard + hybrid), rotating walking arrow + stationary compass, Waze POSIX URL + multi-stop flag, and WCAG 2.1 contrast ratios.

## CI / Artifact Record (Build 54)

- **Fast IPA Build**: automatic on every push to `feature/**`. The build 54 candidates are
  [Run 47724104291](https://github.com/Brabal01/nova-maps-ios/actions/runs/47724104291) and the
  earlier candidates listed below.
- **Verification Label**: `UNVERIFIED - DEVICE TEST BUILD` (automated unit/UI/Release smoke
  tests **NOT RUN** in the Fast IPA Build).
- **Full Verification**: manual `workflow_dispatch` on `feature/aurora-ui-complete-redesign`
  with `run_unit_tests=true`, `run_ui_tests=true`, `run_release_smoke=true`, `test_filter=""`.
  The build 53 candidate run was [47722239151](https://github.com/Brabal01/nova-maps-ios/actions/runs/47722239151).

## CI / Artifact Record (Build 53)

- **Fast IPA Build**: [Run 47713919710](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710) — **completed / success** on `xcode-27` for `7ee51ab113c7d93299c48621d298d3bc75463df0`.
- **Artifact**: [NovaMaps-SideStore-Fast (ID 16015145169)](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710/artifacts/16015145169) — `6,290,432` bytes, ZIP digest `sha256:81be0666cea88c49ec82b10b3b8a4f670e898d254840879bf98df94a1c85396a`.
- **Verification Label**: `UNVERIFIED — DEVICE TEST BUILD` (automated unit/UI/Release smoke tests **NOT RUN** in Fast IPA Build).
- **Full Verification**: Pending manual `workflow_dispatch` on branch `feature/aurora-ui-complete-redesign` (`run_unit_tests=true`, `run_ui_tests=true`, `run_release_smoke=true`, `test_filter=""`, `guidance_smoke_only=false`).

## Open Blockers & Next Steps

1. **Dispatch Full Verification** on `feature/aurora-ui-complete-redesign` to execute `AuroraPanelAndWazeTests`, `Build50RadarIntegrityTests`, `Build50SearchIntegrityTests`, `FuelPriceTests`, `ParkingFeeTests`, the full Debug unit/UI suites, the Release smoke tests and the screenshot export, to promote build 54 to `NovaMaps-SideStore-Verified`.
2. **Physical iPhone 14 Checklist**: Install build 54 via SideStore over build 53 (after backing up saved places), verify the collapsed Home position, the continuous panel drag/release/scroll handoff, the solid blue walking line + rotating arrow (walking & transit walking), the authorized search photos, the fuel price of a real French station, the parking fee chips, the Waze hand-off in all 4 contexts, and a 30-minute guidance soak / Instruments frame profiling (`AURORA_TEST_PLAN.md`).
3. **Documented External / Policy Blockers (Not Shipping Unverified)**:
   - Screen #15 Live vehicle positions: requires authorized regional GTFS-RT `VehiclePositions` provider feed.
   - In-app Waze live alerts/traffic: requires partner authorization and secure non-embedded credential delivery; official Waze destination handoff is live and the coverage panel states the real partner situation.
   - Screens #61–65 Live Activities & Dynamic Island: deferred to V11 per `AGENTS.md`.
   - Screens #67–70 WidgetKit extensions & CarPlay: require separate signed extensions / Apple CarPlay navigation entitlement outside the entitlement-free SideStore IPA.
   - The concrete transit trip geometry on the map: needs the exact trip identity and the provider `legGeometry` capability for the authorised feed.
   - Fuel prices beyond France: Czechia needs a documented open feed or an explicit permission, Spain and the UK need their own documented licence and unit handling, Germany needs a key with an attribution, Austria has an online calculator rather than an approved feed.
