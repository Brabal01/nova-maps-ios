# Nova Maps V6.3.3 — Complete Stability Recovery & Search Experience 3.0

## 1. Baseline & Handover Metadata

- **Branch:** `feature/v6-3-3-stability-search-experience` (branched from `feature/v6-3-2-google-traffic-road-intelligence` at `7c484067055dce2b2c669445c4179e96339b6651`).
- **Previous IPA Commit:** `66c12662518e33e6b12225e3723c4b79bca9202b` (Fast IPA Build [47176312537](https://github.com/Brabal01/nova-maps-ios/actions/runs/47176312537), `1.5.5` build `16`).
- **Target Release:** `1.5.6` build `17` (minimum iOS `18.0`, SideStore unsigned ARM64 viable).
- **Physical Crash Report Status:** No `.ips` crash report from iPhone 14 has been provided yet. Therefore, no single root cause is claimed as physically confirmed; all high-risk runtime crash, OOM, concurrency, and geometry vectors found by full static/concurrency audit are fixed at their root causes.

## 2. Approved Grill Me Decisions (Round 1 — Closed)

1. **Q1 — Crash & Stability Audit:** Start full static, memory, and Swift Concurrency audit immediately without waiting for `.ips`. Do not treat unconfirmed crash hypotheses as confirmed physical causes; incorporate `.ips` if provided later.
2. **Q2 — Search Camera Engine 3.0:** Adaptive zoom-out caps per search intent, PLUS:
   - Keep current zoom when relevant results are already visible.
   - Prefer preserving current scale or mild adjustment for local searches.
   - Even 2 geographically distant results must never cause extreme zoom-out.
   - When the map is already zoomed out to country/continent scale, never use that span as the local search cap.
   - Respect manual zoom/scale.
   - Explicit distant searches (e.g. Eiffel Tower, Rome address, Tokyo) must still navigate there.
   - Account for bottom panel height on result selection and framing.
3. **Q3 — Map Results, Labels & Clustering:** Selected crimson pin (`#EA4335`) always highest priority, never clustered, always has visible title. Other relevant results show titles adaptively based on actual screen space (collision-aware), not a fixed `latitudeDelta`. Tapping a cluster smoothly zooms into separable members; when further zooming cannot separate them (e.g. same building), offer a compact selectable list. Keep markers stable without flicker.
4. **Q4 — Result List & Search This Area:** Flat simple list when all results are local; separate distant results only when genuinely relevant (outliers filtered). Show "Search this area" after manual pan/zoom; pressing it preserves the current viewport and updates results without undesired camera movement.
5. **Q5 — CI & Stability Verification:** Variant A — single final push for automatic `Fast IPA Build`, plus owner-approved one-time targeted manual `Full Verification` runs (`Release Smoke` + relevant unit regression suites) without modifying permanent GitHub Actions workflow files.

## 3. Complete Crash & Stability Audit (P0–P3)

| ID | Severity | Area / File | Finding | Root-Cause Fix |
| --- | --- | --- | --- | --- |
| **P0-1** | P0 | `Sources/Map/SegmentedDrivingRouteRenderer.swift` | `draw(_:zoomScale:in:)` called `centerline.copy(strokingWithWidth: fillWidth, ...)` on every parallel MapKit background tile thread; huge `fillWidth` at low `zoomScale` or long polylines risks CoreGraphics stroke tessellation OOM / abort; `init` lacked `pointCount >= 2` and finite-point guards. | Replaced `CGPath.copy(strokingWithWidth:)` with tile-bounded `beginTransparencyLayer(in: tile)` + `.sourceAtop` hardware raster masking; guarded finite `zoomScale > 1e-6`, `!centerline.isEmpty`, and finite `CGPoint`s. |
| **P0-2** | P0 | `Sources/Map/SearchMapMarkers.swift:144`, `Sources/Design/RouteFlow.swift:199` | `Dictionary(uniqueKeysWithValues:)` traps fatally (`fatalError`) on duplicate collection IDs (runs on app launch in `MapCanvas.updateUIView`) or duplicate alternative route IDs. | Replaced with `Dictionary(..., uniquingKeysWith: { first, _ in first })`. |
| **P0-3** | P0 | `Sources/Map/RouteOverlayManager.swift:702-725`, `Sources/Map/MapCanvas.swift:52,148` | `RouteCameraController.fit` passed unclamped `layoutMargins.bottom` (up to 600+ pt when sheet expanded) into `MKMapView.setVisibleMapRect(_:edgePadding:animated:)`, risking inverted rects / `NSInvalidArgumentException`; `MapCanvas.setRegion` lacked coordinate/span validation. | Added `MapGeometrySafety` (`sanitizedRegion`, `safeEdgePadding` clamping vertical padding to `<= 68%` height and horizontal to `<= 45%` width, `safeMapRect`) and applied across `MapCanvas`, `RouteCameraController`, and `SearchCameraController`. |
| **P0-4** | P0 | `Sources/Design/ExplorerView.swift:100`, `Sources/Design/NavigationScreen.swift:184` | V6.3.2 traffic expiry `.task` called `Task.sleep(for: .seconds(max(0, expiry.timeIntervalSinceNow)))`; `.distantFuture` / non-finite `TimeInterval` overflows `Duration.seconds(Double)` and traps. | Guarded `.isFinite` and clamped sleep interval to `0...86_400` seconds. |
| **P0-5** | P0 | `Sources/Design/InteractivePanel.swift:50-52` | Unguarded `detents[selection]` subscript and unguarded `heights[current]` in `PanelDrag.detent` + non-finite frame height possibility. | Added `indices.contains(...)` bounds checks and finite `>= 0` clamping. |
| **P1-1** | P1 | `NavigationEventLog.swift`, `RouteGeometryIndex.swift`, `OSRMRoutingProvider.swift`, `TransitNavigationTracker.swift` | Unguarded `Int(Double)` conversions on potentially non-finite offsets/distances/radii/timestamps and force-unwrap `leg.summary!` in OSRM decoder. | Added `.isFinite` guards, safe upper bounds (`count <= 5_000`, `rows <= 200`), and replaced `leg.summary!` with safe optional binding. |
| **P1-2** | P1 | `Sources/Map/MapCanvas.swift` | Missing `dismantleUIView` left `LocationEngine.onHeadingUpdate`, `viewportTask`, `routeCameraTask`, and `map.delegate` attached after view teardown; uncancelled camera tasks could stack. | Implemented `dismantleUIView` calling `coordinator.teardown(on:)` and single-task cancellation for `routeCameraTask`. |
| **P1-3** | P1 | `Sources/Map/GlobalTrafficProviders.swift` | `GlobalTrafficCoordinator.traffic(for:mode:)` could drop retained valid snapshot for coalesced callers when refresh returned nil. | Preserved retained snapshot for matching `requestID` on `cache[route.id]`. |
| **P1-4** | P1 | `Sources/RoadIntelligence/RoadGraph.swift`, `OverpassRoadData.swift` | `RoadGraph.candidates(at:radius:)` lacked finite/max radius guard; corrupted cached tile `.plist`/JSON stayed on disk until TTL. | Clamped radius to `0...2_500 m` with range guard; auto-removed corrupted cached tiles on decode/parse failure. |
| **P1-5** | P1 | `Sources/Search/OpenDataPlaceProvider.swift`, `SearchEngine.swift`, `PlaceSearchProvider.swift` | Stale Photon autocomplete callback race in `HybridPlaceSearchProvider.suggest`; full cache wipe instead of LRU; GeoJSON decode on MainActor; random `UUID()` per `PlaceResult` causing marker churn/flicker. | Fixed in Checkpoint 2 (request generation token, bounded LRU caches, off-main GeoJSON decode, deterministic stable `UUID`s). |
| **P2-1** | P2 | `Sources/Routing/*`, `OverpassRoadData.swift`, `RoadIntelligenceViews.swift` | Compile-time constant `URL(string: "https://...")!` literals. | Verified constant valid URLs; left untouched to avoid churn. |

## 4. Checkpoint Log

### Checkpoint 1 — Milestone A (Crash, Stability & Swift Concurrency Fixes)
- **Status:** Committed at `9a6ea92` on `feature/v6-3-3-stability-search-experience`.
- **Files:** `Sources/Map/{MapGeometrySafety,SegmentedDrivingRouteRenderer,SearchMapMarkers,RouteOverlayManager,MapCanvas,GlobalTrafficProviders}.swift`, `Sources/Design/{RouteFlow,InteractivePanel,ExplorerView,NavigationScreen}.swift`, `Sources/Navigation/{NavigationEventLog,RouteGeometryIndex,TransitNavigationTracker}.swift`, `Sources/Routing/OSRMRoutingProvider.swift`, `Sources/RoadIntelligence/{RoadGraph,OverpassRoadData}.swift`, `Tests/V633CrashStabilityTests.swift`.

### Checkpoint 2 — Milestone B & C (Search Camera Engine 3.0 & Search Experience 3.0)
- **Status:** Committed at `ad558c8` on `feature/v6-3-3-stability-search-experience`.

### Checkpoint 3 — Milestone D, E, F, G (Map Results 3.0, Interactive UX & Diagnostics)
- **Status:** Committed at `f049ac7` on `feature/v6-3-3-stability-search-experience`.
- **Implemented:**
  - `Sources/Map/SearchMapMarkers.swift`: Viewport-aware spatial marker selection (`SearchMapMarkerLayout.selectVisible` with 1.25× pan margin), screen-space collision-aware label placement (`assignVisibleLabels`), smart cluster tap resolution (`clusterTapAction` zooming separable clusters without zooming out, or opening a compact same-building list), diff-based flicker-free updates via `MarkerSignature`, and selected crimson pin (`#EA4335`, unclustered, `.required`, `.max`).
  - `Sources/Map/MapCanvas.swift`: Re-evaluates viewport markers & labels on `regionDidChangeAnimated`, handles `MKClusterAnnotation` zoom vs same-building list callback, and applies `SearchCameraDecision` with single-task coalescing.
  - `Sources/Design/{ExplorerView,SearchContents,PlaceDetailView}.swift`: Top-center `"Search this area"` pill preserving current viewport, conditional `"In this area"` / `"Further away"` grouping only when distant outliers exist, `"Places at this location"` compact cluster list, `"Search wider area"` empty-state action, carousel stepping without unnecessary zoom resets, provider-switch cancellation, and tightened horizontal swipe angle in `PlaceDetailView`.
  - `Sources/Navigation/NavigationEventLog.swift` & `Sources/Design/NavigationDiagnosticsView.swift`: Anonymized `RuntimeHealthSnapshot` (80-transition circular buffer, zero PII) + full Search Diagnostics section & JSON export.
  - 26 new 1:1 EN/CS localization keys, `Tests/V633MapRenderingAndMarkersTests.swift`, and updated `UITests/ReleaseSmokeTests.swift`.

### Checkpoint 4 & Build Verification (`5aba28e` → `4ff29eb`)
- **Version:** `1.5.6` build `17` in `project.yml`.
- **Fast IPA Build:** [Run 47185765403](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403) **succeeded** on compiled commit `4ff29ebcb37ec45286c343819d937fc5a6319694` (after fixing the exit-65 nested `$0` closure compile error from run [47183140495](https://github.com/Brabal01/nova-maps-ios/actions/runs/47183140495) in `SearchCameraController.swift:162`, plus aligning `V633CrashStabilityTests` initializers and `SearchViewport.nearby` minimum span).
- **Direct IPA Artifact (`UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`):** [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403/artifacts/15766070319) (`NovaMaps-v1.5.6-SideStore.ipa`, 3,602,029 bytes).
- **Next step:** Run manual Variant A `Full Verification` (`run_release_smoke: true` and/or `test_filter: NovaMapsTests`) and complete iPhone 14 physical stability & Search 3.0 field acceptance.
