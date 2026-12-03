# Nova Maps V6.4 — Routing Crash Fix, Search Recovery & Native Google Places

## 1. Baseline

- **Branch:** `feature/v6-4-routing-search-google-places`
- **Branched from:** `feature/v6-3-3-stability-search-experience` at `511c6f35fac191c5ea70b6a5d740fa2642c6d68f`
- **Previous IPA commit:** `4ff29ebcb37ec45286c343819d937fc5a6319694` (`1.5.6` build `17`, Fast IPA [47185765403](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403))
- **Target release:** `1.6.0` (builds `18`, `19`, `20` for checkpoints 1–3), minimum iOS `18.0`, SideStore/LiveContainer compatible.
- **Physical crash report:** still not supplied. No root cause is claimed as physically confirmed; every hypothesis below is labelled as such until the `.ips` report or a field reproduction confirms it.

### Field symptoms reported for V6.3.3

1. The app terminates after selecting a place and tapping **Trasa / Directions** (P0).
2. Search still zooms the map out excessively (P1).
3. Search result quality is insufficient (P2).
4. Google Places is still not implemented (P3).

## 2. Approved decisions

### Round 1 (closed)

| # | Decision |
| --- | --- |
| Q1 | Investigate and adapt the Kite Maps / Vela Maps approach; no mandatory API key, Cloud project, billing account or Google SDK. |
| Q2 | Owner dispatches `Full Verification` manually in the GitHub UI. No PAT, no `gh`, no workflow-file changes. |
| Q3 | Proceed with crash diagnosis immediately; add persistent breadcrumbs; treat causes as hypotheses until confirmed. |
| Q4 | Three planned checkpoints (A; B+C; D+E), each independently buildable with an increasing build number. |

### Round 2 (closed)

| # | Decision |
| --- | --- |
| Q1 | **Clean-room native Swift implementation.** Kite/Vela are behavioural references only. No GPL code copied. Nova Maps keeps its current licensing status. |
| Q2 | Never fabricate Google consent cookies, never bypass consent/CAPTCHA/auth/rate limits. Provider becomes unavailable and falls back to Apple + Photon. |
| Q3 | Single `MapCameraCoordinator` with explicit camera authority and generation-based invalidation; all `MKMapView` camera mutations go through it; integrate incrementally. |
| Q4 | Preserve the current camera only when its scale suits the intent; a country/continent viewport must never block a local zoom-in; validate the final visible region and correct at most once. |
| Q5 | Google data only in a short-lived memory cache (~10 min), no disk, no backups, no exports, no diagnostics payloads; explicit attribution; keep "Open in Google Maps". |

## 3. P0 — Directions crash investigation

### 3.1 What was ruled out by tracing the real path

The synchronous production path was traced end to end:

`PlaceDetailView.actionBar` → `onRoute` → `ExplorerView.openRoutePlanner(destination:)` → `RouteFlow.open` → `RoutePlanningSession.open/start` → `RoutePlanningEngine.calculate` → `CompositeRoutingProvider.options`.

Findings:

- **No force unwrap, `try!`, `as!`, `precondition` or `fatalError`** exists on this path. The only `fatalError` calls in the app are five `required init?(coder:)` bodies that are never reached.
- `Dictionary(uniqueKeysWithValues:)` is gone from the app; both former sites use `uniquingKeysWith`.
- `RouteWaypoint(selection:)` is safe for Apple items, Photon/OSM results, saved pins and dropped pins: `reference` and `point` are optional and every consumer guards them.
- `CompositeRoutingProvider` converts per-leg errors into `RouteFailure`; it never terminates the process.
- `openRoutePlanner` itself does not touch the map camera or any renderer.

### 3.2 Confirmed structural defects (fixed in Checkpoint 1)

| ID | Defect | Effect |
| --- | --- | --- |
| **P0-1** | `SegmentedDrivingRouteRenderer.render` inflated the MapKit tile by `casingWidth = 13 / zoomScale` and passed it to `context.beginTransparencyLayer(in:)`. At `zoomScale ≈ 1e-3` that rect is inflated by ~13 000 map points per side. | CoreGraphics can reserve a backing store for the inflated rect instead of the visible clip → multi-GB allocation / `CGBitmapContextCreate` failure / jetsam. **Primary crash hypothesis** (fires the first time the `.driving` overlay paints, i.e. immediately after tapping Directions). |
| **P0-2** | `MapGeometrySafety.safeMapRect` validated finiteness but never clamped the result to `MKMapRect.world`; the antimeridian unwrap in `RouteCameraController.fit` can produce `origin.x < 0`. | `setVisibleMapRect` raises `NSInvalidArgumentException` for an out-of-world rect. **Secondary crash hypothesis.** |
| **P0-3** | `ExplorerView.openRoutePlanner` left `map.selection` focused (`followsSelection == true`). | `MapCanvas.viewportChanged` re-focused the **place** 210 ms after any layout change, overriding the route camera. Non-fatal, but a real broken transition. |
| **P0-4** | `.onChange(of: panel)` re-focused the selection whenever the detent changed, even while the planner was open. | Same as P0-3 through a second path. |
| **P0-5** | `.onChange(of: routes.session.camera?.id)` mutated `map.tracking` synchronously inside a view-update callback. | SwiftUI `AttributeGraph` re-entrancy risk ("modifying state during view update"). |

### 3.3 Fixes applied

- **Renderer:** the transparency layer rect is now `tile.intersection(context.boundingBoxOfClipPath)` (falling back to MapKit's own `mapRect` when no clip box exists), with finite/positive validation. Traffic and travelled bands are clipped by the same layer rect. The casing stroke remains unbounded but is always clipped by CoreGraphics, so it cannot allocate a large layer.
- **Geometry:** `safeMapRect` caps the target size to `MKMapRect.world` and shifts the origin back inside the world while preserving the requested size.
- **Planner transition:** `openRoutePlanner` now stops selection focus, installs `currentPosition`/`isOffline` **before** `routes.open`, and refuses a second invocation within 1.5 s while the newly opened planner is still `.editing`/`.loading`/`.waitingForLocation` (rapid double-tap guard).
- **Panel callback:** while `routes.isOpen`, detent changes only drive the route overview and never re-focus the place.
- **Tracking callback:** deferred to the next main-actor turn.

### 3.4 Diagnostics

`CrashBreadcrumbs` (`Sources/Navigation/CrashBreadcrumbs.swift`) persists a bounded (64-entry) trail of fixed stage identifiers in `UserDefaults`, rotates it at launch and exposes the previous launch trail in **Settings → Navigation diagnostics → Crash breadcrumbs**. Stages recorded for this milestone:

`app.launch`, `route.planner.open.begin`, `route.planner.open.end`, `route.calculate.begin`, `route.calculate.waitingForLocation`, `route.calculate.ready`, `route.calculate.partialFailure`, `route.calculate.cancelled`, `route.calculate.failed`, `route.renderer.create.driving`, `app.terminate`.

No coordinates, queries, place names, identifiers or account data are stored.

## 4. Checkpoint log

### Checkpoint 1 — Milestone A (P0 routing crash recovery)

- **Version:** `1.6.0` build `18`.
- **Status:** committed at `01bf1c26b734278a2493d880372d8005166d2c12`; Fast IPA Build [47192291219](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219) **succeeded** (compile, package, `validate-ipa.py`). Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219/artifacts/15767604138), `3,614,692` bytes, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Changed files:** `Sources/Map/SegmentedDrivingRouteRenderer.swift`, `Sources/Map/MapGeometrySafety.swift`, `Sources/Map/RouteOverlayManager.swift`, `Sources/Design/ExplorerView.swift`, `Sources/Design/NavigationDiagnosticsView.swift`, `Sources/Routing/RoutePlanningSession.swift`, `Sources/AppCore/NovaMapsApp.swift`, `Sources/Navigation/CrashBreadcrumbs.swift` (new), `Tests/V64RoutingRecoveryTests.swift` (new), `UITests/V64DirectionsFlowUITests.swift` (new), both `Localizable.strings`, `project.yml`.
- **Tests added:**
  - `V64RoutingRecoveryTests` — world clamping of `safeMapRect`, rejection of non-finite/negative input, explicit maximum span, renderer paint at country zoom and with degenerate geometry, `RouteWaypoint` from every selection kind, repeated planner open/close, idempotent cancel, breadcrumb rotation/bounding.
  - `V64DirectionsFlowUITests` — real production flow with deterministic fixtures: search result → place detail → Directions → planner → route preview → back to map, repeated three times.
- **Executed tests:** none locally (Windows host, no Xcode). All verification runs on GitHub Actions.
- **Remaining hypotheses:** P0-1 and P0-2 stay hypotheses until the `.ips` report or a field reproduction confirms them.

### Checkpoint 2 — Milestones B + C (camera authority + search camera/relevance)

- **Version:** `1.6.0` build `19`.
- **Status:** implemented, awaiting CI and field verification.
- **New file:** `Sources/Map/MapCameraCoordinator.swift`.
- **Camera authority (B3):** `MapCameraCoordinator` defines the seven contexts (`browse`, `userTracking`, `searchResults`, `selectedPlace`, `routePlanning`, `activeNavigation`, `maneuverPreview`). Every context change rotates a generation token; writers must re-check `isCurrent(_:for:)` immediately before touching the map. `MapEngine.CameraCommand.Action` now declares the authority it competes for (`.focus` → `selectedPlace`, everything else ungated because it is explicit/teardown). `MapCanvas` gates the engine command, the search fit, the route fit and the 210 ms viewport re-focus through it. `ExplorerView` claims `.routePlanning` when the planner opens and resets on close / new search.
- **Rendered-viewport cap (B6):** `SearchCameraController.apply` now computes MapKit's edge-padding inflation (`bounds / usable bounds`, ~1.86× with the results panel settled) and divides the minimum/maximum span by it *before* `setVisibleMapRect`. The cap therefore applies to what the user actually sees. `verifyRenderedSpan` reads the resulting `map.region`, records it in diagnostics, and performs **at most one** non-animated correction when the rendered span still exceeds the cap by >8% and the authority is still current.
- **Strong title matching (C1/B5):** `SearchIntentParser.isStrongTitleMatch` treats whole-token containment and singular/plural forms as strong (`"Galerie Šantovka"` for `"Šantovka"`, `"Lidl Olomouc"` for `"Lidl"`, `"McDonald's Praha"` for `"mcdonalds"`). Prefix-only matching previously marked these ambiguous, which suppressed auto-selection and left the camera untouched. `refine()` now uses the same predicate for the local-chain promotion.
- **Tests added:** `V64CameraAndSearchRecoveryTests` — Šantovka with and without diacritics, local chain from country zoom (Prague branch must not drag the camera), explicit distant place, manual pan during load, edge-padding inflation, applied rendered span via a real `MKMapView`, authority invalidation, `visibleSpanMeters`, strong-title matching.
- **Still open:** the diagnostics panel does not yet surface the coordinator's active authority / rendered span (Milestone G); the boot viewport intentionally remains wide.

### Checkpoint 3 — Milestones D + E (Google Places + release)

- **Version:** `1.6.0` build `20`.
- **Status:** committed at `3f627d5`; Fast IPA [47196334215](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215) **succeeded**. Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215/artifacts/15769917920), `3,664,938` bytes, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **New files:** `Sources/Search/Google/GooglePlacesClient.swift`, `GooglePlacesParser.swift`, `GooglePlacesProvider.swift`.
- **Clean-room client (Q1):** the request parameter is built independently (`!1s…!4m8!1m3!1d…!2d…!3d…` instead of the reference template) and was verified to return data: `Šantovka` → 200, 19 KB, 8 feature IDs, `Galerie Šantovka` present with coordinates and rating. No GPL code was copied; Nova Maps keeps its licensing status.
- **No fabricated consent (Q2):** the client sends no cookies, never solves or bypasses a consent wall, CAPTCHA or authentication. A consent page, HTML page, 401/403 or 429 marks the provider `restricted`/`unavailable`, and the caller falls back to Apple + Photon with the query and geographic context preserved.
- **Stability (D9):** 12 s timeout, ephemeral `URLSession` (no cookie store, no disk cache), 450 ms minimum request interval, three-failure circuit breaker with 60 s cooldown, shape-based JSON parsing with no force unwraps and no positional constants, `nil` for every field that was not present.
- **Architecture (D5):** `GooglePlacesPlaceSearchProvider` implements the existing `PlaceSearchProvider` and `NearbyRouteSearchProvider`. `HybridPlaceSearchProvider` gained a `google` dependency and a `.googlePlaces` branch for both suggestions and results, with automatic fallback. No parallel search or navigation engine was added.
- **Selection:** `PlaceSuggestionToken.google` carries coordinates, so tapping a Google suggestion resolves instantly through `PlaceSelectionCoordinator` without a second request.
- **Data model:** `PlaceProviderKind.googlePlaces` (already reserved, `requiresLicenseIsolation == true`) is kept. Google content is memory-only, never written to `LocalLibrary`, exports or diagnostics, and no photos/reviews are fabricated when absent.
- **Fields actually available from the sampled payload:** name, address/subtitle, coordinates, feature ID, `place_id` (when Google includes it), rating, review count, website, category, open/closed text. **Not available:** phone, photos, full review text, popular times — these stay `nil` and are not simulated.
- **Settings:** a fourth provider option, labelled *Google Places (experimental)*, with an explicit note that it uses the public Google Maps place search with no account, key or billing and falls back automatically.
- **Diagnostics (G):** `RuntimeHealthSnapshot` now records the active camera authority, the reason for the last camera move, and the requested vs. **rendered** span, shown under Navigation diagnostics.
- **Tests added:** `V64GooglePlacesTests` — observed record shape, HTML/consent/malformed rejection, missing-coordinate rejection, duplicate feature IDs, request parameter construction and clamping, mapping into `PlaceResult` with licence isolation, Czech/English category mapping, bounded span conversion, instant Google suggestion selection.
- **Known limitation:** Google autocomplete uses the same search endpoint with a small span instead of the separate suggestion endpoint, which keeps the client independent but issues slightly heavier requests. Phone and photo metadata are not requested.

## 5. Google Places — established facts

Prototype measurements (no key, no account, no cookies) from a Czech network:

| Query | HTTP | Observed data |
| --- | --- | --- |
| `Šantovka` (Olomouc) | 200 | Galerie Šantovka, Polská 1, 779 00 Olomouc 9, `49.5871442 / 17.2576986`, rating 4.4, 16 377 reviews, website, `place_id ChIJm_k3UGJOEkcRWqhpHadLJuk`, feature ID, photos, open status |
| `Lidl Olomouc` | 200 | 56 feature IDs, 41 photos, coordinates |
| `Eiffel Tower` | 200 | 29 feature IDs, global result |
| `Šant` (autocomplete) | 200 | place suggestions + query suggestions |

- No bot wall, no CAPTCHA, and **no consent cookie pre-seeding was required**; the client therefore never fabricates consent.
- The response shape differs from the paths published in the reference projects (the documented `root[64]` results node was empty in the sampled responses), so parsers must be written against observed payloads and validated by fixtures, never copied.
- A successful HTTP response is **not** evidence of permission to integrate the content. The provider stays experimental, independently selectable and never default until availability, authorized usage and stability are verified.

## 6. Search camera — established facts (input for Checkpoint 2)

- There are **five independent camera writers** and no authority: `MapEngine.command`, `searchCameraDecision`, `RouteCameraRequest`, `NavigationCameraFrame` and the `viewportChanged` re-focus. `grep` for `CameraAuthority`/`CameraCoordinator` returns zero matches.
- `MapEngine` boots at a **320 km** region, so a `keepCurrent` search decision preserves country scale. The reported "extreme zoom-out" is therefore frequently **a zoom-in that never happened**.
- `maximumSpanMeters` is applied to the `MKMapRect` **before** `edgePadding`; with the results sheet settled (~310 pt bottom padding) the rendered span is **~1.86×** the cap.
- `SearchCameraController` returns `keepCurrent` for `manualPanDuringLoad`, `searchThisArea`, `noResults`, `ambiguousClusters`, `alreadyVisibleInViewport` and `noLocalMatchPreservedCamera`; these are the outcomes that leave a country-scale viewport untouched.
- `regionOrCountry` is the only unbounded branch (`maximumSpanMeters: nil`).

## 7. Next step

Checkpoint 3: implement the experimental Google Places provider (clean-room Swift client, memory-only cache, no fabricated consent, automatic Apple + Photon fallback), surface the camera authority / rendered viewport / Google availability in diagnostics, complete the targeted regression suite, and produce the final IPA.
