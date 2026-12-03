# Nova Maps V6.4.1 - Driving Renderer Recovery, Google Places Completion & Duplicate-Free Search

## 1. Baseline

- **Branch:** `feature/v6-4-1-crash-google-places-completion` (branched from `feature/v6-4-routing-search-google-places` at `d56b57d81ea17fa2e98a8ca7bdb86493508d15ec`).
- **Previous release:** `1.6.0` build `20`, installed IPA built from `3f627d5`.
- **Target release:** `1.6.1`, builds `21` (routing recovery) and `22` (Google Places + native traffic).
- **Physical evidence:** the iPhone 14 diagnostics reported the 2026-12-03 22:09 session ended abnormally with the trail
  `app.launch` -> `route.planner.open.begin` -> `route.planner.open.end` -> `route.calculate.begin` -> `route.calculate.ready` -> `route.renderer.create.driving`.
- No `.ips` report has been supplied. No root cause is claimed as confirmed until build 21 is reproduced on the device.

## 2. Approved decisions (V6.4.1 Grill Me, closed)

| # | Decision |
| --- | --- |
| Q1 | Build 21 renders the driving route with two standard native `MKPolylineRenderer` overlays (casing + solid blue fill). No custom `draw`, no transparency layers, no custom masking. Traffic bands are temporarily suppressed. |
| Q2 | `SegmentedDrivingRouteRenderer` is removed from the application target. Git history preserves it. No user-facing toggle. No reintroduction without new evidence and explicit owner approval. |
| Q3 | Traffic is restored in build 22 with native `MKPolylineRenderer` overlays only (base, casing, orange/red/dark-red bands, gray traveled). No hollow route, no parallel rails, no blue centre inside a colored band. |
| Q4 | Google photographs are displayed from an authorized response with explicit Google + photographer attribution, memory only, lazy thumbnail loading, bounded decoding, full-screen gallery and cancellation on place change. Photo availability stays independent from Google search availability. |
| Q5 | Google details come first from the existing search response (no second endpoint). Every supported field present in the payload is extracted, typed and displayed. Review text is best effort; a details endpoint is investigated only if the payload truly lacks it. |
| Q6 | Build 21 is pushed and its Fast IPA allowed to finish. Build 22 follows without waiting for the physical device result but keeps the native renderer. Owner dispatches targeted verification manually. |

## 3. Checkpoint 1 - Driving renderer recovery (build 21)

### 3.1 What changed

- **Removed custom drawing:** `Sources/Map/SegmentedDrivingRouteRenderer.swift` is deleted from the target. The `DrivingRoutePaint` value model moved to `Sources/Map/DrivingRoutePaint.swift` so the traffic pipeline (slicing, deterministic segment identity, diagnostics) is unchanged.
- **Removed the second custom renderer:** `TranslucentTrafficCorridorRenderer` (custom `beginTransparencyLayer(auxiliaryInfo:)` + `.copy` stroke, used by the Apple native traffic corridor fallback) is also gone. The corridor now renders as a native casing polyline plus a native translucent blue fill polyline.
- **Overlay decomposition:** `RouteOverlayManager.needsCasing` now returns `true` for `.driving` and `.selectedTrafficCorridor`, so every driving leg registers a casing polyline and a fill polyline. `renderer(for:)` returns plain `MKPolylineRenderer` for both, styled to the existing `RouteStyleSpec` widths and colours.
- **No traffic-band styling in build 21:** `DrivingRoutePaint` is still computed by `RouteFlow` and `NavigationScreen`, still drives `diagnostics.trafficSegmentCount`, and is no longer consumed by a renderer. Documented visual limitation: measured congestion colours are not painted in build 21.
- **Narrower breadcrumb trail:** `route.renderer.native.begin`, `.casing`, `.fill`, `.end`, `route.overlay.add.begin`, `.end`, `route.camera.apply.begin`, `.end`. `route.renderer.create.driving` was removed with the renderer it described. The trail now separates renderer creation, overlay registration and the route camera write, so a next failure is attributable.

### 3.2 Why the native path is expected to be safe

- MapKit owns `createPath`, tile clipping, stroke tessellation and the drawing context; the app supplies only an `MKPolyline` and four renderer properties.
- No route code path calls `point(for:)` or `rect(for:)` outside MapKit's own drawing pipeline, no transparency layer exists, and no device-space allocation is derived from `1 / zoomScale`.
- A failure with the native path would therefore move the investigation to overlay registration, the route camera write, or MapKit itself - exactly the next breadcrumb segments.

### 3.3 Verification state

- Local build: not possible on the Windows host (no Xcode). Compilation and packaging run on GitHub Actions.
- Fast IPA for build 21: pending push.
- Physical iPhone 14 result: pending owner test.
- Tests updated: `TrafficRenderingEngineTests`, `GlobalTrafficAndRenderingV62Tests`, `V633CrashStabilityTests`, `V64RoutingRecoveryTests`; new `V641RoutingRendererRecoveryTests`.

### 3.4 Physical iPhone 14 acceptance checklist (build 21)

1. Install `NovaMaps-v1.6.1-SideStore.ipa` (Fast IPA artifact) via SideStore or LiveContainer.
2. Launch, search `Santovka` or `Galerie Santovka`, open the place detail, tap **Trasa / Directions**.
3. Confirm the route planner opens, the route calculates, and the route is drawn as a solid blue line with a darker casing.
4. Close the planner and repeat steps 2-3 three times.
5. Start navigation and confirm the route stays drawn while driving guidance runs.
6. Toggle the map style to satellite and back; confirm the route re-renders without a crash.
7. If the app terminates, reopen it and read **Settings -> Navigation diagnostics -> Crash breadcrumbs**. Record every stage after `route.calculate.ready`.

## 4. Next step

Complete build 21 commit, push, Fast IPA, and record the artifact link. Then continue with Milestone B (Google functional audit), Milestone C (metadata/photos/reviews), Milestone D (duplicate-free batches) and the native traffic bands for build 22.
