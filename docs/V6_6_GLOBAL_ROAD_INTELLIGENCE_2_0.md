# Nova Maps V6.6 - Search Recovery, Valhalla Intelligence & Global Road Intelligence 2.0

## 1. Baseline

- **Branch:** `feature/v6-6-search-valhalla-global-road-intelligence`
- **Branched from:** `feature/v6-5-navigation-radar-waze-intelligence` at
  `c2bce9731b8d3743dab9f10d25ae16d17368c096` (clean tree, matching `origin`).
- **Previous shipping IPA:** build 32, commit `67559a2`, Fast IPA
  [47237098683](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683),
  `1.7.0` build `32`, artifact `NovaMaps-SideStore-Fast`, automated tests `NOT RUN`.
- **Target release:** `1.8.0`, build `33` (Search & Valhalla recovery) and build `34`
  (complete V6.6), with the next unused increasing build for compilation fixes.
- **Verification state:** no local Xcode on this Windows host. Fast IPA compiles and packages
  only. Automated XCTest/UI verification requires the manual `Full Verification` workflow.
- **Out of scope:** Google Places, Waze, mandatory keys, paid subscriptions and unauthorised
  regional feeds.

## 2. Physical-device feedback

1. **Broken category search from the main search panel.** With the map centred on Olomouc,
   tapping Restaurants or Pharmacies sometimes replaces the committed category search with
   autocomplete rows from Brno and Boskovice. The equivalent upper category strip works better.
2. **Valhalla road references are sometimes wrong or random.** The user's selected Valhalla
   preference must be preserved; Apple remains the default for new configurations.

## 3. Approved Grill Me decisions (closed)

| # | Decision |
| --- | --- |
| Q1 | **Two planned Fast IPAs.** Build 33 fixes search and Valhalla metadata first. Build 34 completes V6.6. Do not push a newer implementation checkpoint while build 33 is compiling. |
| Q2 | **Hard local eligibility for local category/chain searches.** Radius = `clamp(1.25 x visible radius, 10 km, 35 km)`, anchored to the manual map viewport (or a valid user location only for a wide viewport). Apply to list, markers, labels, counts and camera targets. Explicit locality, remote and international searches keep their scope. `Search wider area` must truly widen and bypass the filter. |
| Q3 | **Photon category include filters.** Apple POI category remains primary. Photon uses q-less `include=osm.*` filters with `bbox`, `lat/lon`, a bounded limit, cancellation and deduplication when Apple returns fewer than six usable local results, fails or is unavailable. Photon-only mode uses Photon directly. |
| Q4 | **Typed Valhalla road metadata.** Separate street name, road reference, approach/departure names, exit identifier, interchange name, branch, toward and roundabout ordinal. `exit_name_elements` is never a road reference. Bare numeric references require verified context and are omitted when uncertain. Human name is primary, verified reference is secondary, no duplication. |
| Q5 | **No Valhalla lane guidance claim.** The configured deployment returned no `lanes` with `turn_lanes: true`; keep `laneGuidance: false` and document the tested request/response. Revisit in V6.7. |
| Q6 | **Conservative Global Road Intelligence 2.0 breadth.** Typed attributes/restrictions/signs/fees, critical-restriction presentation, settings and diagnostics, reusing the existing Overpass tile/cache architecture. No new networking engine, no geometry-invented signs. |
| Q7 | **Verified official-source fee model for CZ, SK, AT, DE, PL and HU.** Requirement type, vehicle category, official link and last verification date. No prices, no reseller links, no inference from a missing entry, and no country-level claim presented as a route-specific requirement. |
| Q8 | **No new traffic provider integration** unless a genuinely authorised source is supplied. Preserve Apple traffic, the German Autobahn provider, optional TomTom, OSM Road Intelligence and `RoadAlertStore`. Do not repeat blocked Waze/Google/Czech NDIC/ŘSD investigations. |
| Q9 | **Manual Full Verification remains owner-dispatched** unless the existing GitHub CLI authentication already permits dispatch. Provide branch, commit, workflow link, inputs and targeted filters. Never report compilation as runtime acceptance. |

## 4. Confirmed search findings

- Both category entry points already call `ExplorerView.searchCategory`.
- The upper strip is visible only while `searchFocused == false`; the main panel's Find Nearby
  is tapped while the field is focused.
- `searchCategory` assigns `search.query = category.displayTitle`. The TextField's
  `.onChange(of: search.query)` later calls `SearchEngine.queryChanged` when the focus value is
  still true. `queryChanged` cancels the category request, clears `batch` and `lastQuery`, and
  starts a 260 ms autocomplete. This reproduces the observed distant magnifier rows.
- The defect is a focus-timing-dependent code path, not a ranking defect. The fix separates
  programmatic display-text updates from user typing and makes category submission an explicit
  committed action. No arbitrary delay is used.

## 5. Confirmed Valhalla findings

Live requests: `POST https://valhalla1.openstreetmap.de/route`, `costing=auto`,
`directions_options.language=cs-CZ`, `units=kilometers`; routes Prague -> Brno and
Olomouc -> Brno.

- `exit_name_elements` returned `"Brno-západ"` / `"Brno-východ"` (interchange names). The app
  currently maps them to `signpost.roadNumbers` and displays them as `roadRef`.
- `street_names` returned `["Sokolská", "8A"]`, `["23", "E 461"]`, `["D46", "E 462"]`,
  `["D1", "E 462"]` and `["50"]`. The first element is frequently a route reference, not a
  human-readable name.
- `exit_number_elements` returned actual exit identifiers `190` and `203`.
- `exit_branch_elements` returned `23`, `D46` and `50`; `exit_toward_elements` returned
  destinations such as `Svitavy`, `Brno-centrum`, `Brno` and `Vyškov`.
- Sign elements in the live schema expose only `text` and `consecutive_count`; there is no
  verified `is_route_number` flag in this deployment or in the current documented schema.
- `roundabout_exit_count` is present on maneuver type 26 (enter) and absent on type 27 (exit).
- `directions_options.turn_lanes = true` produced no `lanes` arrays in the tested responses.
- The trip summary exposes `has_toll` and `has_highway`; maneuver `highway` and `toll` flags are
  decoded only when present.

## 6. Confirmed Photon findings

- `osm_tag` without `q` returns HTTP 400; `q` is mandatory for that filter path.
- `q=restaurace&osm_tag=amenity:restaurant&osm_tag=amenity:fast_food&bbox=...` works but biases
  results to names containing "Restaurace".
- `include=osm.amenity.restaurant,osm.amenity.fast_food` without `q`, with `bbox` and `lat/lon`,
  returns real Olomouc businesses including `Kikiriki`, `Hi5h` and `La Boca Grande`.
- A comma-separated `include` list is OR; repeated `include` conditions are AND.

## 7. Implementation plan

### Checkpoint 1 - build 33

1. Separate user typing from programmatic search text; remove focus-gated autocomplete.
2. Add one committed category action used by the upper strip, main panel, Find Nearby, typed
   category, suggestion, history, area search and wider-area search.
3. Add request generations, autocomplete cancellation diagnostics and stale-callback protection.
4. Add adaptive local eligibility, consistent list/marker/camera filtering, empty state and a
   genuinely wider search.
5. Add Photon `include` category retrieval and Apple-first hybrid augmentation.
6. Add typed Valhalla road metadata and signpost interpretation.
7. Add targeted regression tests and fixtures.
8. Produce the build 33 Fast IPA.

### Checkpoint 2 - build 34

1. Typed road attributes, restrictions, access, surface, bridge/tunnel, layer and dimensions.
2. Speed-limit and upcoming-limit honesty, direction awareness and missing-data states.
3. Mapped road signs and critical-restriction presentation.
4. Global road-fee/vignette model with verified CZ/SK/AT/DE/PL/HU official sources.
5. Settings, diagnostics and provider availability.
6. Radar/road-object/traffic regression protection.
7. Documentation and final Fast IPA.

## 8. Test strategy

- Pure unit tests for search intent, local eligibility, Photon URL/filter construction, Valhalla
  decoding, signpost typing, road-reference parsing, display deduplication, provider preference
  preservation and toll/restriction models.
- Production-path SwiftUI callback regression: programmatic text assignment must not invoke the
  user-typing autocomplete path; a late autocomplete callback must not replace a committed batch.
- Deterministic Olomouc fixture: local restaurants plus distant Brno and Boskovice results.
- Representative Valhalla fixtures based on the live response structures above.
- Fast IPA compiles/packages only. Targeted `Full Verification` remains mandatory for runtime
  claims.

## 9. Status log

### 2026-12-04 - Baseline and decisions

- Branch created from `c2bce97`; approved decisions recorded.
- Next step: implement Checkpoint 1 search and Valhalla recovery, add tests, produce build 33.

### 2026-12-04 - Checkpoint 1 implementation

- Search text ownership: the TextField now writes through `SearchEngine.userEditedQuery`; the
  programmatic `.onChange(of: search.query)` path was removed. Category submission assigns the
  display title inside `submitCategory` without invoking autocomplete.
- One committed category action is shared by the upper strip, main panel, typed category,
  category suggestion, history, search-this-area and wider-area actions. Request generations and
  autocomplete cancellation counters are recorded.
- Local eligibility uses `SearchLocalRelevancePolicy` (`clamp(1.25 x visible radius, 10 km,
  35 km)`) and is applied before partitioning, so the list, markers, counts and camera targets see
  the same batch. Wider-area search bypasses the filter.
- Photon category requests use q-less `include=osm.*` filters plus `bbox`; Apple remains primary
  and is augmented below six local results. The verified live examples `Kikiriki`, `Hi5h` and
  `La Boca Grande` are eligible without the keyword in their names.
- Valhalla now separates human names, aliases and verified references; interchange names are typed
  separately; branch references feed `signpost.roadNumbers`; exit identifiers stay in
  `signpost.exitNumber`; approach/current names are separated; unknown maneuver types are honest.
- `RouteValidator` preserves the new metadata through provider normalization.
- Added `V66SearchRecoveryTests`, `V66ValhallaMetadataTests` and `V66CategorySearchUITests`.
- **Build 33 Fast IPA:** [run 47306541936](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936)
  succeeded at `d4274b3`. Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936/artifacts/15826684339),
  `3,991,449` bytes, digest
  `sha256:30249ddb41ab0f5182eca500e2016e6ee6653b9ecef6008c9f9a3daeaa32ba78`, tests `NOT RUN`.
- **Next step:** finish Checkpoint 2, update documentation, commit, produce build 34.

### 2026-12-04 - Checkpoint 2 implementation

- Added typed `RoadAttributes` and `RoadRestriction` parsing for road class, surface, access,
  toll, advisory limit, layer, lanes, bridge/tunnel, destination, height, width, weight and length.
  Conditional or implausible values are omitted rather than guessed.
- Added the canonical `RoadSign` model built only from typed restrictions and direction-verified
  mapped objects, plus give-way support in the Overpass query, `RoadObjectsEngine`, diagnostics
  and map annotation rendering.
- Upcoming limits now use the independent OSM forward corridor during guidance as well as Free
  Drive; side roads, junctions and conditional limit changes remain excluded.
- Added critical restriction and unpaved-surface presentation to the road context, a settings
  toggle, current-road attribute diagnostics and a route toll hint with traversed-country names.
- Added `RoadFeeCatalog` with verified official-source entries for CZ, SK, AT, DE, PL and HU,
  no prices and no reseller links, plus a settings catalog view. A country-level entry is never
  presented as a route-specific requirement; a missing entry is unknown, not toll-free.
- Added `V66RoadIntelligenceTests`. Build 34 compile/package is pending.
- **Next step:** run the final documentation update, commit, push checkpoint 2 and record build 34.
