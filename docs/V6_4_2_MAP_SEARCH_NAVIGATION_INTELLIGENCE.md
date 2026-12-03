# Nova Maps V6.4.2 - Map Search Experience 4.0, Roundabout Intelligence 3.0 & Navigation Polish

## 1. Baseline

- **Branch:** `feature/v6-4-2-map-search-navigation-intelligence`
- **Branched from:** `feature/v6-4-1-crash-google-places-completion` at
  `3bd213d98c030e54784dd51db5289a34b88d05dd` (clean tree, matching `origin`).
- **Previous shipping IPA:** commit `48aaf21`, Fast IPA
  [47215582150](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150),
  `1.6.1` build `24`.
- **Target release:** `1.6.2` build `28`, `NovaMaps-v1.6.2-SideStore.ipa`.
  (Builds `25`–`27` were successful intermediate Fast IPAs; build `28` is the final artifact.)
- **Runtime status:** the previous Fast IPA ran Release compile + packaging only. Automated tests
  remain `NOT RUN` until the owner dispatches `Full Verification`. No physical-device claim is made
  by this document.
- **Google Places:** excluded from this milestone. The experimental provider remains isolated,
  non-default and untouched except for shared build/version changes.

## 2. Approved Grill Me decisions (closed)

| # | Decision |
| --- | --- |
| Q1 | Keep the documented Apple/MKDirections data boundary. Apple roundabouts improve through multilingual instruction parsing only. OSRM/Valhalla keep independent topology verification, including late-arriving topology updates. No Apple-route/OSM association, no angle-only ordinals, no automatic provider switch. Apple stays the default provider. |
| Q2 | Restore narrow, opt-in place enrichment **only** for Photon results carrying a verified OSM type and ID. Exact-object lookup, no name/proximity guessing for Apple places, default OFF, explicit Settings toggle, on-demand when a detail opens, 30-minute bounded cache, cancellation, pacing, attribution, safe missing/deleted-object handling. Wikimedia imagery only through verified entity tags. |
| Q3 | Automatically present search results on the map. Account for the settled bottom panel. Allow at most one layout-aware corrective camera operation per search batch or settled presentation transition. Preserve search zoom caps, camera authority and manual interaction. Never refit on every drag. Selected pins focus inside the unobstructed map area. Opening a detail never removes the other search results. |
| Q4 | Temporarily suppress native Apple basemap POIs while the application search-result layer is visible. Restore the stored `showPOIs` preference when leaving search. Search markers stay visible independently of that preference. |
| Q5 | Cache-first predictive topology prefetch during active OSRM/Valhalla driving navigation only: existing 20-second pacing, in-flight reuse, bounded memory, cancellation after reroute, no planning requests, no Apple association. The ordinary GPS-based Road Intelligence pipeline stays enabled for traffic lights, STOP signs and railway crossings. |

## 3. Audit findings that drive the implementation

### 3.1 Search markers

- The production path is `SearchEngine.run` -> `ResultBatch` -> `ExplorerView.searchPlaces` ->
  `MapCanvas` -> `SearchMapMarkers.update` -> `MKMarkerAnnotationView`.
- `ExplorerPresentation.showsSearchMarkers` already keeps markers visible while a search-origin
  place detail is open, and route planning deliberately hides them.
- The weak points found by inspection:
  1. The search camera write can happen before the results sheet's final bottom inset reaches
     `MapCanvas`; fitted markers can land under the panel.
  2. `SearchMapMarkerLayout.selectVisible` and `assignVisibleLabels` use the full map bounds and do
     not subtract the panel/top overlay. Labels can be accepted behind the sheet or over chrome.
  3. Ordinary search presentation still exposes a manual "Show on map" action and a middle list;
     the map is not consistently the primary surface.
  4. Marker labels use only an estimated fixed width and no panel-aware priority.
- The existing viewport selection, clustering, stable IDs and diff updates are retained rather
  than rebuilt.

### 3.2 Roundabouts

- Apple `MKDirections` exposes no structured exit number; `RouteManeuver.exitNumber` is nil for
  Apple steps. Apple ordinals can only come from the localized instruction text.
- `ManeuverResolver` already parses several languages, but its roundabout instruction gate is
  anchored to specific sentence openings and the numeric parser can treat a road number followed
  by the word "exit" as an ordinal.
- Topology is used by `RouteGeometryIndex.resolvedRoundabout` only for OSRM/Valhalla, as required by
  the licensing boundary.
- `RoundaboutResolver.countExit` requires a uniquely traceable directed ring, a unique approach
  match and a unique departure match. Ambiguity intentionally returns `nil`.
- Topology may arrive after the maneuver is first presented; `NavigationSession.receive` re-applies
  `presentedManeuver` on every fix, and planning previews resolve against cached topology.

### 3.3 Road Intelligence

- The GPS-derived tile already includes `highway=traffic_signals`, `highway=stop` and
  `railway=level_crossing` in the single Overpass query.
- Objects are extracted only along the matched way and a direction-consistent forward corridor,
  deduplicated within 18 m, and excluded on bridges/tunnels/non-zero layers.
- Road-object annotations are appended only for driving navigation and Free Drive.

### 3.4 Native traffic

- V6.4.1 removed `SegmentedDrivingRouteRenderer` and the custom transparency corridor renderer.
  All route drawing uses standard `MKPolylineRenderer`.
- Congestion bands are native overlays at width `9.5` over an `8.5` fill inside a `13` casing;
  traveled route uses the same band width. Planning and active navigation share the same paint
  pipeline.

## 4. Implementation plan and milestone order

1. **Search production path and automatic presentation** - usable-map geometry, automatic compact
   results, panel-aware markers/labels, POI suppression, camera correction and lifetime.
2. **Search panel and transitions** - compact result summary, list/map synchronization, horizontal
   browsing, Search this area, planner return and navigation start.
3. **Roundabout Intelligence 3.0** - multilingual ordinal parser hardening, topology counter
   robustness, prefetch, capability UI and diagnostics.
4. **Road Intelligence verification** - end-to-end checks and targeted tests for signals, stops and
   crossings.
5. **Native traffic verification** - overlay ordering, full-width bands, stable identity and
   regression tests.
6. **Apple/OSM place details** - exact-ID Photon enrichment, typed attributes, opening-hours
   limitation handling and detail hierarchy.
7. **Performance, stability, tests and final IPA** - build 28, Fast IPA, documentation and handoff.

## 5. Physical iPhone 14 acceptance checklist (build 28)

1. Install `NovaMaps-v1.6.2-SideStore.ipa` via SideStore or LiveContainer; confirm version `1.6.2` build `25`.
2. Search `Šantovka` (and `Santovka`): confirm a local focused result, red pin, compact detail, and no country/Europe zoom-out.
3. Search `Lidl`: confirm multiple local branches appear as map pins with names, a compact results summary, and no auto-opened arbitrary first branch.
4. Search `restaurace`, `parkování`, `lékárny`: confirm category pins and map labels; open a result and verify the other result markers stay visible.
5. Pan/zoom into another part of the loaded batch: confirm previously hidden result pins reappear without repeating the network request.
6. Drag the results panel to middle/expanded: confirm results remain above the panel and the camera correction happens at most once.
7. Tap a map pin and a list row: confirm list/map selection stays synchronized, one detail opens, and horizontal swiping advances the pin without a repeated search.
8. Open Directions from a result detail, close the planner: confirm the search result batch, markers and selected-place focus come back.
9. While driving an OSRM/Valhalla route, approach a roundabout: confirm the HUD icon, instruction text and voice all use the same verified exit number; unknown remains blank. Compare Apple/Valhalla/OSRM on representative Olomouc/Prague routes and inspect Settings → Navigation diagnostics → Roundabout summary.
10. Enable Road Intelligence and drive/Free Drive: confirm traffic lights, STOP signs and railway crossings appear early, do not duplicate, dim after passing, and that diagnostics report matched signals/stops/crossings.
11. With measured traffic available, confirm full-width orange/red/dark-red bands sit inside the blue route casing with no blue centre, and the traveled prefix is gray.
12. Enable “OpenStreetMap details for Photon places”, open a Photon result: confirm exact-object hours/phone/website/amenities and attribution; confirm an Apple place triggers no external enrichment. Disable the toggle and confirm no requests.
13. Verify light/dark, standard/satellite/hybrid, 2D/3D, rotation, Dynamic Type and Reduce Motion.
14. Record actual device evidence separately from engineering estimates.

## 6. Current state

- Branch created.
- Version/build set to `1.6.2` / `28` (builds `25`–`27` were intermediate Fast IPAs; build `27` added the manual-gesture guard).
- **Fast IPA build 28:** [run 47228314697](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697) **succeeded** at `e70cfd3c255e1b62afc354c23a0f5edee7e42d4d` (Release SideStore ARM64 compile, packaging and IPA validation).
- **Artifact:** [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697/artifacts/15784652418), `3,868,626` bytes, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`. The artifact contains `NovaMaps-v1.6.2-SideStore.ipa` for version `1.6.2` build `28`.
- Later commits are documentation/UI-test alignment only; the application sources in the documented final HEAD are identical to `e70cfd3`.
- Milestone A–F implementation is in place; CI/device verification is outstanding.
- Next step: commit the manual-gesture correction and UI-test alignment, push, verify Fast IPA build `28`, then hand over the artifact and iPhone 14 checklist.

## 7. Continuous handoff log

### Checkpoint 0 - Branch and decisions

- **Branch:** `feature/v6-4-2-map-search-navigation-intelligence`
- **Commit:** pending.
- **Completed:** recovery audit, Grill Me closure, branch creation, version bump, this document.
- **Changed files:** `project.yml`, this document.
- **Tests executed:** none locally (Windows host, no Xcode).
- **Blockers:** none.
- **Next step:** Milestone A search path changes.

### Checkpoint 1 - Search 4.0, roundabout diagnostics, enrichment, Road Intelligence

- **Completed:**
  - Map-first search: one layout-aware camera correction after the results sheet settles, pan-only
    reveal when every result is behind the sheet, panel-aware marker selection and label collision,
    compact result summary with explicit list expansion, and temporary basemap-POI suppression.
  - Search marker lifetime: markers stay while detail/pager/panel changes; route planning still
    hides them; closing the planner restores the search batch and viewport/selected focus.
  - Roundabout Intelligence: broader multilingual roundabout-phrase detection, stricter numeric
    ordinal parsing (1–12, road numbers rejected), target-node multi-branch resolution, diagnostic
    `countExitResult`, sanitized source/topology/reason diagnostics and aggregate counters.
  - Independent topology prefetch: cache-first OSRM/Valhalla only, 600 m cadence, 3 km horizon,
    disabled for Apple routes and never during planning.
  - Road Intelligence: explicit disabled diagnostics, per-kind matched/passed counts, no change to
    the single GPS-derived Overpass pipeline.
  - Place enrichment: exact Photon OSM identity only, opt-in default OFF, exact-object Overpass
    query (no coordinates/name matching), 30-minute cache, 1 s pacing, cancellation, expanded typed
    amenities and holiday-aware opening-hours limitation.
- **Changed files:** see `git show --stat` at the checkpoint commit. Principal files:
  `ExplorerView`, `SearchContents`, `MapControls`, `MapCanvas`, `SearchMapMarkers`,
  `SearchCameraController`, `MapEngine`, `RouteOverlayManager`, `NavigationManeuver`,
  `RoundaboutResolver`, `RouteGeometryIndex`, `NavigationSession`, `NavigationEventLog`,
  `NavigationDiagnosticsView`, `NavigationRoadIntelligence`, `PlaceEnrichmentService`,
  `OpeningHoursParser`, `PlaceDetailView`, `SettingsView`, both localization files, `project.yml`.
- **Tests added:** `Tests/V642MapSearchNavigationTests.swift` (panel-aware selection/labels,
  roundabout sentence and ordinal forms, unknown-ordinal honesty, holiday hours, exact OSM identity,
  native traffic band identity/width, padding math). Updated `POIDataSafetyTests` and
  `V63SearchAndGlobalMatrixTests` for the new explicit eligibility policy.
- **Tests executed:** none locally. CI has not yet run; Fast IPA compiles only the app target.
- **Limitations introduced/retained:**
  - Apple routes still cannot use OSM topology; an Apple instruction without an ordinal stays
    unknown by design.
  - Turbo and heavily split roundabout rings may remain unresolved rather than guessed.
  - Adjacent congestion bands may show a sub-pixel seam at extreme zoom on public MapKit.
  - No cross-provider live roundabout audit was run from this Windows host; the app exposes the
    counters and the owner must run representative routes on device.
- **Next step:** commit and push the manual-gesture correction and UI-test alignment, verify Fast IPA
  build `28`, then hand over the artifact and iPhone 14 checklist.
