# Nova Maps - Cross-AI Handover

## Aurora UI Redesign (`3.0.0` build `54`)

- **Branch:** `feature/aurora-ui-complete-redesign`, audit baseline `b1694550cc402a062a807e3b96ba489c1659802d` (build `53`), continued in small related commits up to build `54`. The V7 branch history is preserved untouched and the local uncommitted audit references stay untracked.
- **The first real CI failure was found and fixed.** The Full Verification run `47715648976` withheld the Verified IPA because the Debug unit test target did not compile: `Tests/AuroraPanelAndWazeTests.swift` used a bare `MapStyle` that is ambiguous between `MapKit.MapStyle` and the app type. The step looked green only because it carries `continue-on-error`. The test now qualifies the app type.
- **Implemented in build 54:**
  - **Radar layer (`Sources/RoadIntelligence/RadarLayerStore.swift`, `RadarEnforcement.swift`):** the automatic retry waits for the provider's real `nextAllowedRequestDate` and the budget is bounded and renewable, a rate limited or temporarily unavailable response is retried, a covering batch is painted from the on-disk cache on a cold start, a failed refresh keeps the usable points and reports stale data, the acquisition box is snapped onto a stable 0.01 degree grid so a small pan reuses the cached request, and an anti-meridian viewport reports reduced coverage honestly.
  - **Panel freeze (`Sources/Design/InteractivePanel.swift`, `MapControls.swift`, `ExplorerView.swift`):** `PanelDrag.bounds` used the first and the last detent, so the descending detents `[220, 280, 192]` of a short or landscape viewport froze the panel. The range now uses the extreme detents and `PanelHeight.detents(...)` guarantees an ascending sequence. The collapsed Home position keeps the handle plus one short contextual row (about 60 pt in total) and the full Home layout stays in the middle position.
  - **Authorized search photos (`Sources/Search/PlacePhotoProvider.swift`, `PlaceEnrichmentService.swift`, `Sources/Design/SearchContents.swift`):** only an exact OpenStreetMap identity may carry an image, the image comes from Wikimedia Commons with its author and license, one narrow lookup covers the visible window, the per-identity cache is shared with the place detail, a confirmed miss is cached briefly, and the category artwork stays the base layer so a missing image never shifts the row.
  - **Fuel prices (`Sources/Search/FuelPriceProvider.swift`, `Sources/Design/FuelPriceViews.swift`):** the first authorised region is France through the documented government Records API. Every fuel kind keeps its own identity, price, unit, publication time and condition, a sold out fuel carries no price, a station is matched by a close position and a separating address, an ambiguous match stays unknown, and the device location is never sent.
  - **Parking fees (`Sources/Search/ParkingFeeState.swift`, `ParkingFeeService.swift`, `Sources/Design/SearchContents.swift`):** the fee state is typed as free, paid, conditional or unknown from an explicit source tag, a conditional tariff overrides a free tag, a charge makes a place paid even when the amount is unknown, and the result list offers All, Free, Paid, Parking garages and Park and ride.
- **Tests:** `Tests/AuroraPanelAndWazeTests.swift`, `Tests/Build50RadarIntegrityTests.swift`, `Tests/Build50SearchIntegrityTests.swift`, `Tests/FuelPriceTests.swift` and `Tests/ParkingFeeTests.swift` cover the changed behaviour.
- **CI:** `Fast IPA Build` stays automatic on `feature/**` and `main` and stays labeled `UNVERIFIED - DEVICE TEST BUILD` with tests `NOT RUN`. `Full Verification` is manual `workflow_dispatch` only and is the sole workflow that may publish `NovaMaps-SideStore-Verified`.
- **Next step:** run the manual `Full Verification` on the build 54 SHA with all suites enabled and an empty `test_filter`, then execute the physical iPhone 14 checklist in [AURORA_TEST_PLAN.md](docs/design/aurora/AURORA_TEST_PLAN.md).
- **Still open:** the concrete transit trip geometry on the map, an authorised Waze alert feed, fuel prices beyond France, and the physical device checklist. See [AURORA_PROGRESS.md](docs/design/aurora/AURORA_PROGRESS.md).

- **Branch:** `feature/aurora-ui-complete-redesign`, branched from V7 baseline `feature/v7-radar-engine-public-transport` (`7bf6c4b6b91478430727ec39de1f01d7e9c7faa2`, build `52`). V7 branch history is preserved untouched.
- **Aurora documentation suite (single source of truth):** [Design System](docs/design/aurora/AURORA_DESIGN_SYSTEM.md) · [UI Specification](docs/design/aurora/AURORA_UI_SPECIFICATION.md) · [80-Screen Catalog](docs/design/aurora/AURORA_SCREEN_CATALOG.md) · [Implementation Plan](docs/design/aurora/AURORA_IMPLEMENTATION_PLAN.md) · [Acceptance Criteria](docs/design/aurora/AURORA_ACCEPTANCE_CRITERIA.md) · [Test Plan](docs/design/aurora/AURORA_TEST_PLAN.md) · [Progress Log](docs/design/aurora/AURORA_PROGRESS.md).
- **Implemented in build 53 (`ed02f67` → `9fbd416` → `7ee51ab`):**
  - **P0 Continuous Panel (`InteractivePanel.swift`, `ExplorerView.swift`, `NavigationScreen.swift`, `MapControls.swift`):** Replaced dual `@GestureState` release logic with single-owner `@State` `PanelDragSession`, scroll-to-panel origin rebase (`scrollOffsetY <= 1`) with `.scrollDisabled` while dragging, non-animated `onDragCommit` preserving exact resting heights across bottom/top anchors and ETA drawer, settled top inset for Light Search (R10), `NovaSignposts.panel`, and VoiceOver Expand/Collapse actions.
  - **P0 Walking Solid Line & Directional Arrow (`RouteOverlayManager.swift`, `NavigationMap.swift`, `NavigationScreen.swift`):** Restored continuous solid blue polyline (zero dashes, rounded caps/joins) and rotating standard directional arrow (`location.north.fill`) with stationary pedestrian compass bearing for both walking navigation and active transit walking legs.
  - **P0 Waze Destination Handoff (`Sources/Routing/WazeHandoff.swift`):** Extracted validated shared `https://waze.com/ul` builder (POSIX decimal dot, coordinate bounds, static `utm_source`, multi-stop disclosure, zero user location/geometry transmission) wired into Place Detail, Driving Route Preview, Saved Places, and Active Driving drawer without interrupting active Nova Maps guidance. In-app Waze live data remains honestly blocked pending partner authorization.
  - **Aurora M1/M9/M10 Polish:** Aligned `NovaPalette` tokens with `AuroraContrast` WCAG 2.1 checker, added fixed-height `NovaSkeletonRow` search placeholders, added non-blocking `AuroraQuickGuideView` in Settings, bumped build to `3.0.0 (53)`, and verified `1,459 / 1,459` EN/CS localization parity.
- **Fast IPA Build (verified arm64 compile/package):** [Run 47713919710](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710) **succeeded** at `7ee51ab113c7d93299c48621d298d3bc75463df0`; artifact [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710/artifacts/16015145169) (`6,290,432` bytes, ZIP digest `sha256:81be0666cea88c49ec82b10b3b8a4f670e898d254840879bf98df94a1c85396a`), labeled `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN` in Fast IPA.
- **Next step:** Manually dispatch `Full Verification` on `feature/aurora-ui-complete-redesign` (unit + UI + Release smoke, empty `test_filter`) to run `AuroraPanelAndWazeTests` and full suites, then execute the physical iPhone 14 checklist in [AURORA_TEST_PLAN.md](docs/design/aurora/AURORA_TEST_PLAN.md).

## V7 Final checkpoint (`3.0.0` build `48`)

- Implementation checkpoint `72bd1cfbfdbb6273bf7870b48641a5d6000fa4f1` on `feature/v7-radar-engine-public-transport`. Contains transactional route edits, lifecycle recovery, driving-only OSRM, independent radar map consent and warning categories, adaptive teal surfaces, and Transitous trip details, served lines and journey filters.
- Historical Debug run reconciled to **32 unit failures and nine UI failures**. The first [candidate Xcode run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47494092475) passed 433 unit tests with one skip and zero failures, including all 32 earlier unit failures. See the [41-test inventory](docs/V7_REGRESSION_RESOLUTION_REPORT.md).
- The [build 47 unfiltered result](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881) at `54f0e3cf87a6cfda454863433881b3aa1132cf4c` passed 38 of the original 41 failures and both Release Smoke cases. It exported the [second visual pass](docs/design/V7_VISUAL_QA_REPORT.md). The [build 48 rerun](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524047249) checks the three remaining UI regressions and subsequent corrections.
- The owner approved [MIT](LICENSE) for original code and documentation with the [third-party notices](THIRD_PARTY_NOTICES.md). The [Transitous eligibility review](docs/V7_LICENSE_AND_TRANSIT_ELIGIBILITY.md) records the light live prototype, identifiable headers, attribution and deployment conditions.
- The [build 48 Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524038222/artifacts/15934072050) compiled and passed package validation at `70c385a552c7d14ba3636ce34570ceeea3917b50`. Its manifest identifies an unverified device test build. [Download hashes and device checklist](docs/V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md)

## V7 (`3.0.0` build `46`) - Radar Engine 3.0, Public Transport Foundation & Premium UI/UX 3.0

- **Branch:** `feature/v7-radar-engine-public-transport`, branched from the latest remote V6.9 head `f4e86ee`. The local V6.10 audit intake survives as commit `e40793d`. Tracking document: [docs/V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md](docs/V7_RADAR_ENGINE_PUBLIC_TRANSPORT.md).
- **Radar root cause:** the old query requested enforcement relations only, never standalone `highway=speed_camera` nodes. A real Olomouc probe returned 8 standalone nodes and 0 relations. Map markers also existed only after a current-way navigation match, and Free Drive audio was inside the guided-progress branch. Full analysis: [docs/RADAR_ENGINE_3_0.md](docs/RADAR_ENGINE_3_0.md).
- **Radar 3.0:** independent viewport layer (`RadarLayerStore`), canonical parser/repository, standalone-node and off-road relation support, stable annotations with clustering and detail, direction-safe approach matching, explicit pending/delivered alert lifecycle, Free Drive delivery, average-section continuity, topology-only prefetch and radar diagnostics.
- **Public transport:** bounded Transitous `/api/v6/map/stops` layer, stop detail, scheduled/predicted departure board, local favorite stops, planner moved to `/api/v6/plan`. Live vehicle positions are **not supported** by the authorised stable endpoints and are not fabricated. See [docs/PUBLIC_TRANSPORT_ARCHITECTURE.md](docs/PUBLIC_TRANSPORT_ARCHITECTURE.md).
- **Verification:** radar checkpoint compiled and packaged as Fast IPA [47427606881](https://github.com/Brabal01/nova-maps-ios/actions/runs/47427606881). Final build 46 Fast IPA [47453014313](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313), artifact [15902997315](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313/artifacts/15902997315), `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN` in the Fast manifest. Targeted Full Verification passed 13 radar, 5 transit and 10 existing camera tests; the broader unit suite still has 43 legacy failures outside these suites. Physical iPhone 14 checks remain mandatory.
- **Open:** complete Premium UI/UX 3.0, screenshot review, remaining V6.10 audit repairs, physical radar/audio validation and final V7 IPA.

## V6.10 Functional Recovery and Premium UI/UX 3.0

- Local branch `feature/v6-10-functional-recovery-premium-ui` starts at audited V6.9 `8e7f9d8`. Build 45 is the independently checked compile/package baseline and remains an unverified device-test build.
- [Milestone tracking](docs/V6_10_FUNCTIONAL_RECOVERY_PREMIUM_UI.md) records baseline checks, the blocked manual workflow and proposed checkpoints. The [audit matrix](docs/audit/AUDIT_RESOLUTION_MATRIX.md) reconciles all 24 findings and records additional source-confirmed cases.
- [Screen proposal](docs/design/SCREEN_REDESIGN_SPECIFICATION.md) contains concepts and historical screenshot references. Build 45 screenshot and physical-device verification remain pending.
- Grill Me Round 1 is open. Next implementation step is the OSRM mode contract and accepted navigation edit transaction. No V6.10 production code or IPA has been delivered.

## V6.9 (`2.1.0` build `45`) - Background Navigation, Battery Intelligence, Long-Trip Stability

- **Branch:** `feature/v6-9-background-navigation-battery-stability`, branched from V6.8 at
  `188b9c2269d5a68b63c8ebbad9f99b8bdea00e25`. Tracking document:
  [docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md](docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md).
- **Grill Me Round 1 and Round 2:** closed. The eight Round 1 and eight Round 2 decisions are in the
  tracking document.
- **Checkpoint 1 (build 43, implementation complete):** recovery v2 with canonical lifecycle,
  arrived/staying identity, transactional integrity-checked primary/previous slots, 24 h driving /
  12 h walking retention, non-destructive unresolved writes, review-only restore, hard-constraint
  insertion rejection with explicit override and final-schedule validation, validated-route reuse,
  matrix vs validated estimate labelling, departure-evidence auto-continue, explicit Stay override,
  parking clearance correction and background traffic suppression.
- **Tests added:** `V69LifecycleRecoveryTests`, `V69ResourcePolicyTests`, `V69LongSessionTests`;
  `NavigationEngineTests` updated for departure-evidence arrival with an explicit-Stay override.
  Not executed yet.
- **Build 43 Fast IPA (verified compile/package):** [run 47361449170](https://github.com/Brabal01/nova-maps-ios/actions/runs/47361449170)
  **succeeded** at `501bbe7`, artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47361449170/artifacts/15854647318),
  `5,039,073` bytes, ZIP digest `sha256:5d76fddfcc9c4e113d66e4ca7d5dbc79f4d394f5aa9b648df599b0c01c19f970`,
  `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Build 44 (intermediate packaging build):** implementation complete; includes adaptive resource
  policy, thermal/Low Power/memory-pressure handling, audio interruption and route-change recovery,
  GPS outage notice, offline deviation policy, mapped motorway service areas and runtime
  diagnostics. [run 47363243398](https://github.com/Brabal01/nova-maps-ios/actions/runs/47363243398)
  **succeeded** at `79f80f7`; artifact `5,107,375` bytes, ZIP digest
  `sha256:df0a2b1d1eed2f0c07d60bce989a06d3fa3023c46febba9a17bd88da20019d4e`.
- **Build 45 (final):** [run 47364402054](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054)
  **succeeded** at `83a87ee`; [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054/artifacts/15854899102),
  `5,107,627` bytes, ZIP digest
  `sha256:8ebb2b5a5a5f80159c1e5085f00c582bc0da53637d388d97d08c80e5241c153f`, version `2.1.0` build
  `45`, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Full Verification:** [run 47411880567](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567) failed at `44ba880abdb6b6dd5711d0a9321435886c845e55`. Debug and Release Smoke both stopped at `V66CategorySearchUITests.swift:27` before executing tests. The quality gate withheld the Verified IPA, and [the diagnostic IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567/artifacts/15884222243) passed package validation. No screenshot artifact was generated. See the [verification record](docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md#9-build-45-full-verification-result).
- **Next:** review this run, preserve the search-result count assertion while correcting its query, and approve a new exact SHA before a full rerun. Physical iPhone 14 acceptance remains pending.

## V6.8 (`2.0.0` build `42`) - Maneuver Preview Recovery, Smart Trip Planner & Premium Driving

- **Branch:** `feature/v6-8-smart-trip-planner-premium-driving`, branched from V6.7 at
  `8496eae72362dad940e157da852413824bfe200d`. Tracking document:
  [docs/V6_8_SMART_TRIP_PLANNER_PREMIUM_DRIVING.md](docs/V6_8_SMART_TRIP_PLANNER_PREMIUM_DRIVING.md).
- **Grill Me Round 1 and Round 2:** closed. The twelve Round 1 decisions and the five Round 2
  decisions are recorded in the tracking document.
- **Checkpoint 1 (compiled in build 38):** 10-position canonical itinerary with all-waypoint drag
  roles, locks, visit durations, soft/hard time windows, arrive-by scheduling, DST-aware schedule
  math, verified opening-hours snapshots, directed Valhalla/OSRM matrix providers,
  exact/constraint-aware/bounded optimization, explicit Apple cross-provider consent, full-route
  validation and comparison sheet, saved-trip favorites/notes/duplicate/share, and privacy-explicit
  share preview.
- **Root causes confirmed by source inspection:** gesture end unconditionally restored
  `.maneuverPreview`; `lastPreviewManeuverID` had been cleared by
  `interruptForManualGesture()`, so the next frame re-applied automatic framing; and preview
  geometry/presented maneuvers were recomputed several times per body evaluation.
- **Build 38 Fast IPA (verified compile/package):** [run 47336300516](https://github.com/Brabal01/nova-maps-ios/actions/runs/47336300516)
  **succeeded** at `4d06fa2` (1m 36s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47336300516/artifacts/15841004096),
  `4,489,754` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. Version `2.0.0`
  build `38`. Compilation is not runtime acceptance.
- **Build 39 Fast IPA (verified compile/package):** [run 47338495783](https://github.com/Brabal01/nova-maps-ios/actions/runs/47338495783)
  **succeeded** at `f4ef6bb`. Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47338495783/artifacts/15842966489),
  `4,580,063` bytes, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`. Version `2.0.0` build `39`.
- **Checkpoint 2 (compiled in build 42):** active map-place selection through
  `MKMapFeatureAnnotation`/`MKMapItemRequest`, dropped-pin fallback, quick next-stop and
  best-position insertion with confirmation, destination replacement, remaining-itinerary
  schedule projection (arrival, waiting, visit, final arrival, conflicts), reorder/skip/remove,
  completed/skipped history that survives route replacement, explicit stay/continue, and bounded
  remaining-trip optimization with one matrix request plus one validated route.
- **Checkpoint 3/4 (compiled in build 42):** Apple+Photon parking suggestions with exact-identity
  OSM fee/height/capacity/access/opening details, approximate walking distance and confirmation,
  parked-car marker and walking return, trip summary with planned visit and arrival comparison,
  Minimal/Standard/Advanced density, advanced motorway context with on-demand services, Free Drive
  → navigation transition, recovery review, and separate unfinished-draft recovery.
- **Build 40 Fast IPA (verified compile/package, previous):** [run 47341079250](https://github.com/Brabal01/nova-maps-ios/actions/runs/47341079250)
  **succeeded** at `e525993`. Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47341079250/artifacts/15845261051),
  `4,665,209` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. Version `2.0.0`
  build `40`.
- **Build 42 Fast IPA (verified compile/package, current):** [run 47350757509](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509)
  **succeeded** at `2872a1a`. Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509/artifacts/15849478290),
  `4,906,149` bytes, ZIP digest
  `sha256:1298b71dfe9e29b211cb1a23d14a6ebb4879f8f1122e257d59ebec2b607eb846`,
  `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. Expected IPA:
  `NovaMaps-v2.0.0-SideStore.ipa`. The IPA SHA-256 is in the artifact manifest and the run summary;
  it was not extracted on this Windows host.
- **Current branch/commit:** `feature/v6-8-smart-trip-planner-premium-driving`; implementation
  head `2872a1a`. Build 42 was compiled from `2872a1a`. The subsequent documentation commit only
  updates handoff and tracking text.
- **Tests added:** `V68ManeuverPreviewRecoveryTests`, `V68ManeuverPreviewUITests`,
  `V68TripPlannerTests`, `V68InsertionPlannerTests`, `V68ActiveItineraryTests` and the
  `--ui-test-preview-68` fixture. None executed yet (no local Xcode/Swift toolchain).
- **Next step:** run the targeted Full Verification filters and the physical iPhone 14 checklist.
  Do not treat compilation as runtime acceptance. Recommended next milestone: V6.9 Background
  Navigation, Battery & Stability.

## V6.7 (`1.9.0` build `36` checkpoint / build `37` final) — Advanced Lane Guidance

- **Branch:** `feature/v6-7-advanced-lane-guidance`, branched from V6.6 at
  `08c14f38837c2ef84f44a9de0e4dad8d54c1d65f`. Tracking document:
  [docs/V6_7_ADVANCED_LANE_GUIDANCE.md](docs/V6_7_ADVANCED_LANE_GUIDANCE.md).
- **Grill Me:** closed. The nine approved decisions are recorded in the tracking document and must
  not be re-opened without new evidence.
- **Live Valhalla correction:** the configured public Valhalla `3.9.3` deployment returns a `lanes`
  array when `turn_lanes: true` is sent at the **top level** of the route request. The V6.6
  “no lanes” result was a request-shape problem. Native decoding now uses `directions`, optional
  `valid` and optional `active` bitmasks. `active` = preferred, `valid` = recommended; directions
  alone never recommend a lane.
- **Checkpoint 1 (build 36 candidate):** canonical lane evidence model, native Valhalla decoder,
  hardened OSRM decoder, direction-aware OSM parser, independent approach/departure resolver,
  removal of the incorrect current-road HUD fallback, RoadLabel duplicate-reference and bare-numeric
  exit fixes, Full Verification targeted+Release Smoke composition, and `V67LaneGuidanceTests`.
  Version is `1.9.0` build `36`.
- **Build 36 Fast IPA (verified compile/package):** [run 47319967435](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435)
  **succeeded** at `ff3fa9f` (1m 58s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435/artifacts/15833935227),
  `4,102,673` bytes, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Checkpoint 2 (build 37, verified compile/package):** contextual straight-through lanes, adaptive
  Czech/English lane voice, lane voice/timing/signboard settings, provider-first native highway
  signboards with regional shield styling, road-shield badges across HUD/preview/list,
  consecutive-junction camera framing and bounded next-two-maneuver topology prefetch. Fast IPA
  [47323615169](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169) **succeeded** at
  `5ce08f1` (3m 21s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169/artifacts/15834787555),
  `4,166,409` bytes, artifact digest
  `sha256:2a7d3aaebe4f4759e8a50c644aecb86a1bc1dac73e1b34928e9e3b90f69e4367`,
  `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Not yet verified:** `V67LaneGuidanceTests`, the existing unit/UI suites, Release Smoke and every
  physical iPhone 14 journey. Fast IPA compiles/packages only.
- **Next step:** dispatch targeted `Full Verification` for
  `NovaMapsTests/V67LaneGuidanceTests`, `NovaMapsTests/V66ValhallaMetadataTests`,
  `NovaMapsTests/V66RoadIntelligenceTests` and `NovaMapsTests/RoutingArchitectureTests` with Release
  Smoke enabled, then run the physical iPhone 14 checklist. Do not treat compilation as runtime
  acceptance.

## V6.6 (`1.8.0` builds `33`/`34`/`35` final) - Search Recovery, Valhalla Intelligence & Global Road Intelligence 2.0

- **Branch:** `feature/v6-6-search-valhalla-global-road-intelligence`, branched from V6.5 at
  `c2bce9731b8d3743dab9f10d25ae16d17368c096`. Tracking document:
  [docs/V6_6_GLOBAL_ROAD_INTELLIGENCE_2_0.md](docs/V6_6_GLOBAL_ROAD_INTELLIGENCE_2_0.md).
  Grill Me is closed; the nine approved decisions must not be re-opened without new evidence.
- **Checkpoint 1 (build 33, verified compile/package):** programmatic search text is separated from
  user typing; category submission is one committed action used by the upper strip, main panel,
  typed category, suggestion and history; autocomplete cancellation and stale request generations
  are authoritative; local category eligibility is `clamp(1.25 x visible radius, 10 km, 35 km)`
  and applies to the list, markers, counts and camera; Photon uses q-less `include=osm.*` category
  filters with a bounding box; Valhalla splits street names from verified references, keeps
  interchange names separate, preserves real exit numbers, and no longer maps
  `exit_name_elements` into `roadNumbers`.
- **Build 33 Fast IPA:** [run 47306541936](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936)
  **succeeded** at `d4274b3` (4m 19s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936/artifacts/15826684339),
  `3,991,449` bytes, artifact digest
  `sha256:30249ddb41ab0f5182eca500e2016e6ee6653b9ecef6008c9f9a3daeaa32ba78`,
  `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Valhalla findings:** live `exit_name_elements` were `Brno-západ`/`Brno-východ`; `street_names`
  began with `23`, `D46`, `D1` or `50`; sign elements expose only `text`/`consecutive_count`; no
  `lanes` were returned with `turn_lanes: true`. Valhalla lane guidance remains `false`.
- **Checkpoint 2 (build 34, verified compile/package):** typed `RoadAttributes` (surface, access,
  toll, advisory limit, layer, lanes, bridge/tunnel, dimensions, destination, restrictions),
  canonical `RoadSign`, give-way objects, guided upcoming limits, critical restriction
  presentation, verified CZ/SK/AT/DE/PL/HU official-source fee catalog, settings and diagnostics.
  No new network engine and no fabricated signs. Build 34 Fast IPA
  [47309236734](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734) **succeeded** at
  `7d31cb8` (4m 38s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734/artifacts/15828123494),
  `4,038,953` bytes, digest
  `sha256:3630de1ec635f95735372fe0d31ab3c1d12dbc26cb0c6ca6fc361ae96f7fb4e7`, tests `NOT RUN`.
- **Build 35 final (verified compile/package):** includes the direction-specific STOP/give-way
  relevance fix at shared junctions and the final documentation. Fast IPA
  [47310358810](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810) **succeeded** at
  `8b7e719` (3m 58s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810/artifacts/15829860619),
  `4,039,124` bytes, digest
  `sha256:06e7b793774dbabab93551427c73f8bb3ad0cff112bf90be54ec2ed27ac2ce94`, tests `NOT RUN`.
- **Tests:** new `V66SearchRecoveryTests`, `V66ValhallaMetadataTests`, `V66RoadIntelligenceTests`
  and `V66CategorySearchUITests`; existing V6.5 suites are unchanged.
- **Verification:** no local Xcode. Builds 33, 34 and 35 compiled/packaged through `Fast IPA Build`;
  the targeted `Full Verification` filters and the iPhone 14 checklist remain manual.
- **Next step:** run the targeted Full Verification and the physical iPhone 14 checklist. Do not
  treat compilation as runtime acceptance.

## V6.5 (`1.7.0` build `32`) - Navigation Engine 2.0 & Radar Intelligence 2.0 (Final)

- **Branch:** `feature/v6-5-navigation-radar-waze-intelligence`, branched from V6.4.2 at `0072e1b`. Tracking docs: [navigation](docs/V6_5_NAVIGATION_ENGINE_2_0.md), [radar](docs/RADAR_INTELLIGENCE_2_0.md), [Waze audit](docs/WAZE_INTEGRATION.md). Grill Me Round 1 is closed; do not re-open it without new evidence.
- **Waze:** no authorised keyless source. Vela `main` has no Waze provider; PR #861 is closed and non-functional. Kite uses an undocumented GeoRSS/RT path with anonymous account registration and device impersonation; it was audited only, not copied. A plain probe returned HTTP 403. V6.5 ships no Waze data and reports the provider gap honestly. The provider-independent `RoadAlert`/`RoadAlertProvider`/`RoadAlertStore` seam is implemented.
- **Checkpoint 1 (build 29, verified):** separate `NavigationGPSQuality`; implausible-jump protection; high-speed deviation confirmation; 5-second display-only dead reckoning; reroute pre-emption and latency/stale/cancel metrics; bounded stopped-vehicle venue arrival. Fast IPA [47234112386](https://github.com/Brabal01/nova-maps-ios/actions/runs/47234112386) **succeeded** at `c675ebd` (4m 0s).
- **Checkpoint 2 (rides with 31):** heading wraparound coverage; Czech clause grammar; camera warning speech; canonical roundabout pipeline preserved; alternative checks no longer delay replacement.
- **Checkpoint 3 (build 31, verified):** guided camera guard removed; graph-wide multi-way average-section model; section tracking by relation id; way-transition continuity; partial/long-gap honesty; adaptive warning distance with fixed-mode migration; compact radar card and average HUD; native category markers; country policy explanations and diagnostics. Fast IPA [47236128279](https://github.com/Brabal01/nova-maps-ios/actions/runs/47236128279) **succeeded** at `167d5a3` (4m 0s).
- **Final build 32 (verified compile):** canonical `RoadAlert` model and source-aware store integrated with the OSM enforcement index; short category titles and Czech speech; expanded diagnostics; final documentation and physical checklist. Fast IPA [47237098683](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683) **succeeded** at `67559a2` (4m 14s).
- **Final artifact:** [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683/artifacts/15788409277), `3,954,315` bytes, artifact digest `sha256:d3e495b58b4862934eadccb81c8acc17c308bb77f9b685b744c436d089cf55ae`. The artifact contains `NovaMaps-v1.7.0-SideStore.ipa`, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. The IPA SHA-256 and manifest are inside the artifact.
- **Verification:** no local Xcode on this Windows host. Fast IPA compiles/packages only. `V65NavigationAccuracyTests`, updated `SpeedCameraTests`, the existing suites and UI journeys require the manual `Full Verification` workflow.
- **Next step:** run the targeted `Full Verification` filters and the physical iPhone 14 checklist in the tracking document. Do not treat compilation as runtime acceptance.

## V6.4.2 (`1.6.2` build `28`) - Map Search Experience 4.0, Roundabout Intelligence 3.0 & Navigation Polish

- **Branch:** `feature/v6-4-2-map-search-navigation-intelligence`, branched from `feature/v6-4-1-crash-google-places-completion` at `3bd213d`. Tracking doc: [docs/V6_4_2_MAP_SEARCH_NAVIGATION_INTELLIGENCE.md](docs/V6_4_2_MAP_SEARCH_NAVIGATION_INTELLIGENCE.md). Decisions are closed; do not re-open them without new evidence.
- **Search:** automatic result presentation now uses a compact summary after an explicit search; single results focus/open; multiple results never auto-select. Marker/label geometry and camera correction use the settled panel's unobstructed area. The camera may correct once per batch and is cancelled by manual gestures. Results stay while detail, pager and panel change. Closing the route planner restores the search batch and viewport/selection.
- **POIs:** native basemap POIs are temporarily hidden only while the app search layer is visible; the stored preference is untouched.
- **Roundabouts:** broadened multilingual detection, 1–12 numeric and word ordinals, road-number rejection, target-node multi-branch counting, late topology re-resolution. New diagnostics: source, topology availability/age, candidate exits, unresolved reason and aggregate detected/verified/provider/text/topology/unresolved counts. Apple routes remain text-only by the documented licensing boundary; topology is OSRM/Valhalla only.
- **Topology prefetch:** cache-first OSRM/Valhalla only during active driving guidance, 600 m cadence, 3 km horizon, bounded to 16 remembered tiles and existing provider pacing. No planning requests, no Apple association.
- **Enrichment:** global suspension replaced by exact Photon OSM id eligibility, opt-in default OFF, no name/proximity matching, exact-id Overpass lookup, 30 min cache, one-second pacing, cancellation, expanded amenities, holiday-hour limitation. Google remains out of scope.
- **Road Intelligence:** diagnostics now state disabled/GPS/loading/unmatched/matched and matched signals/stops/crossings/passed counts. The single GPS-derived Overpass pipeline and driving/Free-Drive scope are unchanged.
- **Native rendering:** no custom driving/transparency renderer is present. Search camera and route camera padding now include safe-area insets; full-width traffic bands remain native overlays.
- **Tests:** `V642MapSearchNavigationTests`; updated `POIDataSafetyTests`, `V63SearchAndGlobalMatrixTests`, plus UI journeys aligned with the compact map-first panel. Fast IPA compiles the app only; all XCTest/UI verification is manual Full Verification.
- **Fast IPA build 28:** [run 47228314697](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697) **succeeded** at `e70cfd3`. Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697/artifacts/15784652418), `3,868,626` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Next step:** install the build 28 IPA on the iPhone 14 and run the checklist in the tracking document; dispatch the manual Full Verification workflow (targeted `NovaMapsTests/V642MapSearchNavigationTests` first, then the complete unit/UI/Release smoke suite). Do not claim physical acceptance from compilation.

## V6.4.1 (`1.6.1` build `24`) - Checkpoint 2: Google Places Completion & Native Traffic (build 22/23 compile fixes)

- **Branch:** `feature/v6-4-1-crash-google-places-completion`. Tracking doc: [docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md](docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md).
- **Google metadata:** the existing search response now yields phone, weekly hours with timezone, localized open status, editorial description, accessibility/amenity attributes, price level, hero photo and CID. Typed `GooglePlaceRecord`/`GooglePlaceMetadata` are carried through `PlaceResult` and `MapSelection` into `PlaceDetailView`; `MKMapItem` stays a routing adapter only.
- **Photos:** `GooglePlacesClient.photos(featureID:)` reads one gallery page from the public `hspqX` batchexecute RPC (chunked `wrb.fr` reply), resizes `googleusercontent` URLs for thumbnails/full-screen, memory-only 10 min cache, cancellation on place change. A photo failure never disables search or routing.
- **Reviews/popular times:** not available in the anonymous payload; documented as unsupported and never simulated.
- **Status/diagnostics:** `GooglePlacesStatusStore` states + counters shown in the search header and Settings -> Navigation diagnostics; fallback results are labelled Apple + Photon, never Google.
- **Duplicates:** `deduplicated` collapses repeated Google records by place ID / feature ID / normalized name + quantized coordinates; distinct branches and same-building businesses stay separate; Google batches remain authoritative with a clean Apple + Photon fallback.
- **Native traffic bands:** `RouteMapContent.appendDrivingBands` emits one native `MKPolylineRenderer` overlay per congestion band plus the traveled prefix, with deterministic IDs, full inner width and z-order fill < band < traveled. No custom draw.
- **Tests:** new `V641GooglePlacesCompletionTests`; locale keys added for the new Google surfaces.
- **Fast IPA (`48aaf21`):** [run 47215582150](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150) **succeeded**. Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150/artifacts/15779739758), `3,759,442` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **CI diagnostic:** a failed Fast IPA build now publishes its compiler errors to the run summary.
- **Next step:** install build 24, verify the Directions flow and Google Places on the iPhone 14, and dispatch a targeted Full Verification for the unit suites.

## V6.4.1 (`1.6.1` build `21`) - Checkpoint 1: Native Driving Renderer Recovery

- **Branch:** `feature/v6-4-1-crash-google-places-completion` from `d56b57d`. Tracking doc: [docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md](docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md).
- **Physical evidence:** iPhone 14 breadcrumbs ended at `route.renderer.create.driving` after `route.calculate.ready`; no `.ips` report.
- **Fix:** removed `SegmentedDrivingRouteRenderer` and `TranslucentTrafficCorridorRenderer` from the target. Driving and corridor routes now use two native `MKPolylineRenderer` overlays (casing + fill) created from registered polylines. `DrivingRoutePaint` moved to `Sources/Map/DrivingRoutePaint.swift` and still feeds diagnostics; traffic bands are intentionally not painted in build 21.
- **Breadcrumbs:** added `route.renderer.native.begin/casing/fill/end`, `route.overlay.add.begin/end`, `route.camera.apply.begin/end`.
- **Tests:** `V641RoutingRendererRecoveryTests` plus updated `TrafficRenderingEngineTests`, `GlobalTrafficAndRenderingV62Tests`, `V633CrashStabilityTests`, `V64RoutingRecoveryTests`.
- **Fast IPA (`ae21e57`):** [run 47208608961](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961) **succeeded**. Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961/artifacts/15775068828), `3,655,808` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Next step:** owner installs build 21 and repeats place -> Directions -> planner -> route -> close; build 22 continues with native traffic bands and Google Places.

## V6.4 (`1.6.0` build `20`) — Checkpoint 3: Experimental Google Places

- **Branch:** `feature/v6-4-routing-search-google-places`. Tracking doc: [docs/V6_4_ROUTING_SEARCH_GOOGLE.md](docs/V6_4_ROUTING_SEARCH_GOOGLE.md).
- **Added:** `Sources/Search/Google/{GooglePlacesClient,GooglePlacesParser,GooglePlacesProvider}.swift` — clean-room Swift client for the public Google Maps place search. Verified live: `Šantovka` returned Galerie Šantovka with coordinates, rating and reviews.
- **Access:** no key, account, billing, SDK, cookies or fabricated consent. Consent walls / CAPTCHA / 401 / 403 / 429 mark the provider unavailable and the app falls back to Apple + Photon.
- **Integration:** `PlaceProviderPreference.googlePlaces`, `PlaceSuggestionToken.google`, `PlaceSelectionCoordinator` instant resolution, `HybridPlaceSearchProvider` `.googlePlaces` branch with fallback. Provider label: *Google Places (experimental)*.
- **Diagnostics:** camera authority, camera reason and requested vs rendered span in runtime health.
- **Tests:** `Tests/V64GooglePlacesTests.swift`.
- **Fast IPA (`3f627d5`):** [run 47196334215](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215) **succeeded** (compile, package, `validate-ipa.py`). Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215/artifacts/15769917920), `3,664,938` bytes.
- **Note:** the build-19 run for `3feeba1` was cancelled by the workflow concurrency group when checkpoint 3 was pushed, so no separate build-19 IPA exists; build 20 contains both checkpoints. The commits remain independently buildable.
- **Next step:** manual `Full Verification` + iPhone 14 field pass (Directions, Šantovka, Google provider).

## V6.4 (`1.6.0` build `19`) — Checkpoint 2: Search Camera Authority & Local Zoom Recovery

- **Branch:** `feature/v6-4-routing-search-google-places`. Tracking doc: [docs/V6_4_ROUTING_SEARCH_GOOGLE.md](docs/V6_4_ROUTING_SEARCH_GOOGLE.md).
- **Added:** `Sources/Map/MapCameraCoordinator.swift` — seven camera contexts, generation tokens, single permit gate for every `MKMapView` camera write. `ExplorerView` claims `.routePlanning` on planner open and resets on close/new search.
- **Fixed:** `SearchCameraController.apply` now divides the span limits by MapKit's edge-padding inflation (≈1.86× with the results panel settled) so `maximumSpanMeters` bounds the **rendered** viewport, plus a one-shot post-write verification and correction.
- **Fixed:** `SearchIntentParser.isStrongTitleMatch` accepts token containment and plural/singular forms, so `"Galerie Šantovka"` is a strong match for `"Šantovka"` and `"Lidl Olomouc"` for `"Lidl"` (prefix-only matching previously suppressed auto-selection and left the camera untouched).
- **Tests:** `Tests/V64CameraAndSearchRecoveryTests.swift` (10 scenarios incl. a real `MKMapView` rendered-span assertion).
- **Next step:** Checkpoint 3 — experimental Google Places provider, Milestone G diagnostics, final IPA and targeted `Full Verification`.

## V6.4 (`1.6.0` build `18`) — Checkpoint 1: P0 Directions Crash Recovery

- **Active branch:** `feature/v6-4-routing-search-google-places` (branched from `feature/v6-3-3-stability-search-experience` at `511c6f35fac191c5ea70b6a5d740fa2642c6d68f`).
- **Tracking doc:** [docs/V6_4_ROUTING_SEARCH_GOOGLE.md](docs/V6_4_ROUTING_SEARCH_GOOGLE.md) — approved Round 1 + Round 2 decisions, P0 trace results, fixes, checkpoint log, next step.
- **Scope of this checkpoint:** fix the process termination when tapping **Trasa / Directions** from the place detail, make the place → route-planning transition atomic, and add persistent crash breadcrumbs. No search, camera or Google changes yet.
- **P0 trace result (important):** the synchronous path has **no** force unwrap, `precondition`, `fatalError`, `try!`, `as!` or `Dictionary(uniqueKeysWithValues:)`. Two deferred MapKit/CoreGraphics vectors remain and are fixed:
  1. `SegmentedDrivingRouteRenderer` passed a rect inflated by `13 / zoomScale` to `beginTransparencyLayer(in:)` → potential multi-GB backing store at country zoom (**primary hypothesis**).
  2. `MapGeometrySafety.safeMapRect` never clamped to `MKMapRect.world` → `setVisibleMapRect` invalid-region exception (**secondary hypothesis**).
- **Also fixed:** the planner transition no longer leaves the place selected-and-focused (which let `MapCanvas.viewportChanged` re-focus the place 210 ms later), a rapid double-tap can no longer restart an in-flight calculation, and two `.onChange` handlers no longer mutate observable state during a view update.
- **Diagnostics:** new `CrashBreadcrumbs` (bounded, privacy-safe, no coordinates/queries) surfaced under Settings → Navigation diagnostics → **Crash breadcrumbs**.
- **Tests added:** `Tests/V64RoutingRecoveryTests.swift`, `UITests/V64DirectionsFlowUITests.swift` (real fixture-backed place → Directions → planner → preview loop, three iterations).
- **Verification:** no local Xcode on this host; compilation and tests run on GitHub Actions. A successful compile is **not** treated as proof the crash is gone. The `.ips` report from the iPhone 14 is still outstanding.
- **Fast IPA (`01bf1c2`):** [Run 47192291219](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219) compiled, packaged and validated Release SideStore ARM64. Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219/artifacts/15767604138) (`3,614,692` bytes, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`).
- **Next step:** run the manual `Full Verification` (see the tracking doc), install the checkpoint IPA, reproduce the Directions flow on the iPhone 14, then start Checkpoint 2 (`MapCameraCoordinator` + search camera/relevance).

## V6.3.3 (`1.5.6` build `17`) — Fast IPA Build Verified (`4ff29eb`)

- **Active branch:** `feature/v6-3-3-stability-search-experience` (branched from `feature/v6-3-2-google-traffic-road-intelligence` at `7c484067055dce2b2c669445c4179e96339b6651`).
- **Tracking doc:** [docs/V6_3_3_STABILITY_SEARCH_EXPERIENCE.md](docs/V6_3_3_STABILITY_SEARCH_EXPERIENCE.md) (approved Grill Me decisions Q1–Q5, full P0–P3 crash audit, checkpoints, remaining tasks).
- **Checkpoint 1 (`9a6ea92`):** Fixed P0/P1 crash, OOM, geometry, and concurrency vectors (`SegmentedDrivingRouteRenderer` hardware `.sourceAtop` transparency layer, `Dictionary(uniqueKeysWithValues:)` traps, `MapGeometrySafety`, `Task.sleep` clamping, `InteractivePanel` bounds, `MapCanvas.dismantleUIView`, corrupted cache self-healing, numeric guards) + `Tests/V633CrashStabilityTests.swift`.
- **Checkpoint 2 (`ad558c8`):** Implemented Search Camera Engine 3.0 & Search Experience 3.0 (`SearchIntent.swift`, `SearchCameraController.swift`, Outlier Detection 2.0, deterministic stable UUIDs, Smart Relevance Ranking 3.0, Hybrid Search 3.0 anti-flood + stale autocomplete token, bounded LRU caches, off-main Photon JSON decode, `SearchDiagnosticsSnapshot`) + 20 scenarios in `Tests/V633SearchEngineAndCameraTests.swift`.
- **Checkpoint 3 (`f049ac7`):** Implemented Map Results 3.0 (`SearchMapMarkers` viewport-aware spatial selection, screen-space collision-aware labels, cluster zoom vs same-building list, diff-based flicker-free updates), `MapCanvas` pan refresh & camera coalescing, `ExplorerView` / `SearchContents` / `PlaceDetailView` UX upgrades, `RuntimeHealthSnapshot` + Search Diagnostics in `NavigationDiagnosticsView`, 26 new 1:1 EN/CS keys, `Tests/V633MapRenderingAndMarkersTests.swift`, and `UITests/ReleaseSmokeTests.swift`.
- **Checkpoint 4 (`5aba28e` → `4ff29eb`):** Bumped version to `1.5.6` build `17` in `project.yml`, updated release docs, fixed the exit-65 nested-closure compile error in `SearchCameraController.swift:162` (plus aligned `V633CrashStabilityTests` initializers and `SearchViewport.nearby` min span), and verified **Fast IPA Build** [47185765403](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403) (`success` on `4ff29ebcb37ec45286c343819d937fc5a6319694`).
- **Fast SideStore IPA (`UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`):** [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403/artifacts/15766070319) (`NovaMaps-v1.5.6-SideStore.ipa`, 3.60 MB).
- **Next step:** Run manual Variant A `Full Verification` (`run_release_smoke: true` and/or `test_filter: NovaMapsTests`), install `NovaMaps-v1.5.6-SideStore.ipa` on iPhone 14 via SideStore/LiveContainer, and execute the physical stability & Search 3.0 checklist.

## V6.3.2 (1.5.5 build 16)

- Active branch `feature/v6-3-2-google-traffic-road-intelligence` from `e0bf3ad66327214a204ddac55232512a5ac66ab4`.
- The [recovery plan and checkpoint log](docs/V6_3_2_RECOVERY.md) contain the approved scope, provider decisions, verification state and next implementation step.
- Road object foundation committed after the planning checkpoint `12022af`. The app offers first-drive activation, fixes backward graph continuation, preserves surviving map annotations and shows Release road diagnostics.
- The production Olomouc Overpass query received HTTP 502 twice on this workstation. The app path and object placement still need an iPhone 14 check.
- Independent roundabout and driving look-ahead committed after `17ff90b`. The roundabout resolver uses fresh authorized GPS-cached topology only on eligible independent routes. Route guidance uses the same resolved maneuver across the HUD, following instruction, preview and speech.
- Traffic and provider verification follow `ec1b515`. Follow the recovery log for evidence, last known limits and physical acceptance steps. The Czech live feed requires an operator-issued subscription. The Google Places test requires an authorized demo key, and production embedding has separate requirements.
- Fast IPA run [47176312537](https://github.com/Brabal01/nova-maps-ios/actions/runs/47176312537) compiled Release SideStore at `66c12662518e33e6b12225e3723c4b79bca9202b`. [The Fast IPA artifact](https://github.com/Brabal01/nova-maps-ios/actions/runs/47176312537/artifacts/15761181523) passed archive and IPA hash checks. XCTest and device checks are pending.
- Next step. Install that IPA on iPhone 14 and execute the recorded field checklist. Keep the same branch for provider-authorized positive trials or changes based on field results.

## V6.3.1 (`1.5.4` build `15`)

- Branch `feature/v6-3-1-google-places-navigation-polish` from `e61210e`. Maintain the automatic Release SideStore Fast IPA and the manual-only Full Verification workflow.
- Use [the implementation report](docs/V6_3_1_GOOGLE_NAVIGATION_POLISH.md) for root causes, source entry points and the iPhone 14 checklist. Current verification is tracked in [project status](docs/PROJECT_STATUS.md).
- The Google Places data provider is blocked under the no-Cloud and no-billing requirements. See [the provider decision](docs/GOOGLE_PLACES_INTEGRATION_POLICY.md). The Apple/Photon search stack stays available and V6.4 owns the external place enrichment work.

## V6.3 (`1.5.3` build `14`)

- **Branch:** `feature/v6-3-search-experience-google-places` (branched from `feature/v6-2-global-traffic-route-rendering` at `bf2e93c`).
- **Phase A — Fast IPA Distribution:** Replaced legacy automatic `ios.yml` with `.github/workflows/fast-ipa.yml` (`Fast IPA Build`, automatic on push to `main` & `feature/**`, ignoring `docs/**` & `*.md`, no `pull_request` trigger, producing `NovaMaps-SideStore-Fast` labeled `UNVERIFIED — DEVICE TEST BUILD` with `automatedTestsStatus: "NOT RUN"`) and `.github/workflows/full-verification.yml` (`Full Verification`, manual `workflow_dispatch` only, producing `NovaMaps-SideStore-Verified` only after all gates pass). Added API-key-leak checks to `scripts/validate-ipa.py`.
- **Phase B — Navigation & Map Experience:**
  - **B1 Solid Driving Route:** Restored bold solid Apple-Maps-style `#007AFF` driving route by default (`appleNativeTrafficFallback` defaults to `false` with clean V6.2 upgrade migration preserving explicit user opt-in), replaced `HollowRouteCorridorRenderer` with continuous `TranslucentTrafficCorridorRenderer`.
  - **B2 Smooth Recenter:** Unified `MapCameraState` (`following`, `freeExploration`, `recentering`, `routeOverview`, `maneuverPreview`) and single-animation coalescing `NavigationCameraController` (0.38s ease-in-out, zero animation stacking, manual gesture interruption).
  - **B3 Compass & Orientation:** Always-visible Apple-style `CompassControlButton` in browse & active navigation with per-mode persisted defaults (Browse/Walking = `North Up`, Driving/Cycling/Free Drive = `Course Up`), 1-tap toggle/North-alignment, strictly decoupled from Recenter and 2D/3D pitch.
  - **B4 Location Indicator & Heading Cone:** `HeadingFilter` + foreground-only Core Location heading in `LocationEngine`, Apple-style `UserLocationConeAnnotationView` (blue dot, real accuracy halo, radial-gradient blue heading cone rotating smoothly independently of overlays, zero double rotation in Heading Up, stale GPS dimming).
  - **B5 Pedestrian Map Matching 2.0:** Separated `GPSValidityState` from `RouteMatchState`, eliminated false `.gpsUnavailable` on 19–55 m GPS fixes, added `PedestrianMotionEstimator` (GPS trajectory bearing decoupled from phone compass) + `PedestrianCorridorModel` adaptive corridor (18–32 m parallel, tightened to 11–17 m on sharp divergence), preserved true filtered sidewalk marker position, expanded anonymized `NavigationEventLog`, and added 17 deterministic replay scenarios.
  - **B6 Swipeable Maneuver Preview:** Added `ManeuverPreviewController` + `ManeuverPreviewAutoReturnPolicy` (driving 15s moving / 150m / 10s, walking 40m / no timeout, cycling adaptive, immediate invalidation on reroute), horizontal swipe & VoiceOver adjustable action on top HUD, `"Preview"` badge, `"Back to navigation"` pill, and smooth junction camera framing.
- **Phase C — Search Experience 2.0 & Hybrid Search 2.0:**
  - Unified 1-tap `PlaceSelectionCoordinator` (instant 0ms Photon resolution, single-step Apple completion resolution with stale-token cancellation, horizontal swipe paging across multi-result batches in `PlaceDetailView`).
  - Prominent crimson red selected pin (`#EA4335`, never clustered), 13 global `PlaceCategory` types, anti-outlier `SearchViewport.fitPoints`.
  - Resolved audit findings **F-006** (`HybridSearchQualityEvaluator` true hybrid augmentation), **F-007** (official Photon `osm_tag=key:value` filters), and **F-024** (`PlaceResult.areLikelySamePlace` safe multi-attribute deduplication).
  - Enhanced `LocalLibrary` with `RecentPlaceEntry` (separate `library.recentPlaces.v1` key preserving V6.1 schema v2), individual history deletion, Home/Work quick shortcuts, `POIProviderMode.off`, and `MapOrientationSettingsView`.
  - Preserved `PlaceEnrichmentPolicy.isTemporarilySuspended = true` (until V6.4).
- **Build Recovery (`72e5996`, Fast IPA Build [47159886674](https://github.com/Brabal01/nova-maps-ios/actions/runs/47159886674) — success):**
  - Fixed the exit-65 compile failure from run [47156217351](https://github.com/Brabal01/nova-maps-ios/actions/runs/47156217351): `photonLanguageCode()` is now `nonisolated private static` because `nonisolated buildRequestURL` called it synchronously from outside the `@MainActor` class. Safe: the body only reads Sendable `Locale.current`.
  - Reviewed the other `nonisolated` declarations in V6.3 files (`NavigationCameraController.resolvedCameraHeading`, `RouteStyleSpec.color(fromHex:)`, `NavigationEventLog.Entry.==`, Core Location delegate shims) — no further isolation conflicts.
  - Repaired invalid call sites in the new test suites (`RouteManeuver` missing `notice:`, `RouteLeg` waypoints passed as `Date`, `RouteAlternative(id:)`); no new features, no refactoring.
  - Artifact: `NovaMaps-SideStore-Fast` (run artifacts of `47159886674`), still `UNVERIFIED — DEVICE TEST BUILD` with automated tests `NOT RUN`.
- **V6.3 Google Places preparation:** Reserved a license-isolated provider identity. V6.3.1 documents the current integration blocker.

## V6.2 (`1.5.2` build `13`)

- **Branch:** `feature/v6-2-global-traffic-route-rendering` (branched from `feature/v6-1-foundation-release-safety` at `46c66d3`).
- **V6.1 Blocker Resolved:** Fixed `UITests/ReleaseSmokeTests.swift` returning to `.browse` via `cancelPlaceSearch` after closing coordinate detail (resolving exit code 65 seen in V6.1 CI run `47081280399`).
- **Scope:** Permanent Global-First architecture (`GlobalRegionEngine`, LHD/RHD, global time zones), Global Traffic Provider infrastructure (`GlobalTrafficCoordinator`, `TrafficSegmentMatcher`, keyless German `AutobahnOpenTrafficProvider`, optional Keychain `TomTomTrafficProvider`), Integrated Traffic Rendering 2.0 + `HollowRouteCorridorRenderer` (F-002), continuous solid cyan (`#0EA5E9`) walking route, Navigation Camera 2.0 (70–80% forward look-ahead), street name extraction fix + contextual target street map label, Roundabout Intelligence (`RoundaboutIconView` with exit number inside ring, LHD/RHD, Czech/English voice), Advanced Lane Guidance (`OSMLaneParser` including straight-through multi-lane, `LaneGuidanceStripView` below instruction), Road Objects (`RoadObjectsEngine` in active driving & Free Drive only), F-008/F-012/F-013/F-014/F-015/F-016/F-022 fixes, 15-city Global Verification Matrix, and V6.2 visual verification UI tests.
- **Documentation:** See [docs/V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md](docs/V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md), [docs/GLOBAL_ARCHITECTURE_POLICY.md](docs/GLOBAL_ARCHITECTURE_POLICY.md), [docs/GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md](docs/GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md), [docs/NAVIGATION_CAMERA_2.md](docs/NAVIGATION_CAMERA_2.md), [docs/ROUNDABOUT_INTELLIGENCE.md](docs/ROUNDABOUT_INTELLIGENCE.md), [docs/ADVANCED_LANE_GUIDANCE.md](docs/ADVANCED_LANE_GUIDANCE.md), and [docs/ROAD_OBJECT_RENDERING.md](docs/ROAD_OBJECT_RENDERING.md).
- **Next milestone:** **V6.3 — Search Experience 2.0** (and V6.4 POI entity matcher reconstruction — `PlaceEnrichmentPolicy.isTemporarilySuspended = true` remains intact).

## V6.1 (`1.5.1` build `12`)

- **Branch:** `feature/v6-1-foundation-release-safety` (branched from `feature/v6-google-places-smart-search-traffic` at `b5e82b2`).
- **Scope:** Foundation & Release Safety addressing independent audit findings **F-003** (safe persistence & backups), **F-019** (transactional validated import/export), **F-004 & F-005** (temporary hard suspension of unverified external POI enrichment until V6.4), **F-011** (Release `SideStore` simulator smoke tests & strict IPA validation), and **F-023** (`feature/**` & `pull_request` CI triggers + Verified vs UNVERIFIED IPA gating).
- **Documentation:** See [docs/V6_1_FOUNDATION_RELEASE_SAFETY.md](docs/V6_1_FOUNDATION_RELEASE_SAFETY.md), [ROADMAP.md](ROADMAP.md) (V6.1 → V13), and [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md).
- **Next milestone:** **V6.2 — Route Rendering & Traffic 2.0** (real per-segment traffic data source for Release, traffic segment visual tuning, continuous walking route).

## V6 (`1.5.0` build `11`)

- **Branch:** `feature/v6-google-places-smart-search-traffic` (branched from `feature/v5-2-route-rendering-premium-ui-performance` at `0ae8c5b`).
- **P0 Integrated Traffic Rendering Engine:** `Sources/Map/TrafficRenderingEngine.swift` + `RouteOverlayManager.swift` render continuous dark-blue-cased route polylines with integrated blue/orange/red/dark-red congestion segments, deterministic overlap resolution, traveled-offset clipping during active navigation, and an honest Apple MapKit translucent-corridor fallback (zero fabricated congestion). Surrounding-road traffic (`settings.traffic`) is independent of route-integrated traffic (`settings.integrateTrafficIntoRoute`, ON by default).
- **Keyless Hybrid Search & Enrichment (Zero API Keys / Zero Paid APIs):** `HybridPlaceSearchProvider`, `PhotonPlaceSearchProvider`, `OpeningHoursParser`, `PlaceEnrichmentService` (`PlaceEntityMatcher` strict matching with OSM Overpass, Wikidata/Wikipedia, and Wikimedia Commons attributed photos), and `OpenDataRequestTracker`. Vela/Kite GPL-3.0 Google web scraping audited and rejected in `docs/DATA_LICENSING.md`.
- **Place Details 2.0, Saved Collections & Settings:** Live opening hours, lazy attributed Wikimedia photo gallery + lightbox, verified descriptions & OSM amenities, `Open in Apple Maps` / `Open in Google Maps`, backward-compatible `LocalLibrary` with custom collections (colors/icons/map visibility), notes, JSON import/export, zoom-adaptive Smart POI markers, dedicated `Traffic` and `Data providers` sections in `SettingsView`, and `Reset to defaults`.
- **Tests & V7 Readiness:** `Tests/TrafficRenderingEngineTests.swift`, `Tests/OpenDataSearchAndLibraryTests.swift`, and `docs/V7_PUBLIC_TRANSPORT_READINESS.md`.

## V5.2 (`1.4.0` build `10`)

- **Branch:** `feature/v5-2-route-rendering-premium-ui-performance` (branched from `origin/feature/v5-1-pure-ui-redesign` at `1d5be07`, harmonizing V5.1 fixtures/docs/transit upgrades with Nova Maps 2.0 Premium UI).
- **P0 Fix Confirmed & Covered:** `RouteOverlayManager.reconcilePaths` previously wrote `lines = retained + added` *after* calling `map.addOverlays(...)`, so MapKit's synchronous `rendererFor` callback returned `nil` and fell back to an empty `MKOverlayRenderer`. Fixed by registering `lines` and O(1) `lineRegistry` *before* `map.addOverlays(...)`, adding `MKMapView.overlays` desync detection/repair, deterministic z-ordering, `.cycling` style, satellite/hybrid contrast casings, `RouteRenderDiagnostics`, and `Tests/RouteRenderingAndPerformanceTests.swift`.
- **Performance Engine:** Conditional `TimelineView` in `AppearanceHost`, cached `fullRoutePaths` in `NavigationScreen`, allocation-free candidate iteration in `RouteGeometryIndex.match`, `SearchEngine` duplicate text-query deduplication, and `OSSignposter` hooks.
- **V6 Readiness:** Technical audit documented in [docs/V6_GOOGLE_PLACES_READINESS.md](docs/V6_GOOGLE_PLACES_READINESS.md) (no paid APIs activated).

## V5.1

V5.1 starts from V5 commit `3e4b59d`. The candidate moves the mode picker and coordinates map and panel geometry in portrait and landscape. See [the screen-by-screen review and verification status](docs/V5_1_UI_REDESIGN.md).

## Current State
- **Repository**: `https://github.com/Brabal01/nova-maps-ios`
- **Base Commit**: `88f7e7f` (`origin/feature/v4-1-navigation-accuracy`, V4.1 Navigation Accuracy)
- **Active Branch**: `feature/v5-ui-ux-overhaul`
- **Host Environment**: Windows (no local Mac/Xcode; iOS builds, XCTests, UI tests, simulator screenshots, and SideStore IPA run on GitHub Actions `xcode-27` / Xcode 27.2).

## Completed Milestones
1. **Milestone 1 — Routing Architecture (`9e79908`)**:
   - Added `.transit` and iOS 18+ `.cycling` to `RouteMode`.
   - Added `PolylineCodec` (precision 5/6/7), `RouteValidator`, `ValhallaRoutingProvider`, `OSRMRoutingProvider`, `TransitousRoutingProvider`, and `CompositeRoutingProvider`.
   - Live JSON schemas verified against `valhalla1.openstreetmap.de/route`, `router.project-osrm.org/route/v1`, and `api.transitous.org/api/v1/plan` (confirmed MOTIS `precision: 7`).
2. **Milestone 2 — Navigation Engine (`a20e544`)**:
   - Fixed `RouteGeometryIndex.match` 180° opposite-direction bug (`min(diff, 180 - diff)` replaced with true directed heading scoring + continuity hysteresis + confidence score).
   - Added per-segment cumulative expected duration for non-linear smoothed ETA, structured maneuver direct anchoring, controlled backward re-anchor, `OffRouteState` machine, 4-stage adaptive `NavigationCuePolicy`, `TransitNavigationTracker`, `NavigationActivityState`, heading-aware rerouting, and expanded anonymized `NavigationEventLog`.
3. **Milestone 3 — Map Rendering & Camera (`c9f6593`)**:
   - Diff-based flicker-free polyline updates in `RouteOverlayManager` (main route stays stable while traveled overlay updates), route casing, dashed walking lines, hex-colored transit lines, `MapCameraState`, and one-shot local initial user camera framing.
4. **Milestone 4 — Apple Maps–Inspired UI/UX (`eec0c6b`)**:
   - Dark high-contrast maneuver HUD (`#1C1C1E`), top lane guidance strip, roundabout exit pills, yellow road shields, attached "Then ..." strip, live diagnostics HUD pill, `TransitNavigationView`, always-visible transport mode pill switcher, horizontal preference pills (`Leave now ⌄`, `Avoid ⌄`), green `GO` button, keyboard-safe `PanelHeight`, compact grouped Search Recents & Find Nearby, `AppUIState`, Advanced Routing settings, and 1:1 English + Czech localizations.
5. **Milestone 5 — Automated Tests (`df56e60`)**:
   - Added `RoutingArchitectureTests.swift`, `NavigationEngineV5Tests.swift`, and `CityReplayScenariosTests.swift` (Olomouc, Valašské Meziříčí, Brno, Prague, Vienna, London) + pre-CI compatibility fixes for V1–V4.1 test suites.

## Architecture Decisions
- Apple `MKDirections` remains default for driving and walking; Valhalla + OSRM act as automatic fallbacks (and opt-in primary providers in Advanced Settings). Valhalla is default for cycling across iOS 18+; Transitous is default for public transit.
- No separate WidgetKit Live Activity extension target was added so unsigned SideStore installation remains compatible with free Apple developer accounts (no extra App ID / App Group entitlement). `NavigationActivityState` provides the synchronized single-source payload ready for the `Full` signed target.

## Recommended Next Steps for Next AI / Owner
1. Verify GitHub Actions CI run on `feature/v5-ui-ux-overhaul` (inspect Xcode 27.2 compilation, all XCTests, XCUITests, simulator screenshots, and SideStore IPA artifact).
2. Fix any Swift compiler / UI test timing issue surfaced in CI logs.
3. Install the resulting `NovaMaps-SideStore.ipa` on a physical iPhone and run the field checklist in [docs/TEST_PLAN.md](docs/TEST_PLAN.md).
4. Review and merge `feature/v5-ui-ux-overhaul` only with explicit owner approval.
