# Nova Maps — Cross-AI Handover (`feature/v6-2-global-traffic-route-rendering`)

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
