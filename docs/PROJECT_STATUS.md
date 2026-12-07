# Project status

## Aurora UI - Build 54 Radars, Panel Freeze, Authorized Photos, Fuel Prices and Parking Fees (`3.0.0` build `54`)

- **Branch:** `feature/aurora-ui-complete-redesign`, audit baseline `b1694550cc402a062a807e3b96ba489c1659802d` (`3.0.0` build `53`), continued in small related commits up to build `54`.
- **First real CI failure found and fixed:** the Full Verification run `47715648976` withheld the Verified IPA because the Debug unit test target did not compile (`ambiguous use of 'MapStyle'` between `MapKit.MapStyle` and the app type in `Tests/AuroraPanelAndWazeTests.swift`). The step reported `success` only because it carries `continue-on-error`. The test now qualifies the app type, so the Debug suite compiles and the quality gate can pass.
- **P0 Radar layer (`RadarLayerStore.swift`, `RadarEnforcement.swift`):** the single automatic retry no longer fires before a long `Retry-After` ends (it waits for the provider's real `nextAllowedRequestDate`), a rate limited or temporarily unavailable response is retried within a bounded budget, a covering batch is painted from the on-disk cache on a cold start, a failed refresh keeps the usable points and reports stale data, and the acquisition box is snapped onto a stable grid so a small pan reuses the cached request. A viewport across the anti-meridian reports reduced coverage honestly.
- **P0 Panel freeze (`InteractivePanel.swift`, `MapControls.swift`, `ExplorerView.swift`):** `PanelDrag.bounds` derived its range from the first and the last detent, so a short or landscape viewport with the descending detents `[220, 280, 192]` froze the panel half collapsed. The range now uses the extreme detents and `PanelHeight.detents(...)` guarantees an ascending sequence. The collapsed Home position reserved 220-310 pt of content and now keeps the handle plus one short contextual row (about 60 pt in total), with the full Home layout in the middle position.
- **Authorized search photos (`PlacePhotoProvider.swift`, `PlaceEnrichmentService.swift`, `SearchContents.swift`):** only a result with an exact OpenStreetMap identity may carry an image, the image comes from Wikimedia Commons with its author and license, one narrow lookup covers the whole visible window, the per-identity cache is shared with the place detail, a confirmed miss is cached briefly and a session budget bounds the lookups. The category artwork stays the base layer, so a missing image never shifts the row.
- **Fuel prices (`FuelPriceProvider.swift`, `FuelPriceViews.swift`):** the first authorised region is France through the documented government Records API. Every fuel kind keeps its own identity, price, unit, publication time and condition, a sold out fuel carries no price, a station is matched by a close position and a separating address, and an ambiguous match stays unknown. The device location is never sent.
- **Parking fees (`ParkingFeeState.swift`, `ParkingFeeService.swift`, `SearchContents.swift`):** the fee state is typed as free, paid, conditional or unknown and is only derived from an explicit source fee tag. The result list offers All, Free, Paid, Parking garages and Park and ride; the Free filter keeps confirmed facts only.
- **Tests:** `Tests/AuroraPanelAndWazeTests.swift` (panel detents, compact Home, drag to the compact minimum, landscape reachability, Waze handoff), `Tests/Build50RadarIntegrityTests.swift` (cache-first layer, rate limit retry, bounded retry budget, failed refresh, stable acquisition key, anti-meridian coverage), `Tests/Build50SearchIntegrityTests.swift` (exact identity only, bounded thumbnail window, downsampling), `Tests/FuelPriceTests.swift` and `Tests/ParkingFeeTests.swift`.
- **CI:** `Fast IPA Build` stays automatic on `feature/**` and `main` and stays labelled `UNVERIFIED - DEVICE TEST BUILD` with tests `NOT RUN`. The manual `Full Verification` runs on the same SHA with all suites enabled and an empty `test_filter`.
- **Open blockers:** the concrete transit trip geometry on the map, an authorised Waze alert feed, fuel prices beyond France, and the physical iPhone 14 checklist.

## Aurora UI — Build 53 P0 Panel Stability, Solid Walking Arrow & Waze Handoff (`3.0.0` build `53`)

- **Branch:** `feature/aurora-ui-complete-redesign` (branched from V7 build 52 `7bf6c4b6b91478430727ec39de1f01d7e9c7faa2`, leaving `feature/v7-radar-engine-public-transport` untouched).
- **P0 Continuous Panel (`InteractivePanel.swift`, `ExplorerView.swift`, `NavigationScreen.swift`):** Single-owner `@State` `PanelDragSession` replaces dual `@GestureState` commits, rebases scroll-to-panel takeover at the top edge without jump, commits exact released heights via non-animated `onDragCommit`, wires Light Search top-anchored settled inset, and exposes VoiceOver Expand/Collapse actions.
- **P0 Walking Solid Blue Line & Directional Arrow (`RouteOverlayManager.swift`, `NavigationMap.swift`, `NavigationScreen.swift`):** Walking routes and active transit walking legs render a continuous solid blue polyline with rounded caps/joins and the rotating directional arrow (`location.north.fill`) with stationary compass support.
- **P0 Waze Destination Handoff (`WazeHandoff.swift`):** Validated `https://waze.com/ul` builder wired into Place Detail, Driving Route Preview, Saved Places, and Active Driving drawer (preserving active Nova Maps guidance and disclosing single-destination handoff on multi-stop itineraries). Unauthorized Waze data scraping remains excluded.
- **Aurora Design System, Localization & Documentation:** Aligned light/dark palette with WCAG 2.1 `AuroraContrast` checks, added `NovaSkeletonRow` search loading placeholders and optional `AuroraQuickGuideView`, verified `1,459 / 1,459` EN/CS localization parity, added `Tests/AuroraPanelAndWazeTests.swift`, and published the unified Aurora documentation suite under [docs/design/aurora/](design/aurora/AURORA_PROGRESS.md).
- **Build 53 Fast IPA:** `7ee51ab113c7d93299c48621d298d3bc75463df0` passed arm64 Release compilation and IPA validation on `xcode-27`. Artifact ZIP digest `sha256:81be0666cea88c49ec82b10b3b8a4f670e898d254840879bf98df94a1c85396a` (`6,290,432` bytes). Status is `UNVERIFIED — DEVICE TEST BUILD` with automated tests `NOT RUN` in Fast IPA. [Fast IPA Run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710) · [SideStore Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710/artifacts/16015145169)
- **Pending Gates:** Manual `Full Verification` dispatch on `feature/aurora-ui-complete-redesign` (unit + UI + Release smoke, empty `test_filter`) and physical iPhone 14 checklist ([AURORA_TEST_PLAN.md](design/aurora/AURORA_TEST_PLAN.md)).

## V7 Final — Build 51 Transit, Search & Continuous Panels (`3.0.0` build `51`)

- Transit planning exposes leave-now, departure and arrive-by choices in both the editor and results. The date picker commits once through the existing routing session. Alternatives share a proportional time scale, use provider journey times and retain separate departures on identical geometry. Mode names, symbols and distinct colors accompany operator line colors. Departure boards have a mode filter backed by the already loaded data.
- Search shows diacritic-insensitive saved and recent matches as the user types, including offline. The waypoint editor uses the same local matcher. Coordinates offer a direct action and addresses have room to wrap.
- Explorer and navigation drawers retain any in-bounds release height. Standard presets remain available through the existing buttons, and the map uses the settled inset.
- Corrected the Debug fixture provider enum and map-layer close selectors identified by [build 50 Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/runs/47673714399). Build 51 simulator, package and physical iPhone 14 verification are tracked separately.
- **Build 51 package:** `5f89ff0eac63b9dc8158288c6ab7e011014b4821` passed the arm64 SideStore build and package validation. The downloaded IPA matches the release manifest SHA-256 `05e985090fd1355b7e5a35cda9b37a66ac72823b71be5ace2359c592288038d7`. Fast status is `UNVERIFIED — DEVICE TEST BUILD`, with tests `NOT RUN`. [SideStore Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47688822532/artifacts/16004775500)
- **Build 51 Full Verification:** Manually dispatched for the same SHA. GitHub Actions reached the Debug simulator suite after successful arm64 packaging. Simulator results and physical iPhone 14 acceptance are pending. [Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/runs/47688829370)

## V7 Final — Build 50 P0 Search/Radar Hardening, Performance & Features A/B (`3.0.0` build `50`)

- **Checkpoints 1–5 implemented** on `feature/v7-radar-engine-public-transport` (`c0ae753` → `88403e1` → `f8f16ea` → `bc95995` → build 50).
- **P0 Search (S1–S4):** Provider/POI/Low Data/locale/longitudeDelta cache key, POI-Off evaluated before cache (0 calls), strict `openDataOnly` (0 Apple fallback calls), single Explorer action ownership (`searchActionGeneration`) cancelling `PlaceSelectionCoordinator` & `PlaceDetailService`, sparse → sufficient Photon autocomplete cancellation, deterministic `PlaceSuggestion.id`, address-aware `selectSpecificMatch` (branch disambiguation), O(n) precomputed `PlaceResult.ranked`, and `Build50SearchIntegrityTests`.
- **P0 Radars (R1–R3):** `RadarLayerStore` bounded `RadarViewportSnapshot` state machine fixing A → B → A debounce/in-flight races, full-bounds `covers(_:)`, `.partial` coverage state, border marker filtering, honest `.busy`/`.deferred` + single bounded stationary cooldown auto-retry, `RadarRepository` LRU eviction, O(1) cached `visibleMarkers` preserving selected camera, `RadarMapComposer` canonical + 15 m dedup, 250 m distance-gated `NavigationScreen.configureRadar`, and `Build50RadarIntegrityTests`.
- **P0 Performance (P1–P2):** `NovaSignposts` (`OSSignposter`), `RouteOverlayManager.update` no-op short-circuit, `SearchMapMarkers` `LayoutCacheKey`, `AlongRouteSearchEngine` `(route.id, category)` LRU cache + progressive emission, and expanded `V7PerformanceAndStabilityTests`.
- **Features A & B + Section 6 UI/UX:** Pinned destinations in Search (`library.pinnedDestinations.v1`, max 4, offline, delete-cleaned), read-only **Coverage and sources** (`Pokrytí a zdroje`) disclosure in `FloatingLayersPanel`, official HTTPS **Open in Waze** deep link in `PlaceDetailView`, exact Section 6.13 EN/CS strings, `Build50FeaturesTests`, and lockstep `UITests` updates.
- **Local static verification:** EN/CS localization parity **1,386 / 1,386** keys, 0 duplicates, 0 diffs; `git diff --check` clean; Swift delimiter balance and `#if DEBUG` Release-isolation checks passed.
- **Initial CI candidate:** `173ceb5` failed the [arm64 SideStore compile](https://github.com/Brabal01/nova-maps-ios/actions/runs/47673268880) when the disabled-category diagnostic used an undefined search intent. The corrected diagnostic derives the intent from the existing parser and is covered for both local and visible-area searches. The initial candidate produced no installable artifact.
- **Corrected build 50 candidate:** `ee8662443c6adc3b7495510fd6f6e28ff7ea6f1b` passed arm64 Release compilation and packaging. The downloaded IPA matches the release manifest SHA-256 `5c95d2470494b287a0ab26959149084547e596ed0056789f82f53933363ae07a`. Fast status is `UNVERIFIED — DEVICE TEST BUILD`, with tests `NOT RUN`. [SideStore Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47673676102/artifacts/15998680027)
- **Corrected candidate Full Verification:** Arm64 packaging passed. The Debug suite hit an invalid provider case in the test fixtures, and one Release smoke journey could not find the renamed layer close action. The verified artifact was withheld. Physical iPhone 14 acceptance remains pending. [Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/runs/47673714399)
- **Automated XCTest / Full Verification & Physical iPhone 14:** `Fast IPA Build` triggers automatically on push (`UNVERIFIED — DEVICE TEST BUILD`, tests `NOT RUN`). Manual `Full Verification` (empty `test_filter`, unit + UI + Release smoke enabled, live probes off) and physical iPhone 14 acceptance remain required to promote to `NovaMaps-SideStore-Verified`.

## V7 Final — Build 49 Blue Night Redesign & Stabilization (`3.0.0` build `49`)

- **Checkpoints 1–7 implemented** on `feature/v7-radar-engine-public-transport` (`db68568` → `a5dd3db` → `89b2699` → `d71afd7` → `b4b0eda` → `c38f96a` → build 49).
- **P1 keyboard/search panel defect fixed:** Removed double keyboard inset in `ExplorerView` (single native keyboard safe area owner + constrained `ZStack` + `PanelHeight` editing height + zero-gap assertions and Czech dark synthetic-history test in `RedesignJourneyTests`).
- **Blue Night-Mode Redesign & Unified Controls:** Adopted `#0B1220` / `#121C2E` / `#1A263A` / `#78AFFF` (`#071A34` button text) dark-first palette and `#1D4ED8` light accent; unified all Explorer modals under `SheetCoordinator`; moved **My Location** to bottom-right above the dock, moved **2D/3D** into unified `FloatingLayersPanel` (44pt close target), made Compass contextual, removed duplicate Settings → Map layers entry and Home category strip.
- **Search, Planner, Guidance, Radar, Transit & Library:** Added `SearchFailureReason` (429/offline/unavailable) preserving user query, cancelled overlapping Photon suggestions, cleared stale mode routes immediately on `RoutePlanningSession.setMode`, added `GuidanceModeViews`, shared `TransitousRequestCoordinator` (TRANSIT-003), bounded foreground active-trip refresh (TRANSIT-002), unified `LibraryExperience` (Places/Routes/History), off-main `LocalLibrary.previewImportAsync` (DATA-002), `V7PerformanceAndStabilityTests`, and 3 uninterrupted E2E journeys (`V8EndToEndJourneyTests`).
- **Local static verification:** EN/CS localization parity **1,340 / 1,340** keys, 0 duplicates, 0 diffs; `git diff --check` clean.
- **Automated XCTest / Full Verification & Physical iPhone 14:** Manual `Full Verification` (empty `test_filter`, unit + UI + Release smoke enabled, live probes off) and physical iPhone 14 checklist remain required to promote from `UNVERIFIED — DEVICE TEST BUILD` to `Verified`. See [progress & walkthrough matrix](audit/NOVA_MAPS_OPENCODE_PROGRESS.md).

## V7 Final verification

- The [candidate unit run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47494092475) passed 433 unit tests with one skip at `72bd1cfbfdbb6273bf7870b48641a5d6000fa4f1`. All 32 baseline unit failures passed. [Individual regression results](V7_REGRESSION_RESOLUTION_REPORT.md)
- The [second unfiltered run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881) at `54f0e3cf87a6cfda454863433881b3aa1132cf4c` retested all 41 prior failures. Thirty-eight passed. Unit results were 434 passed and one intentional live Apple skip. Debug UI had 36 passed and three failed. SideStore Release Smoke passed both tests. There were zero recovered retries.
- The [build 47 simulator archive](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881/artifacts/15933019891) includes passed route-free radar and transit detail journeys, paired light/dark screens and a Czech large-type dock. Pass 2 identified three remaining UI test failures, modal map bleed-through and missing parked-car and warmed-up dark guidance captures. [Visual QA](design/V7_VISUAL_QA_REPORT.md)
- The [build 47 Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47519727316/artifacts/15932238905) compiled and passed arm64 package validation at `a7862cce532afe63deeed625b6ef7ec730be666d`. Both download hashes and the bundled license were checked locally. Fast verification status is `UNVERIFIED — DEVICE TEST BUILD`. [Package details](V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md)
- Build 48 at `70c385a552c7d14ba3636ce34570ceeea3917b50` changes the localized consent action, keyboard viewport accessibility, maneuver preview gesture surface and radar/transit modal backgrounds. The next unfiltered run is in progress. [Build 48 Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524047249)
- Keep physical iPhone 14 acceptance separate for fresh install, upgrade, safety, alerts, audio, scheduling, recovery and accessibility. [Device checklist](V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md#physical-iphone-14-acceptance)

## V7 (`3.0.0` build `46`) - Radar Engine 3.0, Public Transport Foundation & Premium UI/UX 3.0

- Branch `feature/v7-radar-engine-public-transport` from latest V6.9 `f4e86ee`; local V6.10 audit docs preserved at `e40793d`. Tracking: [V7](V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md), [Radar 3.0](RADAR_ENGINE_3_0.md), [Public Transport](PUBLIC_TRANSPORT_ARCHITECTURE.md).
- **Radar root cause:** the Overpass request never asked for standalone `node[highway=speed_camera]`. A live bounded Olomouc check returned 8 standalone cameras and 0 enforcement relations. The old map markers also required an active current-way navigation match, and Free Drive radar audio was inside the guided-progress branch.
- **Radar 3.0 implemented:** canonical repository, independent viewport layer, standalone and relation support, stable/clustered markers with details, direction-safe approach, pending/delivered audio lifecycle, Free Drive delivery, average-section continuity, topology-only prefetch and diagnostics.
- **Public transport implemented:** bounded `/api/v6/map/stops` layer, stop detail, scheduled vs predicted departure board, local favorites, unique stop identities, `/api/v6/plan` journey planning. Live vehicle positions are not provided by the authorised stable endpoints and are not fabricated.
- **Compile evidence:** final build 46 Fast IPA [47453014313](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313) **succeeded** at `0a42967`; artifact [15902997315](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313/artifacts/15902997315), `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN` in the Fast manifest.
- **Test evidence:** Targeted Full Verification passed `V7RadarEngineTests` (13), `V7TransitFoundationTests` (5) and `SpeedCameraTests` (10). A broader unit run executed 430 tests with 43 legacy failures outside radar/transit; UI tests executed with 8 failures. Release smoke, screenshots and physical iPhone 14 checks remain open.
- **Open:** transit build confirmation, Full Verification, screenshot/visual QA, Premium UI/UX 3.0 completion, remaining V6.10 audit repairs and physical iPhone 14 radar/audio/transit acceptance.

## V6.9 (`2.1.0` build `43`/`44`/`45`) - Background Navigation, Battery Intelligence, Long-Trip Stability

- Branch `feature/v6-9-background-navigation-battery-stability` from V6.8 at `188b9c2`. Tracking:
  [V6.9](V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md), Grill Me Round 1 and Round 2 closed.
- **Checkpoint 1 (build 43):** recovery v2 (canonical lifecycle, arrived/staying identity,
  transactional primary/previous slots with SHA-256 validation, 24 h driving / 12 h walking
  retention, unresolved writes never destroy a valid record, review-only restore), hard-constraint
  insertion rejection and override, final-schedule validation before user edits, validated-route
  reuse, departure-evidence auto-continue, explicit Stay override, parking clearance correction and
  background traffic suppression.
- **Tests added:** `V69LifecycleRecoveryTests`, `V69ResourcePolicyTests`, `V69LongSessionTests`;
  `NavigationEngineTests` updated for the new arrival policy with an explicit-Stay override case.
  Not executed yet.
- **Build 43 Fast IPA (verified compile/package):** [run 47361449170](https://github.com/Brabal01/nova-maps-ios/actions/runs/47361449170)
  **succeeded** at `501bbe7`; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47361449170/artifacts/15854647318),
  `5,039,073` bytes, ZIP digest
  `sha256:5d76fddfcc9c4e113d66e4ca7d5dbc79f4d394f5aa9b648df599b0c01c19f970`,
  `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Build 44 (intermediate packaging build):** [run 47363243398](https://github.com/Brabal01/nova-maps-ios/actions/runs/47363243398)
  **succeeded** at `79f80f7`, artifact `5,107,375` bytes, ZIP digest
  `sha256:df0a2b1d1eed2f0c07d60bce989a06d3fa3023c46febba9a17bd88da20019d4e`. It was superseded by
  build 45 so the final IPA includes the reliable-fix gate for service-area queries and preserves
  cached traffic rendering in Battery Saver.
- **Build 45 (final):** [run 47364402054](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054)
  **succeeded** at `83a87ee`; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054/artifacts/15854899102),
  `5,107,627` bytes, ZIP digest
  `sha256:8ebb2b5a5a5f80159c1e5085f00c582bc0da53637d388d97d08c80e5241c153f`, version `2.1.0` build
  `45`, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Build 45 Full Verification:** [run 47411880567](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567) failed at `44ba880`. The package passed validation. A shared UI test compilation error blocked every test and screenshot capture. [Diagnostic IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567/artifacts/15884222243) · [Verification record](V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md#9-build-45-full-verification-result).
- **Physical iPhone 14:** SideStore and LiveContainer acceptance remains pending.

## V6.8 (`2.0.0` build `42`) - Maneuver Preview Recovery, Smart Trip Planner & Premium Driving

- Branch `feature/v6-8-smart-trip-planner-premium-driving` from V6.7 at `8496eae`. Tracking:
  [V6.8](V6_8_SMART_TRIP_PLANNER_PREMIUM_DRIVING.md), Grill Me Round 1 and Round 2 closed.
- **Checkpoint 0 (compiled in build 38):** `.maneuverPreviewManual` ownership, multi-recognizer
  gesture tracking, no automatic camera reset after gesture completion, preserved preview zoom
  factor, `Vycentrovat pokyn`, monotonic preview generations, bounded snapshot/target cache,
  nearby/far/Reduce Motion transition policy, live diagnostics counters, and overlay-identity
  regression coverage.
- **Checkpoint 1 (compiled in build 38):** 10-position canonical itinerary with all-waypoint
  reorder, locks, visit durations, soft/hard time windows, arrive-by and DST math, verified hours
  snapshots, Valhalla/OSRM directed matrices, exact/constraint-aware optimization, Apple consent,
  full-route validation, comparison sheet, favorites/notes/duplicate and privacy-explicit sharing.
- **Checkpoint 2 (compiled in build 42):** active MapKit place selection and dropped pins, quick
  next/best insertion, destination replacement, remaining-itinerary schedule projection, reorder,
  skip/remove, stay/continue, completed/skipped history preservation, directed matrix insertion
  with a route-position fallback, and bounded remaining-trip optimization.
- **Checkpoint 3/4 (compiled in build 42):** parking suggestions with exact-identity OSM details,
  parked-car marker and walking return, trip summary with planned visit and arrival comparison,
  Minimal/Standard/Advanced density, advanced motorway context, Free Drive to navigation transition,
  recovery review, and separate unfinished-draft recovery.
- **Tests added:** `V68ManeuverPreviewRecoveryTests`, `V68ManeuverPreviewUITests`,
  `V68TripPlannerTests`, `V68InsertionPlannerTests`, `V68ActiveItineraryTests` and the
  `--ui-test-preview-68` debug fixture. None executed yet.
- **Build 42 Fast IPA:** [run 47350757509](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509)
  **succeeded** at `2872a1a`. Artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509/artifacts/15849478290),
  `4,906,149` bytes, ZIP digest
  `sha256:1298b71dfe9e29b211cb1a23d14a6ebb4879f8f1122e257d59ebec2b607eb846`,
  `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. IPA filename
  `NovaMaps-v2.0.0-SideStore.ipa`; the IPA SHA-256 is recorded in the artifact manifest.
- **Not verified:** XCTest, UI tests, Release Smoke, Full Verification and every physical iPhone 14
  journey. Compilation is not runtime acceptance.
- **Next:** targeted Full Verification and the physical iPhone 14 checklist. Recommended next
  milestone: V6.9 Background Navigation, Battery & Stability.

## V6.7 (`1.9.0` builds `36`/`37`) - Advanced Lane Guidance

- Branch `feature/v6-7-advanced-lane-guidance` from V6.6 at `08c14f3`. Tracking:
  [V6.7](V6_7_ADVANCED_LANE_GUIDANCE.md), Grill Me decisions closed.
- **Provider correction:** the public Valhalla `3.9.3` endpoint returns a native `lanes` array when
  `turn_lanes: true` is sent at the top level. `active` is preferred, `valid` recommended and
  `directions` alone is layout/compatibility. Availability remains route/deployment-dependent.
- **Checkpoint 1 (build 36, verified compile):** canonical evidence model, native Valhalla lanes,
  hardened OSRM decoder, direction-aware OSM parser, independent approach/departure resolver,
  removal of the incorrect current-road HUD fallback, RoadLabel/bare-numeric fixes, Full
  Verification targeted+Release Smoke composition. Fast IPA
  [47319967435](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435) succeeded at
  `ff3fa9f`; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435/artifacts/15833935227)
  (`4,102,673` bytes), `UNVERIFIED — DEVICE TEST BUILD`, tests `NOT RUN`.
- **Checkpoint 2 (build 37, verified compile):** contextual straight-through lanes, Czech/English
  lane voice and timing, highway signboards, regional road shields, consecutive-junction camera
  framing, label/toggle diagnostics and bounded next-two-maneuver prefetch. Fast IPA
  [47323615169](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169) succeeded at
  `5ce08f1`; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169/artifacts/15834787555)
  (`4,166,409` bytes), `UNVERIFIED — DEVICE TEST BUILD`, tests `NOT RUN`.
- **Tests:** `V67LaneGuidanceTests` plus existing V6.6/V6.5/V6.4 suites. No local Xcode; targeted
  Full Verification and physical iPhone 14 acceptance are required. Compilation is not runtime
  acceptance.
- **Limitations:** independent roundabout approach lanes are withheld until exit association is
  verified; turbo internal trajectories and OSM connectivity relations are not invented; Apple
  route geometry/step text is never associated with OSM topology.

## V6.6 (`1.8.0` builds `33`/`34`/`35`) - Search Recovery, Valhalla Intelligence & Global Road Intelligence 2.0

- Branch `feature/v6-6-search-valhalla-global-road-intelligence` from `c2bce97`. Tracking:
  [V6.6](V6_6_GLOBAL_ROAD_INTELLIGENCE_2_0.md), Grill Me decisions closed.
- **Checkpoint 1 (build 33, verified compile):** committed category action shared by every entry
  point; programmatic display text separated from user typing; generation-based stale autocomplete
  protection; adaptive local eligibility (`clamp(1.25 x visible radius, 10 km, 35 km)`) applied to
  list, markers, counts and camera; q-less Photon `include=osm.*` category retrieval; typed
  Valhalla street/ref/signpost metadata; approach/departure separation; honest unknown maneuver
  types; selected Valhalla preference preserved.
- **Build 33 Fast IPA:** [run 47306541936](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936)
  succeeded at `d4274b3` (4m 19s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936/artifacts/15826684339)
  (`3,991,449` bytes), `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Checkpoint 2 (build 34, verified compile):** typed road attributes/restrictions, advisory limit,
  surface/access/toll/layer/lanes/bridge/tunnel/dimensions, canonical road-sign model, give-way
  support, guided upcoming limits, critical-restriction HUD, verified CZ/SK/AT/DE/PL/HU official
  fee catalog, route toll hint, settings and diagnostics. No new network engine, no fabricated
  signs, no prices. Build 34 Fast IPA
  [47309236734](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734) succeeded at
  `7d31cb8`; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734/artifacts/15828123494)
  (`4,038,953` bytes), tests `NOT RUN`.
- **Build 35 final (verified compile):** direction-specific STOP/give-way relevance at shared
  junctions plus final documentation. Fast IPA
  [47310358810](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810) succeeded at
  `8b7e719`; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810/artifacts/15829860619)
  (`4,039,124` bytes), tests `NOT RUN`. This is the final V6.6 artifact.
- **Tests:** `V66SearchRecoveryTests`, `V66ValhallaMetadataTests`, `V66RoadIntelligenceTests`,
  `V66CategorySearchUITests`. No local Xcode; manual `Full Verification` required.
- **Provider limits:** Waze, Google Places, live Czech NDIC/ŘSD and mobile enforcement remain
  unavailable. Valhalla lane guidance remains unverified/disabled.
- **Physical iPhone 14:** build 33 installation and the V6.6 checklist pending.

## V6.5 (`1.7.0` builds `29`/`31`/`32`) - Navigation Engine 2.0, Radar Intelligence 2.0 & Road Alerts

- Branch `feature/v6-5-navigation-radar-waze-intelligence` from `0072e1b`. Tracking:
  [navigation](V6_5_NAVIGATION_ENGINE_2_0.md), [radar](RADAR_INTELLIGENCE_2_0.md),
  [Waze audit](WAZE_INTEGRATION.md).
- **Checkpoint 1 (build 29, verified compile):** GPS quality separation, plausible-progress guard,
  high-speed deviation confirmation, display-only dead reckoning, reroute pre-emption/latency,
  venue arrival. Fast IPA
  [47234112386](https://github.com/Brabal01/nova-maps-ios/actions/runs/47234112386) succeeded at
  `c675ebd`.
- **Checkpoint 2-3 (build 31, verified compile):** guided radar guard removed; graph-wide multi-way
  average sections; relation-id tracking across OSM ways; partial/long-gap honesty; adaptive
  warning distance with legacy fixed-mode migration; compact radar/average card; native category
  markers; Czech warning speech; heading wraparound; country policy diagnostics. Fast IPA
  [47236128279](https://github.com/Brabal01/nova-maps-ios/actions/runs/47236128279) succeeded at
  `167d5a3`.
- **Final build 32 (verified compile):** canonical `RoadAlert`/`RoadAlertProvider`/`RoadAlertStore`
  integrated with the OSM enforcement index; source-aware dedup/expiry; short category titles;
  final docs and iPhone 14 checklist. Fast IPA
  [47237098683](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683) succeeded at
  `67559a2`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683/artifacts/15788409277)
  (`3,954,315` bytes) is `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Provider limits:** Waze remains unavailable (no authorised keyless source; Vela PR #861 is
  closed and non-functional; Kite's bypass was audited only). Mobile enforcement has no live
  provider. Czech live incidents require an operator feed. OSM enforcement is static mapped data.
- **Tests:** `V65NavigationAccuracyTests`, updated `SpeedCameraTests`. No local Xcode. Fast IPA
  compiles/packages only; manual `Full Verification` is required.
- **Physical iPhone 14:** pending build 31/32 installation and the V6.5 checklist.

## V6.4.2 (`1.6.2` build `28`) - Map Search Experience 4.0, Roundabout Intelligence 3.0 & Navigation Polish

- Branch `feature/v6-4-2-map-search-navigation-intelligence` from `3bd213d`. See [V6.4.2 tracking](V6_4_2_MAP_SEARCH_NAVIGATION_INTELLIGENCE.md).
- **Scope:** automatic map-first search presentation, settled-panel-aware marker/label/camera geometry, temporary basemap-POI suppression, search lifetime/planner return, roundabout multilingual ordinal hardening + topology diagnostics/prefetch, Road Intelligence verification counters, exact-id opt-in Photon enrichment, holiday-aware hours, and native traffic regression checks.
- **Tests added:** `V642MapSearchNavigationTests`; UI journeys aligned with the compact search panel. **Executed:** none locally; manual `Full Verification` required.
- **Fast IPA build 28:** [run 47228314697](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697) **succeeded** at `e70cfd3`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697/artifacts/15784652418) (`3,868,626` bytes) is `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Provider limits:** Apple routes still cannot use OSM topology; unseen Apple ordinals remain unknown. Turbo/split rings may remain unknown rather than guessed. No live cross-provider route audit was run on this host.
- **Native rendering:** the removed custom route renderers remain absent; only standard `MKPolylineRenderer` is used.
- **Physical iPhone 14:** pending build 28 installation and the checklist in the tracking document.

## V6.4.1 (`1.6.1` build `24`) - Checkpoint 2 (build 22/23 compile fixes)

- Branch `feature/v6-4-1-crash-google-places-completion`. See [V6.4.1 tracking](V6_4_1_CRASH_GOOGLE_COMPLETION.md).
- **Scope:** complete Google metadata from the existing search response, public photo-gallery page, typed propagation into the detail sheet, provider status/diagnostics, duplicate-free authoritative batches, and native `MKPolylineRenderer` traffic bands.
- **Tests added:** `V641GooglePlacesCompletionTests`. **Executed:** on GitHub Actions only.
- **Not supported:** review text, rating distribution, owner responses, popular times, live busyness.
- **Fast IPA Build (`48aaf21`):** [run 47215582150](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150) **succeeded**. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150/artifacts/15779739758) (`3,759,442` bytes) is `UNVERIFIED - DEVICE TEST BUILD` with automated tests `NOT RUN`.
- **CI note:** a failed Fast IPA now writes its compiler `error:` lines into the run summary, so a compile failure is diagnosable without authenticated log access.

## V6.4.1 (`1.6.1` build `21`) - Checkpoint 1

- Branch `feature/v6-4-1-crash-google-places-completion`. See [V6.4.1 tracking](V6_4_1_CRASH_GOOGLE_COMPLETION.md).
- **Scope:** remove the custom driving/corridor renderers from the target and render every route through native `MKPolylineRenderer` casing + fill overlays, based on the physical breadcrumb trail ending at `route.renderer.create.driving`.
- **Tests added/updated:** `V641RoutingRendererRecoveryTests`, `TrafficRenderingEngineTests`, `GlobalTrafficAndRenderingV62Tests`, `V633CrashStabilityTests`, `V64RoutingRecoveryTests`. **Executed:** on GitHub Actions only.
- **Fast IPA Build:** [run 47208608961](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961) succeeded at `ae21e57`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961/artifacts/15775068828) (`3,655,808` bytes) is `UNVERIFIED - DEVICE TEST BUILD` with automated tests `NOT RUN`.
- **Unconfirmed:** no `.ips` report; device reproduction required.

## V6.4 (`1.6.0` build `20`) — Checkpoint 3

- Branch `feature/v6-4-routing-search-google-places`. See [V6.4 tracking](V6_4_ROUTING_SEARCH_GOOGLE.md).
- **Scope:** experimental clean-room Google Places provider (search, suggestions, nearby, place fields), provider selection and automatic Apple + Photon fallback, `PlaceSuggestionToken.google` instant selection, camera-authority diagnostics.
- **Tests added:** `V64GooglePlacesTests`. **Executed:** on GitHub Actions only.
- **Fast IPA Build:** [run 47196334215](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215) **succeeded** at `3f627d5`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215/artifacts/15769917920) (`3,664,938` bytes) is `UNVERIFIED — DEVICE TEST BUILD` with automated tests `NOT RUN`.
- **Known limitation:** Google autocomplete reuses the search endpoint; phone/photo/review-text metadata are not requested and stay absent.

## V6.4 (`1.6.0` build `19`) — Checkpoint 2

- Branch `feature/v6-4-routing-search-google-places`. See [V6.4 tracking](V6_4_ROUTING_SEARCH_GOOGLE.md).
- **Scope:** `MapCameraCoordinator` with explicit camera authority and generation invalidation; edge-padding pre-compensation so `maximumSpanMeters` bounds the rendered viewport; one-shot post-write verification; token-containment strong title matching for local relevance.
- **Tests added:** `V64CameraAndSearchRecoveryTests`. **Executed:** on GitHub Actions only.

## V6.4 (`1.6.0` build `18`) — Checkpoint 1

- Branch `feature/v6-4-routing-search-google-places` from `511c6f3`. See [V6.4 tracking: decisions, P0 trace, checkpoint log](V6_4_ROUTING_SEARCH_GOOGLE.md).
- **Scope:** P0 "tap Directions terminates the app" recovery — transparency-layer bounding in `SegmentedDrivingRouteRenderer`, `MKMapRect.world` clamping in `MapGeometrySafety.safeMapRect`, atomic place → planner transition (selection focus released, provider closures installed before `routes.open`, rapid double-tap guard, panel/tracking `onChange` fixes), and privacy-safe persistent `CrashBreadcrumbs` surfaced in Navigation diagnostics.
- **Tests added:** `V64RoutingRecoveryTests`, `V64DirectionsFlowUITests`. **Executed:** none locally (Windows host, no Xcode); required on GitHub Actions.
- **Fast IPA Build:** [run 47192291219](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219) **succeeded** at `01bf1c26b734278a2493d880372d8005166d2c12`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219/artifacts/15767604138) (`3,614,692` bytes) is `UNVERIFIED — DEVICE TEST BUILD` with automated tests `NOT RUN`.
- **Unconfirmed:** no iPhone 14 `.ips` report. Both crash vectors remain hypotheses until field reproduction or the report confirms them.
- **Not in this checkpoint:** search camera zoom-out, search relevance, Google Places (Checkpoints 2 and 3).

## V6.3.3 (`1.5.6` build `17`)

- Branch `feature/v6-3-3-stability-search-experience` from `7c48406`. See [V6.3.3 report, crash audit, and iPhone 14 acceptance](V6_3_3_STABILITY_SEARCH_EXPERIENCE.md).
- **Scope:** Complete P0/P1 crash, renderer, geometry, and Swift Concurrency hardening; Search Camera Engine 3.0 & Outlier Detection 2.0; Search Experience 3.0 (stable UUIDs, Smart Relevance Ranking 3.0, Hybrid Search 3.0 anti-flood, bounded LRU caches, off-main Photon JSON decode); Map Results 3.0 (viewport-aware selection, screen-space collision-aware labels, cluster zoom vs. same-building list, diff-based updates); Release & Search diagnostics; 3 new unit test suites (`V633CrashStabilityTests`, `V633SearchEngineAndCameraTests`, `V633MapRenderingAndMarkersTests`) + updated `ReleaseSmokeTests`.
- **Local checks:** 1:1 EN/CS localization parity (752/752 keys, 0 dupes, 0 diffs), Swift syntax/closure/brace audit, static crash-pattern audit, and Git whitespace checks verified on Windows.
- **Fast IPA Build:** [Run 47185765403](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403) compiled, packaged, and validated Release SideStore ARM64 at `4ff29ebcb37ec45286c343819d937fc5a6319694`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403/artifacts/15766070319) contains `NovaMaps-v1.5.6-SideStore.ipa` (3,602,029 bytes) and `release-manifest.json` (`UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`). Prior run [47183140495](https://github.com/Brabal01/nova-maps-ios/actions/runs/47183140495) (`5aba28e`) failed with exit 65 due to a nested `$0` inside an explicit-parameter closure in `SearchCameraController.swift:162`; resolved in `4ff29eb`.
- **Automated iOS tests & device acceptance:** Automated XCTests (`V633CrashStabilityTests`, `V633SearchEngineAndCameraTests`, `V633MapRenderingAndMarkersTests`) and `ReleaseSmokeTests` remain `NOT RUN` until manual Variant A `Full Verification` executes; physical iPhone 14 stability and Search 3.0 field verification remains pending.

## V6.3.2 (`1.5.5` build `16`)

- Branch `feature/v6-3-2-google-traffic-road-intelligence` from `e0bf3ad`. See [recovery checkpoints and iPhone 14 acceptance](V6_3_2_RECOVERY.md).
- **Local checks.** Swift syntax comparison, Czech/English localization parity, Git whitespace and build-script syntax checks passed on Windows. The iOS XCTest targets and simulator scenarios remain unrun.
- **Fast IPA Build.** [Run 47176312537](https://github.com/Brabal01/nova-maps-ios/actions/runs/47176312537) compiled and validated Release SideStore at `66c12662518e33e6b12225e3723c4b79bca9202b`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47176312537/artifacts/15761181523) contains `NovaMaps-v1.5.5-SideStore.ipa` and the manifest. Downloaded archive and IPA hashes matched their published values. IPA SHA-256 `b0e3a52c4d9c9014b79bf555ba731c9b479436c24c29455c8f34d5eedfc2d1a2`. Manifest status `UNVERIFIED — DEVICE TEST BUILD` and automated tests `NOT RUN`.
- **Device acceptance.** V6.3.2 iPhone 14 checks are pending. The owner reported V6.3.1 field issues. The exact previously installed artifact could not be established.

## V6.3.1 (`1.5.4` build `15`)

- Branch `feature/v6-3-1-google-places-navigation-polish` from `e61210e`.
- Implemented the roundabout, maneuver preview, route paint and panel changes described in [V6.3.1 implementation and acceptance](V6_3_1_GOOGLE_NAVIGATION_POLISH.md).
- **Local checks:** Swift parser comparison across 23 changed Swift files, seven roundabout/exit fixtures plus two lookalikes against the production expressions, shell syntax and whitespace checks passed.
- **Fast IPA Build:** Run [47168242550](https://github.com/Brabal01/nova-maps-ios/actions/runs/47168242550) compiled Release SideStore at `baad496ae73bc2d2177c6ecbd0e37db37656235b` and packaged and validated `NovaMaps-v1.5.4-SideStore.ipa`. SHA-256 `2b15c00b5a354d8e3fd343a6dce2f884ae3e0dcf48d963ac382f94ca21c05ad8`. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47168242550/artifacts/15756727405)
- **Automated iOS verification:** `NOT RUN`. Fast IPA compiled the app target only. The new XCTest cases and simulator UI behavior still need manual Full Verification. Physical iPhone 14 checks are pending for V6.3.1.
- **Provider availability:** Google Places is unavailable within the approved constraints. Apple, Photon/OSM and Hybrid search operate through the existing Search Experience 2.0 stack. [Google Places policy](GOOGLE_PLACES_INTEGRATION_POLICY.md)

## V6.3 Search Experience 2.0 & Navigation Experience (`1.5.3` build `14`, Fast IPA Build)

`feature/v6-3-search-experience-google-places` branches from V6.2 (`bf2e93c`). It splits CI into default automatic `Fast IPA Build` (`NovaMaps-SideStore-Fast`, `UNVERIFIED — DEVICE TEST BUILD`) and manual-only `Full Verification`, fixes the physical iPhone 14 hollow driving route bug (restoring solid `#007AFF` blue by default + V6.2 migration + continuous translucent fallback), eliminates navigation recenter lag with a single-animation coalescing camera state machine, adds an always-visible Apple-style compass with per-mode persisted orientation (`North Up` / `Heading Up` / `Course Up`), introduces an Apple-style blue location dot with real accuracy halo and smooth Core Location heading cone, delivers Pedestrian Map Matching 2.0 (GPS validity vs route matching separation, adaptive corridor, 17 replay tests), adds swipeable maneuver preview with map junction framing and smart auto-return, and implements Search Experience 2.0 (1-tap `PlaceSelectionCoordinator`, swipeable Compact Place Detail, prominent red pin + 13 global categories, true Apple+Photon Hybrid Search 2.0 fixing F-006/F-007/F-024, enhanced history, and provider/orientation settings). Real Google Places UI Kit integration is deferred to **V6.3.1** (Codex) per owner decision.

- **Local Windows checks:** Static enum-switch exhaustiveness check & 1:1 EN/CS localization parity verified. Follow-up build-recovery review: no local Swift/Xcode toolchain is available on Windows, so the authoritative compile signal remains CI.
- **GitHub Actions CI (`Fast IPA Build`):** Run [47159886674](https://github.com/Brabal01/nova-maps-ios/actions/runs/47159886674) on `72e5996` **succeeded** (Release SideStore compile + IPA packaging + `validate-ipa.py` + SHA-256; automated simulator tests `NOT RUN`). Artifact `NovaMaps-SideStore-Fast` (3.3 MB) published. Prior run [47156217351](https://github.com/Brabal01/nova-maps-ios/actions/runs/47156217351) on `79c09be` failed with exit 65 at `Sources/Search/OpenDataPlaceProvider.swift:231` (main-actor-isolated `photonLanguageCode()` called from `nonisolated` `buildRequestURL`); fixed by making the helper `nonisolated` (it only reads Sendable `Locale.current`).
- **Test-target status:** `Fast IPA Build` compiles only the app target, so the three V6.3 test suites are not compiled there. A targeted static review repaired invalid `RouteManeuver`/`RouteLeg`/`RouteAlternative` call sites (missing `notice:`, waypoints passed as `Date`, explicit `id:` rejected by the memberwise initializer); they still require a manual `Full Verification` run to be compiled and executed.
- **Physical iPhone 14 checks:** The owner tested the V6.3 Fast IPA on device and reported the roundabout icon, preview interaction, traffic and panel issues addressed in V6.3.1.

## V6.2 Global Traffic, Route Rendering & Navigation Experience (`1.5.2` build `13`, In Verification)

`feature/v6-2-global-traffic-route-rendering` branches from V6.1 (`46c66d3`) and resolves the V6.1 `ReleaseSmokeTests` `.search`-context return bug. It delivers the permanent Global-First architecture (`GlobalRegionEngine`), Global Traffic Provider infrastructure (`GlobalTrafficCoordinator`, `TrafficSegmentMatcher`, keyless German `AutobahnOpenTrafficProvider`, opt-in Keychain `TomTomTrafficProvider`), Integrated Traffic Rendering 2.0 + `HollowRouteCorridorRenderer` (F-002), continuous solid cyan (`#0EA5E9`) walking route, Navigation Camera 2.0 (70–80% arrow placement), street name extraction fix + contextual target street map label, Roundabout Intelligence (`RoundaboutIconView` with exit number inside ring, LHD/RHD, canonical voice), Advanced Lane Guidance (`OSMLaneParser` including straight-through multi-lane, `LaneGuidanceStripView` below instruction), active-driving/Free-Drive Road Objects (`RoadObjectsEngine`), F-008/F-012/F-013/F-014/F-015/F-016/F-022 fixes, 3 new unit test suites + 15-city Global Verification Matrix, and `V62VisualVerificationTests`. See [V6.2 report](V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md).

- **Local Windows checks:** Localization 1:1 EN/CS parity verified (0 duplicates, 0 diffs).
- **GitHub Actions CI (Xcode 27.2, Debug + Release `SideStore` smoke + IPA validation):** Triggered on push to `feature/v6-2-global-traffic-route-rendering`.
- **Physical iPhone 14 checks:** Pending SideStore / LiveContainer installation of `NovaMaps-v1.5.2-SideStore.ipa` and live driving/walking field verification.

## V6.1 Foundation & Release Safety (`1.5.1` build `12`, In Verification)

`feature/v6-1-foundation-release-safety` branches from V6 (`b5e82b2`). It implements Safe Persistence (`PersistenceGuard`, versioned `LocalLibrary` & `RouteLibrary`, partial recovery, 5-backup ring + protected quarantine, downgrade protection), Secure Transactional Import/Export (`LibraryImportExport`, 5 MB / 5,000 pins / 200 collections limits, preview sheet, Merge/Replace, backup restore), Temporary POI Enrichment Safety (`PlaceEnrichmentPolicy.isTemporarilySuspended = true`, `externalPlaceEnrichmentEnabled = false`), CI/CD reconstruction (`feature/**`, `pull_request`, `NovaMaps-ReleaseSmoke` under `SideStore`, `validate-ipa.py`, `analyze-test-results.py` flaky detection, `release-manifest.json` Verified vs UNVERIFIED gating), and 24 new unit regression tests (`PersistenceSafetyAndImportTests`, `POIDataSafetyTests`). See [V6.1 Foundation & Release Safety](V6_1_FOUNDATION_RELEASE_SAFETY.md).

- **Local Windows checks:** Localization 1:1 EN/CS parity verified (0 duplicates, 0 diffs).
- **GitHub Actions CI (Xcode 27.2, Debug + Release `SideStore` smoke + IPA validation):** Triggered on push to `feature/v6-1-foundation-release-safety`.
- **Physical iPhone 14 checks:** Pending SideStore / LiveContainer installation of `NovaMaps-v1.5.1-SideStore.ipa` and live upgrade persistence verification.

## V6 Integrated Traffic Rendering, Keyless Hybrid Search & Smart Saved Places (`1.5.0` build `11`, In Verification)

`feature/v6-google-places-smart-search-traffic` branches from V5.2 (`0ae8c5b`). It delivers the P0 Integrated Traffic Rendering Engine (`TrafficRenderingEngine`, `TrafficRouteSlicer`, `.trafficSegment`, `.selectedTrafficCorridor`, independent surrounding-road vs active-route traffic toggles), keyless hybrid search and enrichment (`HybridPlaceSearchProvider`, `PhotonPlaceSearchProvider`, `OpeningHoursParser`, `PlaceEnrichmentService` with strict `PlaceEntityMatcher` over OSM Overpass + Wikidata/Wikipedia + Wikimedia Commons attributed photos, zero paid APIs/keys/scraping), Place Details 2.0, backward-compatible Saved Places collections (custom colors/icons, map display, notes, JSON import/export), zoom-adaptive Smart POI markers, dedicated Traffic & Data Providers settings, V6 unit tests (`TrafficRenderingEngineTests`, `OpenDataSearchAndLibraryTests`), and `docs/V7_PUBLIC_TRANSPORT_READINESS.md`.

- **Local Windows checks:** Localization 1:1 EN/CS parity verified (0 duplicates, 0 diffs).
- **GitHub Actions CI (Xcode 27.2, iPhone 14 primary simulator):** Pending / triggered on push to `feature/v6-google-places-smart-search-traffic`.
- **Physical iPhone checks:** Pending SideStore / LiveContainer installation of `NovaMaps-v1.5.0-SideStore.ipa` and live field checks (integrated traffic corridor, hybrid search & OSM/Wikimedia enrichment, saved collections on map + JSON backup).

## V5.2 Route Rendering, Premium UI 2.0, Performance & Stability (`1.4.0` build `10`, In Verification)

`feature/v5-2-route-rendering-premium-ui-performance` branches from V5.1 (`1d5be07`). It fixes the P0 invisible-route bug (`RouteOverlayManager` synchronous registration before `map.addOverlays`), delivers Route Rendering Engine 2.0 with `RouteRenderDiagnostics` and regression/performance tests (`RouteRenderingAndPerformanceTests`), harmonizes Premium UI 2.0 across all screens (full-bleed Liquid Glass, interactive ETA map bubbles, floating Layers panel, rebuilt Saved Places, Place Detail, Route Carousel, adaptive Navigation HUD for classic notched iPhones & Dynamic Island, Nova Settings Dashboard), applies Performance Engine optimizations, and documents V6 Google Places readiness (`docs/V6_GOOGLE_PLACES_READINESS.md`).

- **Local Windows checks:** Localization parity verified (510 unique keys in both EN and CS, 0 duplicates, 0 diffs).
- **GitHub Actions CI (Xcode 27.2, iPhone 14 primary simulator):** Pending / triggered on push to `feature/v5-2-route-rendering-premium-ui-performance`.
- **Physical iPhone checks:** Pending SideStore / LiveContainer installation of `NovaMaps-v1.4.0-SideStore.ipa` and live driving/walking/cycling/transit verification (specifically confirming visible blue driving, dashed walking, emerald cycling, and colored transit route lines on device).

## V5.1

V5.1 candidate on `feature/v5-1-pure-ui-redesign`. See [the redesign review](V5_1_UI_REDESIGN.md) for baseline evidence, implementation and open device checks.

## V5 Routing, Navigation Engine & UI/UX Reconstruction (In Verification)

`feature/v5-ui-ux-overhaul` branches from verified V4.1 (`88f7e7f`). It delivers the complete routing reconstruction (`CompositeRoutingProvider`, `ValhallaRoutingProvider`, `OSRMRoutingProvider`, `TransitousRoutingProvider`, `RouteValidator`, `PolylineCodec`), navigation engine overhaul (directed map matching, `OffRouteState` machine, non-linear ETA, 4-stage adaptive cues, heading-aware rerouting, `TransitNavigationTracker`, `NavigationActivityState`), flicker-free map rendering, Apple Maps–inspired UI redesign, and 6-city deterministic replay tests.

- **Local Windows checks**: Live public schema probes succeeded against Valhalla, OSRM, and Transitous (confirmed precision-7 polyline and Prague PID real-time data). Localization parity and Swift syntax checks passed locally.
- **GitHub Actions CI (Xcode 27.2)**: Pending / triggered on push to `feature/v5-ui-ux-overhaul`.
- **Physical iPhone checks**: Pending SideStore IPA installation and live driving/walking/cycling/transit testing (see [TEST_PLAN.md](TEST_PLAN.md) and [KNOWN_ISSUES.md](KNOWN_ISSUES.md)).

## V4.1 Navigation Accuracy and Reliability

`feature/v4-1-navigation-accuracy` starts from the V4 branch at `d69440e58f4555a36174624d5f273d550cb804c0`. [Draft PR #6](https://github.com/Brabal01/nova-maps-ios/pull/6) targets V4. The owner reported misleading icons, misplaced guidance and decimal distances after a physical V4 drive. The [guidance audit](V4_1_NAVIGATION_ACCURACY.md) documents the generic V4 icon, step anchoring and early passage defects. The original source of the reported incorrect text still needs drive-specific evidence.

V4.1 shares one typed maneuver between progress, icon and voice, preserves the Apple route, formats navigation values centrally and adds voluntary technical diagnostics. Route-linked signals, stops, crossings, lanes and destinations remain pending under the [source decision](DATA_LICENSING.md). The [50-point assessment](V4_1_SCOPE_REVIEW.md) contains 9 implemented, 32 partial, 8 blocked and 1 deferred requirement. See the [alternative provider options](ROUTING_ALTERNATIVES.md).

The initial live probe received eight Apple routes in Olomouc and placed all 45 nonblank steps. Thirteen had conflicting evidence and used neutral graphics with automatic speech suppressed. The [second study](https://github.com/Brabal01/nova-maps-ios/actions/runs/46859804174) returned nine routes. One Wittgensteinova approach confirmed a roundabout. The other provided roundabout text with insufficient geometry. It also exposed a remaining action-location error. Ordinary English turn text aligned with 22 of 22 end boundaries and 11 of 22 start boundaries. Build 8 uses both boundaries.

[Build run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46871343453) compiled commit [`4e3c67af2f490d12e4d8d3a0bbb0b649e554ba1a`](https://github.com/Brabal01/nova-maps-ios/commit/4e3c67af2f490d12e4d8d3a0bbb0b649e554ba1a) using Xcode 27.2. All 72 deterministic unit tests and 17 primary UI scenarios passed. The previously stalled navigation settings scenario passed. The extra compact iPhone 17e check passed. The runner reached its time limit during the additional iPhone 18 Pro Max check. GitHub's file-hash guard timed out during screenshot export. The exact-run result bundle contains 34 recoverable original screenshots including the labeled V4.1 left and right turn frames. The optional Overpass request timed out. [Build and screenshot diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46871343453/artifacts/15602620554)

The [separate live run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46878371321) used the same commit, received all ten Olomouc routes and anchored all 34 nonblank steps. The selected location agreed with the independent chord test for all 18 explicit left/right instructions. It confirmed an ordinary right turn, a left turn at the signalized Schweitzerova–Velkomoravská intersection and a Wittgensteinova roundabout approach. The second roundabout approach used neutral graphics. Three conflicting steps used the neutral fallback with automatic speech suppressed. The straight-through route crossed the named intersection and returned an arrival step. The reported fork and highway exit types remain unconfirmed in this sample. [Live diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46878371321/artifacts/15601563486)

Both device configurations compiled for arm64. The downloaded unsigned SideStore IPA has one iPhoneOS app, minimum iOS 18.0, bundle `cz.novamaps.ios`, version 1.3.1 build 8, Czech and English resources and no Debug fixture entry points. The downloaded SHA-256 matches `e2b827666843b9df074fdd90de59d19f65a1865559e85db1b6b4e233053f0f84`. [SideStore IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/46871343453/artifacts/15598468373)

Physical installation and V4.1 driving checks, including Czech voice audibility, GPS behavior, Bluetooth and background audio, remain pending. The [field plan](V4_1_NAVIGATION_ACCURACY.md#practical-verification) provides the targeted checks.

## V4 Road Intelligence checkpoint

`feature/v4-road-intelligence` continues V3.2 from `f3d2e3f94b9f09bc4a2e9502faac4ff4fad7b42a`. The target is Nova Maps 1.3.0 build 6. The checkpoint adds optional independent OSM driving context, numeric speed limits, overspeed warnings, Free Drive limit previews, and scoped mapped camera and average-speed features. Apple remains responsible for maps, itinerary calculations and turn-by-turn guidance.

The [implementation matrix](V4_CHECKPOINT.md), [road data notes](ROAD_INTELLIGENCE.md) and [licensing decisions](DATA_LICENSING.md) identify current and deferred capabilities. The first Olomouc smoke test returned 2,196 OSM ways, 57 restrictions and 1,154 numeric speed limits. Subsequent public provider samples timed out or returned HTTP 502, including the independent optional request in the earlier CI run. Live matched camera coverage remains unverified.

[Verification run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46832032729) built commit [`f3be64bd35c0e22e0b3f1253c3c1286ec965cab7`](https://github.com/Brabal01/nova-maps-ios/commit/f3be64bd35c0e22e0b3f1253c3c1286ec965cab7) with Xcode 27.2. All 62 unit tests and 16 UI tests passed, with additional explorer checks on iPhone 17e and iPhone 18 Pro Max. CI compiled both unsigned device configurations and exported 34 original simulator captures, including seven new V4 captures. [Diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46832032729/artifacts/15580863284) · [Simulator captures](https://github.com/Brabal01/nova-maps-ios/actions/runs/46832032729/artifacts/15581531884)

The downloaded SideStore IPA has one unsigned iPhoneOS arm64 app, minimum iOS 18.0, bundle identifier `cz.novamaps.ios`, version 1.3.0 build 6, Czech and English resources, location and audio background modes, a privacy manifest and no Debug entry points. The downloaded SHA-256 matches `21f5c4bea0eed11e0218350d330717878a25d9f262eeb7d9f444d4ddda910dbe`. Physical installation and driving checks remain pending. [SideStore IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/46832032729/artifacts/15581676307) · [Draft PR #5](https://github.com/Brabal01/nova-maps-ios/pull/5)

## V3.2 Map search and guidance interface

Nova Maps 1.2.2 build 5 is on [feature/v3-2-apple-ui](https://github.com/Brabal01/nova-maps-ios/tree/feature/v3-2-apple-ui). [Draft PR #4](https://github.com/Brabal01/nova-maps-ios/pull/4) targets the V3.1 branch from PR #3.

V3.2 adds automatic search camera fitting, a compact result sheet, shared map and list selection, a viewport-based area action, category artwork from SF Symbols, shorter postal addresses, revised guidance and a larger speed readout. Closing a place detail restores the previous search viewport. [Visual direction](V3_2_VISUAL_DIRECTION.md) · [Design system](DESIGN_SYSTEM.md) · [Interface flow](UI_NAVIGATION_FLOW.md) · [UI audit](UI_UX_AUDIT.md)

### V3.2 verification

GitHub Actions built commit [`6c315d1a22ae04f41dbd2294d5064d61c632950b`](https://github.com/Brabal01/nova-maps-ios/commit/6c315d1a22ae04f41dbd2294d5064d61c632950b) with Xcode 27.2. All 45 unit tests and 13 UI tests passed on iPhone 17 with iOS 27.2. The explorer layout test also passed on iPhone 17e and iPhone 18 Pro Max. The live MapKit query `Restaurace` in Olomouc returned real places and visible annotations. A separate labeled fixture ran from the search through pin selection, place detail, an alternate route and Start with simulated guidance. [CI run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46815638759) · [Diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46815638759/artifacts/15572539695)

CI exported 27 simulator frames covering the three sizes, portrait and landscape, light and dark exploration, the search and route journeys, guidance, Free Drive, measurement and settings. The final visual review confirmed category-colored restaurant clusters, a settled compact results panel and a separate area refresh action. [Screenshots](https://github.com/Brabal01/nova-maps-ios/actions/runs/46815638759/artifacts/15572784203)

Both unsigned device configurations built successfully. The SideStore IPA has one app payload, an executable iPhoneOS arm64 Mach-O, minimum iOS 18.0, bundle ID `cz.novamaps.ios`, version 1.2.2 build 5, Czech and English localizations, a privacy manifest, location and audio background modes, and localized When In Use prompts. It has no embedded signature or profile and excludes Debug fixture entry points. The downloaded IPA matches the CI SHA-256 `876be645b70112c24b6c6d9dbc8cb98317a7d9d0e09c114610324fb81d762629`. [SideStore IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/46815638759/artifacts/15572199824)

The physical SideStore installation, iOS 18 material fallback, device accessibility, real navigation with GPS and background audio, and energy profiling are pending. Apple data coverage and map tile loading depend on service availability and location. The Free Drive capture uses the simulator position and shows unavailable speed. V4 camera alerts are documented in the roadmap. [Device acceptance](../TESTING.md#v32-acceptance) · [Roadmap](../ROADMAP.md)

## V3.1 Map-first interface

Nova Maps 1.2.1 build 4 is on [feature/v3-ui-ux-redesign](https://github.com/Brabal01/nova-maps-ios/tree/feature/v3-ui-ux-redesign). [Draft PR #3](https://github.com/Brabal01/nova-maps-ios/pull/3) targets the V3 branch from PR #2. V2 and V3 are both included in the branch ancestry.

The redesign adds the compact map dock, in-place search and details, map-linked results, viewport-aware camera, dedicated route preview, separated measurement, context-specific guidance and Free Drive surfaces, and grouped settings. It retains the existing Apple provider and guidance algorithms. See [UI audit](UI_UX_AUDIT.md), [design system](DESIGN_SYSTEM.md) and [UI flow](UI_NAVIGATION_FLOW.md).

### V3.1 verification

GitHub Actions built commit [`87021763198d05a493e056fedd1d49ccd8777dcf`](https://github.com/Brabal01/nova-maps-ios/commit/87021763198d05a493e056fedd1d49ccd8777dcf) with Xcode 27.2. All 41 unit tests and ten UI tests passed on iPhone 17. The explorer layout test also passed on iPhone 17e and iPhone 18 Pro Max. CI exported 20 actual simulator captures including driving and walking simulations, fixture routes and places, Free Drive, dark appearance and landscape. The unsigned SideStore and Full configurations both built successfully. [CI run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46774268180) · [Screenshots](https://github.com/Brabal01/nova-maps-ios/actions/runs/46774268180/artifacts/15554708739) · [Diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46774268180/artifacts/15554182329)

The downloaded `NovaMaps-v1.2.1-SideStore.ipa` has the expected single app payload, executable iPhoneOS arm64 Mach-O, minimum iOS 18.0, bundle ID `cz.novamaps.ios`, version 1.2.1 build 4, localizations and privacy manifest. It is unsigned and has no embedded profile. It includes the location and audio background modes, localized When In Use prompts and no Debug fixture entry points. SHA-256 matches CI and is `262aeaae11da0855f1b6661aaf3befb1a2ae44fbd23465656469da0fc361a9de`. [IPA artifact](https://github.com/Brabal01/nova-maps-ios/actions/runs/46774268180/artifacts/15554713724)

Live provider coverage, the iOS 18 material fallback, physical accessibility settings, a SideStore update and on-device guidance remain in the physical test plan. The Free Drive capture uses the simulator position and shows unavailable speed for that feed. Camera alerts for driving and Free Drive are future V4 work. [Roadmap](../ROADMAP.md)

## V3 Apple Navigation Engine

Nova Maps 1.2.0 build 3 is on [feature/v3-navigation](https://github.com/Brabal01/nova-maps-ios/tree/feature/v3-navigation). [Draft PR #2](https://github.com/Brabal01/nova-maps-ios/pull/2) targets `feature/v2-route-planning`. [Draft PR #1](https://github.com/Brabal01/nova-maps-ios/pull/1) targets `main`, which carries V1.

V3 adds active Apple-based driving and walking guidance, Free Drive and an isolated Debug fixture. The app supplies its own route matching, progress, deviation confirmation, camera and speech. See the [engine](NAVIGATION_ENGINE.md), [matching](MAP_MATCHING.md), [simulation](NAVIGATION_SIMULATION.md), and [API capabilities](API_CAPABILITIES.md) for boundaries.

### V3 feature status

The following 21 groups map the V3 brief to implementation and device verification status.

| # | Capability | Status |
| --- | --- | --- |
| 1 | Guided driving start and end | Implemented from the V2 route selection. Confirms GPS and route freshness, and can explicitly replan from the current fix |
| 2 | Guided walking | Apple walking routes, walking thresholds, compass, voice and stops. Physical validation pending |
| 3 | Location quality and GPS loss | Profiles for accuracy and age, outlier filtering, true fix age and loss warning. Hardware validation pending |
| 4 | Indexed route matching | Route geometry, heading, continuity and a fallback for unreliable results. Parallel and multi-level roads can remain ambiguous |
| 5 | Marker, stable heading and speed | Presentation-only lead and interpolation, stationary heading hold and km/h or mph. Hardware validation pending |
| 6 | Progress, maneuvers and road naming | Apple step text, current/next distance and guidance. A generic maneuver symbol is used. Current-road identity is hidden because verified data is unavailable |
| 7 | Off-route confirmation | Accuracy, heading, speed, distance, duration and hysteresis |
| 8 | Opposite direction on the planned route | Requires opposing heading and decreasing progress. Legal direction requires road-network data |
| 9 | Automatic rerouting | Ordered remaining itinerary, cancellation guards, cooldown, backoff and manual retry. Real Apple route replacement still needs a device run |
| 10 | Navigation panels and scoped overlays | Current/next guidance, time, distance, stops, travel lines, traffic and outcome states |
| 11 | Navigation camera and overview | 2D/3D, zoom, gesture pause, return delay and route overview |
| 12 | Day and night | System, light, dark and the existing local schedule |
| 13 | Time and distance estimates | Geometry-adjusted provider durations and distances, waypoint timing, arrivals and stale estimate indication |
| 14 | Faster-route offers | Comparable Apple results, time/distance deltas, toll facts and explicit consent. Qualifying live results depend on coverage |
| 15 | Waypoints | Confirmed stop, automatic or manual continuation, skip, and preservation of remaining stops |
| 16 | En-route insertion | Fuel, restaurant, parking, general search and favorites. Route changes after successful calculation |
| 17 | Parking suggestions | Optional nearby Apple POIs, distance from destination, parking as a stop or driving destination, and follow-on walk. Capacity, price and hours unavailable |
| 18 | Voice, audio ducking and settings | Czech/English/system voice, modes, repeat, pause and local settings. Physical voices, players, calls and Bluetooth pending |
| 19 | Background guidance and recovery | Configured location/audio modes with When In Use. Recovery requires consent and a new route. Lock-screen operation and the V3 SideStore installation pending |
| 20 | Free Drive | Foreground position, GPS speed, traffic and camera with no route request. Current-road identity remains hidden |
| 21 | Isolated simulation and diagnostics | Debug-only fixture, playback controls and source isolation. Release excludes the fixture |

## Previous capabilities retained

V1 provides map styles, traffic, 2D/3D, location and heading, Apple search and nearby places, native place cards, Look Around, saved places, coordinates, distance measurement, Czech and English, appearance and units. V2 adds Apple driving and walking routes, iOS 26+ cycling planning where covered, up to five intermediate stops, Apple alternatives, planned departure/arrival and avoidance, route and step previews, along-route fuel/food/parking, itinerary library/history, sharing and Apple Maps handoff. Provider route outputs stay in memory and location references remain symbolic.

V2 CI passed nineteen unit tests and two UI scenarios, with a simulator launch retry in the explorer test, and built unsigned SideStore and Full configurations. V1 CI passed eight unit tests and one UI smoke test plus both unsigned device builds. [V2 run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46720836092) · [V1 run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46713588149)

## V3 verification

GitHub Actions built commit [`7be93b027a6030b0469e5980c14e7027b47900aa`](https://github.com/Brabal01/nova-maps-ios/commit/7be93b027a6030b0469e5980c14e7027b47900aa) with Xcode 27.2. All 37 unit tests (19 existing and 18 V3) and three UI smoke scenarios passed on the iPhone simulator. The SideStore and Full unsigned device configurations built successfully. The V2 SwiftUI binding warnings did not recur. Xcode still reports an App Intents metadata skip because the app has no App Intents dependency. [CI run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46764610622) · [Diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46764610622/artifacts/15550161035)

The downloaded `NovaMaps-v1.2.0-SideStore.ipa` has one app payload, an executable iPhoneOS arm64 Mach-O, minimum iOS 18.0, bundle ID `cz.novamaps.ios`, version 1.2.0 build 3, English and Czech resources and a privacy manifest. It has no embedded signature or profile. Background modes are `location` and `audio`. The app has localized When In Use location prompts and no Always authorization request. This Release build excludes the Debug simulation entry. The delivered SHA-256 matches CI and is `7742095fdcde28a0669182e50f68e0f45efcdf6b017e6dc8b3a1ec2a1b6719b4`. [IPA artifact](https://github.com/Brabal01/nova-maps-ios/actions/runs/46764610622/artifacts/15549976170)

## Device verification and future work

Physical installation and coverage remain pending. Active guidance still requires real GPS and deviation tests, locked-screen and background delivery, Czech voice quality, Spotify and other audio, phone calls, Bluetooth, energy profiling and SideStore refresh. The guided V2 selection, stop edit and recovery flows have deterministic session checks. Guidance UI tests use Debug simulation for the panel, camera, voice settings and teardown. Follow the hardware checklist for live flows. See [TESTING.md](../TESTING.md) and [BUILD.md](../BUILD.md).

Structured maneuver directions, current-road names, speed limits, lanes, signs and legal-direction data require a verified source. Advanced parking, active cycling, transit, offline regions and optional location history remain in the [roadmap](../ROADMAP.md).
