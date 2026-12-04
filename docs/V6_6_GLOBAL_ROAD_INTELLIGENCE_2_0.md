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
- Added `V66RoadIntelligenceTests`. Build 34 was verified below.
- **Next step:** run the final documentation update, commit, push checkpoint 2 and record build 34.

### 2026-12-04 - Build 34 and final build 35

- Build 34 Fast IPA [47309236734](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734)
  **succeeded** at `7d31cb8` (4m 38s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734/artifacts/15828123494),
  `4,038,953` bytes, digest
  `sha256:3630de1ec635f95735372fe0d31ab3c1d12dbc26cb0c6ca6fc361ae96f7fb4e7`, tests `NOT RUN`.
- Final review added one relevance fix: a STOP or give-way node with an explicit direction is
  accepted even at a shared junction, while undirected shared-junction nodes remain suppressed.
  This is build 35, the final artifact.
- Final documentation and the physical acceptance checklist are complete. Targeted Full
  Verification and physical iPhone 14 testing remain pending.
- **Next step:** push build 35, record its artifact, then dispatch the targeted Full Verification
  runs and execute the iPhone 14 checklist.

### 2026-12-04 - Build 35 final artifact

- Build 35 Fast IPA [47310358810](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810)
  **succeeded** at `8b7e719` (3m 58s). Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810/artifacts/15829860619),
  `4,039,124` bytes, digest
  `sha256:06e7b793774dbabab93551427c73f8bb3ad0cff112bf90be54ec2ed27ac2ce94`, tests `NOT RUN`.
  This is the final V6.6 artifact.
- **Next step:** dispatch the targeted Full Verification and execute the physical iPhone 14
  checklist. No runtime acceptance is claimed from compilation.


## 10. Search entry-point comparison

| Aspect | Upper category strip | Main search panel | Result |
| --- | --- | --- | --- |
| Visible while focused | No | Yes | The old asymmetry that exposed the race |
| Action | `searchCategory(.upperCategoryStrip)` | `searchCategory(.mainSearchPanel)` | Same committed action |
| Display text | Engine-owned `submitCategory` | Engine-owned `submitCategory` | No TextField callback |
| Autocomplete | Cancelled on submit | Cancelled on submit | No 260 ms replacement |
| Intent | `.localCategory` | `.localCategory` | Same parser |
| Region | `SearchViewport.nearby` around the manual map context | Same | Same provider request |
| Local eligibility | Adaptive radius | Adaptive radius | Same list/markers/camera |
| Markers | Automatic compact summary | Automatic compact summary | Same presentation |

The deterministic Olomouc category fixture (local Olomouc restaurant, Brno restaurant,
Boskovice restaurant) keeps only the Olomouc place in the committed batch, reports two rejected
distant results, and creates one local camera target. The explicit `Restaurace Brno` text query
keeps Brno because its intent is `.categoryInCity`, not `.localCategory`.

## 11. Valhalla field mapping

| Provider field | Canonical field | Rule |
| --- | --- | --- |
| `street_names` | `roadName` + `roadRef` + `roadAliases` + `roadReferences` | Human names first; recognized references separated; ambiguous numeric aliases are not shown |
| `begin_street_names` | `beginRoadName` + `beginRoadRef` + `beginRoadReference` | Approach/transition road, never the current road |
| `exit_number_elements` | `signpost.exitNumber` / `exitNumbers` | Real interchange exit identifier; never a road reference or roundabout ordinal |
| `exit_branch_elements` | `signpost.branchNames` + verified `roadNumbers` | Recognized route references become typed references; other text stays a branch name |
| `exit_toward_elements` | `signpost.towardNames` | Destination/control-city information |
| `exit_name_elements` | `signpost.interchangeNames` | Interchange identifier only; never a road reference |
| `roundabout_exit_count` | `RouteManeuver.exitNumber` → roundabout details | Spoke ordinal for the roundabout maneuver |
| `highway` / `toll` | `RouteManeuver.isHighway` / `isToll` | Optional provider facts; absent remains nil |
| `type` | `StructuredManeuverKind` | Unknown/transit/elevator/step types remain `.unknown` |
| `lanes` | Not mapped | No live response contained lanes even with `turn_lanes: true` |

Verified formats include `D1`, `D35`, `D46`, `I/35`, `I/55`, `II/448`, `III/5704`, `E442`,
`E462`, `A7`, `B2`, `M25`, `N7`, `I-95` and `US-101`. Bare numeric values require motorway,
ramp/exit, companion-reference or continuation-with-instruction evidence; otherwise they are
omitted. `Brno-západ`, `Brno-východ`, five-digit numbers and `8A` on an ordinary turn are not
promoted.

## 12. Global Road Intelligence 2.0 coverage

- **Typed attributes:** road class, surface, access, toll, advisory limit, layer, lanes,
  bridge/tunnel, destination, oneway, height, width, weight and length.
- **Canonical signs:** typed restrictions plus direction-verified STOP, give-way and railway
  crossing objects. No sign is generated from geometry or a speed guess.
- **Matching:** unchanged independent GPS fix → Overpass tile → `RoadGraph` →
  `RoadNetworkMatcher` → current-way match. Road attributes use the matched way and direction.
- **Networking:** no new provider or per-sign request. Attributes and signs come from the existing
  road tile; the only query addition is `highway=give_way` on nodes already returned for the tile.
- **Presentation:** critical restrictions and unpaved surfaces appear only when enabled; full
  attributes and counts appear in diagnostics. The HUD is not flooded with every mapped value.

## 13. Speed limits and upcoming limits

- Existing direction-aware `maxspeed` / `maxspeed:forward` / `maxspeed:backward` resolution is
  preserved. `maxspeed:conditional` and directional conditional rules are evaluated only when the
  time-zone and condition can be resolved; otherwise the limit is withheld.
- `maxspeed:advisory` is exposed separately as an advisory attribute and never replaces the legal
  posted limit.
- Unknown `maxspeed:*` categories and unsupported conditional forms do not produce a numeric
  limit. A stale limit is cleared when the road match is invalidated.
- Upcoming limits now use the independent OSM forward corridor during guided navigation and Free
  Drive. The corridor must be unambiguous, on the same road identity, within 250 m, and at least
  15 m ahead. Side roads, junctions, conditional changes and opposite carriageways are excluded.

## 14. Road signs, restrictions and road objects

- Height, width, weight, length and access restrictions are typed; conditional or implausible
  values are omitted. A missing value is unknown, not unrestricted.
- STOP, give-way, traffic-signal and railway-crossing objects remain strictly current-way,
  direction-verified and deduplicated. They represent mapped infrastructure only.
- No live traffic-light state, railway gate state or enforcement state is fabricated.
- The canonical `RoadSign` model is ready for additional mapped categories without creating a
  second alert engine.

## 15. Toll and vignette information

Verified official-source entries exist for Czechia, Slovakia, Austria, Germany, Poland and
Hungary. Each entry states the requirement type, vehicle category, summary, official link and
last-verification date (`2026-12-04`). No prices are stored and no reseller links are included.

The app distinguishes:
- Country-level requirement information (catalog).
- A provider-confirmed route toll fact (`RouteFact.present`).
- An OSM current-road `toll=yes` attribute (may be unknown or conditional).
- Unknown fee status (no claim).

A toll route crossing a catalog country shows a link-oriented hint naming the country; it never
promises that the route requires a vignette. A country without an entry is unknown, not toll-free.

## 16. Radar, road objects and traffic regression protection

- No radar, average-speed, warning-distance, alert-store or native route-rendering logic was
  intentionally changed in V6.6. The existing V6.5 unit suites remain in the target.
- Give-way support extends the same `RoadObjectsEngine` path; it does not add a new alert engine
  or a new network request.
- Native `MKPolylineRenderer` remains the only driving overlay renderer. Traffic band ordering,
  full-width rendering and traveled-prefix logic are untouched.
- `V66RoadIntelligenceTests` covers the new restriction/sign model. Runtime radar and navigation
  behavior still requires the existing Full Verification suites and a device pass.

## 17. Executed and unexecuted verification

**Executed on this Windows host:**
- `git diff --check` (clean).
- Fast IPA build 33 compile/package: **succeeded**.
- Live Valhalla response inspection against `valhalla1.openstreetmap.de`.
- Live Photon category-filter inspection against `photon.komoot.io`.
- Official-source link review for CZ/SK/AT/DE/PL/HU fee information.

**Not executed on this host:**
- `V66SearchRecoveryTests`, `V66ValhallaMetadataTests`, `V66RoadIntelligenceTests`,
  `V66CategorySearchUITests`.
- All existing V6.5/V6.4.2 unit and UI suites.
- Release smoke tests.
- Any physical iPhone 14 journey.

Fast IPA compiles and packages only. Compilation is not runtime acceptance.

## 18. Performance findings

- No new per-sign, per-camera or per-GPS request was introduced. Road attributes and signs use the
  already loaded Overpass tile.
- The parser is a single pass over the matched way's tags. The fee catalog is a small in-memory
  static table with no network call.
- The search local filter is a linear distance check over the provider batch, before the existing
  partition. The category request replaces the previous keyword/OSM-tag request; no additional
  Photon request is made when Apple returns six or more local results.
- No device thermal, battery or frame-time measurement was possible on this host. Those remain
  part of the physical checklist.

## 19. Regional traffic and incident availability

- Apple surrounding-road traffic remains available through MapKit.
- The German Autobahn provider and optional TomTom integration are preserved.
- OSM Road Intelligence remains the independent current-road source.
- Czech NDIC/ŘSD live incidents remain blocked by the operator agreement; no new feed was added.
- Waze and Google Places remain deferred. Mobile enforcement has no authorised live provider.
- No unauthorized endpoint was integrated.

## 20. Remaining limitations

- The two P0 fixes are compile-verified but not device-confirmed.
- Local eligibility can require the explicit wider-area action in sparse regions.
- Photon category coverage is instance-dependent; Apple remains primary.
- Valhalla schema and optional fields vary by deployment; ambiguous numeric references are
  omitted and lane guidance is unavailable on the tested endpoint.
- OSM restriction coverage and tagging quality vary by region; conditional restrictions are
  withheld when the condition cannot be resolved.
- The fee catalog is country-level and limited to six countries; it is not a route-specific legal
  guarantee and contains no prices.
- No new regional traffic provider was added.

## 21. Physical iPhone 14 acceptance checklist

1. Install build 33 (recovery) and build 35 (final V6.6 artifact) from the Fast IPA artifacts.
   Build 34 was the Checkpoint 2 artifact; build 35 supersedes it and is the release candidate.
2. Center the map on Olomouc. Tap **Restaurants** in the upper strip. Confirm local category
   results, category markers, visible names and a compact summary; no distant Brno/Boskovice
   suggestions.
3. Tap **Restaurants** in the main search panel while the field is focused. Confirm the keyboard
   closes and the same committed batch appears. Wait at least two seconds; the results must not be
   replaced by magnifier suggestions.
4. Repeat for **Pharmacies**. Confirm the same behavior from both entry points.
5. Type a category word (for example `Restaurace`), submit it, and confirm the same local category
   pipeline. Then test `Restaurace Brno` and confirm Brno results remain.
6. Pan the map to another city and repeat a category search; confirm the manual map context wins.
7. Move the map after a local search and use **Search wider area**; confirm the scope expands and
   distant results are not silently mixed into the original local batch.
8. Plan a Valhalla route through Olomouc/Prague/Brno. Confirm the HUD shows a human street name
   with a separate verified road-reference badge, not `Brno-západ`/`Brno-východ` as a road number.
9. Confirm motorway exit numbers appear only as exit identifiers and roundabout ordinals remain
   correct. Confirm the Valhalla provider preference survives an app restart.
10. Enable Road Intelligence. Confirm the posted limit, upcoming limit, structures, toll status,
    critical restriction and unpaved-surface state behave honestly when the data is present or
    absent.
11. Confirm traffic signals, STOP/give-way signs and railway crossings appear only on the current
    road and in the correct direction; no live state is implied.
12. Confirm fixed, red-light and average-speed warnings still work in guided navigation and Free
    Drive, with no duplicate cards.
13. Confirm the native blue route, casing, orange/red/dark-red traffic bands and gray traveled
    prefix render correctly; no custom renderer is present.
14. Open **Settings → Navigation → Road intelligence → Tolls and vignettes**. Confirm the six
    country entries, official links and last-verification dates; no prices are shown.
15. End navigation, open a place detail, and confirm search results/selection survive the detail
    flow.

## 22. Recommended next milestone

**V6.7 Advanced Lane Guidance**, focusing on:
- Authorized lane-level topology for Valhalla where a deployment actually returns verified lanes.
- Gantry/exit signboard composition from typed signpost elements.
- Turbo-roundabout lane transitions without deriving lanes from geometry.
- A lane-source capability matrix that distinguishes verified, inferred and unavailable data.

## 23. Final release checklist

- [x] Approved decisions recorded.
- [x] Checkpoint 1 search and Valhalla implementation.
- [x] Checkpoint 1 Fast IPA build 33 compiled/packaged.
- [x] Checkpoint 2 road-intelligence implementation.
- [x] Checkpoint 2 Fast IPA build 34 compiled/packaged.
- [x] Final Fast IPA build 35 compiled/packaged.
- [ ] Targeted Full Verification executed.
- [ ] Physical iPhone 14 checklist executed.
- [x] Final documentation links and artifact recorded.

