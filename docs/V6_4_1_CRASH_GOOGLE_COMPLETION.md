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
- **Fast IPA Build [47208608961](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961): succeeded** at `ae21e572ce0f8ff109816171ccd076a6ef0b6a06` (compile, Release SideStore ARM64, package, `validate-ipa.py`).
- Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961/artifacts/15775068828), `3,655,808` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- Physical iPhone 14 result: pending owner test.
- Automated tests: build 21 adds `V641RoutingRendererRecoveryTests` and updates `TrafficRenderingEngineTests`, `GlobalTrafficAndRenderingV62Tests`, `V633CrashStabilityTests`, `V64RoutingRecoveryTests`. They require a manual targeted `Full Verification`.

### 3.4 Physical iPhone 14 acceptance checklist (build 21)

1. Install `NovaMaps-v1.6.1-SideStore.ipa` (Fast IPA artifact) via SideStore or LiveContainer.
2. Launch, search `Santovka` or `Galerie Santovka`, open the place detail, tap **Trasa / Directions**.
3. Confirm the route planner opens, the route calculates, and the route is drawn as a solid blue line with a darker casing.
4. Close the planner and repeat steps 2-3 three times.
5. Start navigation and confirm the route stays drawn while driving guidance runs.
6. Toggle the map style to satellite and back; confirm the route re-renders without a crash.
7. If the app terminates, reopen it and read **Settings -> Navigation diagnostics -> Crash breadcrumbs**. Record every stage after `route.calculate.ready`.

## 4. Checkpoint 2 - Google Places completion & native traffic (build 24)

**Build history:** build `22` (`709a889`) failed to compile ([47211826540](https://github.com/Brabal01/nova-maps-ios/actions/runs/47211826540)): an untyped heterogeneous `JSONSerialization` literal. Build `23` (`19ff43c`) fixed that but still failed ([47212970460](https://github.com/Brabal01/nova-maps-ios/actions/runs/47212970460)) at `GooglePlacesParser.swift:237`: `'Any' is not convertible to 'String'` (`block[0] as String` instead of a conditional cast). Both builds produced no IPA. Build `24` adds the conditional cast and is the shipping attempt. A Fast IPA failure now writes its compiler errors into the run summary for anonymous diagnosis.

### 4.1 Google data actually extracted from the public search response

The parser now reads, per place, from the same single response already used for search:

| Field | Source shape | Status |
| --- | --- | --- |
| Feature ID, place ID, CID | feature block + `placeid=` link | supported |
| Name, address, coordinates, category | place array | supported |
| Rating, review count | rating block (score at `n-2`, count at `n-1`) | supported |
| Phone | `[national, [[national,..],[international,..]], .., "tel:.."]` block | supported |
| Website | first non-Google https URL | supported |
| Weekly opening hours + timezone | day block `[name, ISO weekday, date, [range]]` | supported |
| Localised open/closed status | provider text | supported |
| Editorial description | `[[text], [report URL]]` block | supported |
| Accessibility / amenities | `/geo/type/...` feature blocks | supported |
| Price level | `€`/`$` token | supported |
| Hero photo | first `googleusercontent` URL | supported |
| Photo gallery (up to 50 per page) | `hspqX` gallery RPC (`batchexecute`) | supported, optional |
| Review text | requires Google's authenticated page/hidden WebView | **not supported** |
| Popular times | absent from anonymous replies | **not supported** |
| Live busyness | absent from anonymous replies | **not supported** |

No field is invented. Missing data stays absent and the detail view shows only sections that exist.

### 4.2 Photo gallery

- `GooglePlacesClient.photos(featureID:count:cursor:)` posts the gallery RPC with the map diversion context header the web client itself sends. One page is fetched when a Google place opens, never for search results.
- Response is chunked JSON (`)]}'` + length-prefixed rows); the `wrb.fr`/`hspqX` data row is decoded and photo entries read from `[0][i][6][0]`, date from `[0][i][21][6][8]`.
- Photographs are resized by URL suffix: `=w440-h300` thumbnails in the carousel, `=w1200-h900` in the existing full-screen lightbox.
- Memory-only cache for 10 minutes, 32 entries, cleared on process exit. No disk cache, no backup, no export.
- Cancellation is keyed to the selected place; a late page is discarded when the place changed.
- A failure marks only the photo section unavailable. Search, metadata and routing keep working.

### 4.3 Provider status and diagnostics

`GooglePlacesStatusStore` records `idle/selected/connecting/active/empty/unsupported/unavailable/restricted/fallback`, sanitised counters (requests, successes, empty, restricted, transport failures, parser failures, records parsed, results converted, photo requests/successes) and the fallback provider. It is shown in the search results header and in Settings -> Navigation diagnostics. Fallback results are never labelled as Google.

### 4.4 Duplicate-free batches

- `HybridPlaceSearchProvider` already returns the Google batch as authoritative and falls back only when Google fails or is empty.
- `GooglePlacesPlaceSearchProvider.deduplicated` collapses repeats by place ID, then feature ID, then normalised name + quantised coordinates. Different branches (different place IDs) and different businesses in the same building stay separate.
- `PlaceResult.unique` is applied to the Google batch and never merges across the licence-isolation boundary.
- Fallback results replace the batch; a recovered Google batch never mixes with stale Apple/Photon results.

### 4.5 Native traffic bands

- `RouteMapContent.appendDrivingBands(routeID:paints:)` turns each sliced congestion segment into its own `Path` with style `.trafficBand(severity:)` and the traveled prefix into `.traveled`.
- IDs are deterministic (FNV-1a over route + leg + segment), so identical paint produces identical paths and no overlay churn. Only the traveled prefix changes per GPS tick; casing, fill and bands keep their overlay identity.
- Rendering is native `MKPolylineRenderer` only: bands use `severity.overlayColor`, width `9.5` (covers the 8.5 fill edge to edge), butt caps, `zRank 2` between fill and traveled.
- Traffic data pipeline, diagnostics and provider attribution are unchanged; no segment is fabricated.

### 4.6 Verification state (build 24)

- Build `22` failed: untyped heterogeneous `JSONSerialization` literal in the gallery request.
- Build `23` failed: `block[0] as String` in `features` is not a valid downcast from `Any`; replaced with `guard let ... as? String`.
- **Fast IPA Build [47215582150](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150): succeeded** at `48aaf21c52183602470ead0dd807a71b7bc55071` (compile, Release SideStore ARM64, package, `validate-ipa.py`).
- Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150/artifacts/15779739758), `3,759,442` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- `NovaMaps-v1.6.1-SideStore.ipa` validated against `project.yml` (version `1.6.1`, build `24`).
- Automated tests: `V641GooglePlacesCompletionTests` (metadata extraction, hours decision, photo RPC parameter/response, dedup by place ID, typed record propagation, native band identity and rendering, traveled-only replacement). Full Verification is manual.
- Reviews, popular times and live busyness are documented limitations, not implemented and not simulated.

## 5. Next step

Record the build 22 Fast IPA, hand the routing checklist to the iPhone 14, and keep the Google provider experimental until its availability and permitted usage are verified in the field.
