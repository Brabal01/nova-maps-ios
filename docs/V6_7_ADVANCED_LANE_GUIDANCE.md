# V6.7 — Advanced Lane Guidance, Highway Signboards, Junction Intelligence & Navigation Accuracy

## 1. Baseline

- **Branch:** `feature/v6-7-advanced-lane-guidance`
- **Branched from:** `feature/v6-6-search-valhalla-global-road-intelligence` at
  `08c14f38837c2ef84f44a9de0e4dad8d54c1d65f` (local and remote HEAD verified).
- **Previous release:** V6.6, version `1.8.0`, build `35`, final Fast IPA run
  [47310358810](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810) recorded as
  successful at `8b7e719`. Build 35 is the final V6.6 artifact; any historical checklist text that
  still calls build 34 final is corrected without rewriting the historical build log.
- **Target release:** version `1.9.0`, build `36` (Lane Intelligence Foundation) and build `37`
  (Complete V6.7), unless a build number is already consumed.
- **Distribution:** SideStore / LiveContainer, arm64, minimum iOS 18. Apple MapKit remains the
  basemap. The owner's Valhalla routing preference is preserved.
- **No local Xcode on the Windows development host.** Fast IPA compiles/packages only. Automated
  XCTest, Release Smoke and physical iPhone 14 acceptance remain separate verification modes.

## 2. Approved Grill Me decisions

Grill Me is closed. The following nine decisions are approved and must not be re-opened without new
evidence.

1. **Native Valhalla lane guidance is promoted.** `turn_lanes: true` is sent at the top level of the
   route request. `directions`, optional `valid` and optional `active` bitmasks are decoded.
   `active` directions are preferred; `valid` directions are recommended; `directions` alone never
   establishes a recommendation. The capability is described as supported by the request and
   deployment-dependent in the returned route. Universal coverage is never promised.
2. **Lane evidence is explicit:** preferred, recommended, compatible, available, restricted,
   unknown. Direction-level evidence is preserved inside a lane. Multiple compatible lanes are not
   turned into a mandatory lane. Unknown information stays unknown.
3. **The unconditional current-road HUD fallback is removed for every provider.** Only lanes
   associated with the relevant guidance context are displayed. Apple current-road lane layout may
   remain in Road Intelligence details, explicitly labelled as mapped layout, never as an Apple
   route-specific recommendation.
4. **Straight-through guidance is contextual, not a synthetic maneuver.** It is attached to the
   current progress when the verified approach/departure association and lane evidence support it.
   No route progress or maneuver identity is modified for display.
5. **Independent OSM association is limited to Valhalla and OSRM routes.** It uses directed
   approach identity, departure identity, route geometry, road-graph connectivity, turn
   restrictions, access and travel direction. Proximity-only, parallel-road and opposite-carriageway
   matches are rejected. Predictive prefetch is extended to the next two relevant maneuvers, 3 km
   horizon, 600 m evaluation cadence, cache-first, existing 16-tile bound and 20 s pacing. No
   per-junction, per-lane or planning-time requests. No Apple route data is associated with OSM
   topology.
6. **Highway signboards are provider-first.** Verified exit identifiers, road references,
   destinations, interchange names and lane information are shown for motorway/expressway exits,
   ramps, forks, complex junctions and motorway-to-motorway transitions. The two or three most
   relevant destinations are prioritised. Regional styling is used only where country and road class
   are reliable; otherwise a neutral card is used. OSM destination tags may supplement reliably
   associated independent routes and are labelled as mapped destinations. No exact gantry replica
   is claimed and no text, exit number or shield is invented.
7. **Adaptive timing and natural voice guidance.** Initial display windows: urban turns ~180–600 m,
   motorway exits/forks ~500–1,500 m, straight-through ~150–500 m. One preparatory voice cue at
   ~60% of the display window; an immediate cue only when timely and sufficiently supported.
   Lane voice toggle defaults ON; advance timing defaults to Normal. Full/alerts/muted modes and the
   existing unified voice priority are preserved. Czech wording examples are recorded in section 8.
8. **Roundabout approach lanes only.** A verified exit ordinal alone never selects a lane. Approach
   lane guidance requires verified lane indications and evidence connecting the intended movement to
   the intended departure. No internal spiral or turbo lane trajectories are inferred from geometry.
   Turbo roundabouts are recognised only from explicit reliable road data; otherwise ordinary
   roundabout guidance and the verified exit ordinal remain.
9. **Two installable checkpoints.** Build 36 is the Lane Intelligence Foundation. Build 37 is the
   complete V6.7. Build 36 must finish before a push that would cancel it. Both remain
   `UNVERIFIED — DEVICE TEST BUILD` unless the established verification gates actually pass.

## 3. Verified provider findings

### Valhalla

- The configured public deployment `valhalla1.openstreetmap.de` reported version `3.9.3`.
- The current Valhalla route API documents a top-level `turn_lanes` request option and a per-maneuver
  `lanes` array. Each lane may contain `directions`, `valid` and `active` bitmasks.
- A live probe with `turn_lanes: true` at the top level returned lanes. Example maneuvers:
  - right turn: `[{"directions":2},{"directions":64,"active":64}]`
  - keep right: `[{"directions":8},{"directions":64}]`
- The V6.6 conclusion that the deployment never returns lanes was caused by the request shape, not
  by a proven server limitation. The earlier note is superseded by this evidence.
- `directions` is layout/permitted movements. `active` is the preferred lane. `valid` is a lane that
  can be used at the start of the maneuver but may require a later lane change.
- Native lane availability remains route- and deployment-dependent. A route without lanes is not a
  provider failure and must not trigger a provider switch.

Bitmask values (verified against the current API reference):

| Value | Direction |
| --- | --- |
| 0 | empty / undefined |
| 1 | none / no specific direction |
| 2 | through |
| 4 | sharp left |
| 8 | left |
| 16 | slight left |
| 32 | slight right |
| 64 | right |
| 128 | sharp right |
| 256 | reverse / U-turn |
| 512 | merge to left |
| 1024 | merge to right |

### OSRM

- Native lane data is attached to `intersections[0]` of a step.
- `indications` are allowed movements; `valid` identifies lanes valid for the maneuver.
- `none` means no dedicated indication, not a straight arrow.
- Some deployments may emit `valid` as a JSON string instead of a boolean. Decoding must accept both
  forms and must not fail the whole route when the field is absent or malformed.
- OSRM has no provider `active`/preferred field. `valid` is recommended, not preferred.

### Apple

- Structured lane guidance is not provided through public `MKDirections` step data.
- No Apple route geometry, step text, route identifier or maneuver is associated with external OSM
  topology.
- GPS-derived current-road OSM matching may remain available under the existing Road Intelligence
  consent, but it is mapped layout only and never an Apple route-specific recommendation.

### Independent OSM

- The shared Overpass tile already requests `out body`, so way tags are present in the returned data.
- Relevant tags: `lanes`, `lanes:forward`, `lanes:backward`, `lane` related directional tags,
  `turn:lanes`, `turn:lanes:forward`, `turn:lanes:backward`, `access:lanes`, `bus:lanes`,
  `psv:lanes`, `vehicle:lanes`, `destination:lanes`, `destination:ref:lanes`, and direction-specific
  destination tags.
- `turn:lanes` is ordered left-to-right in the travel direction of the tagged direction. It must not
  be blindly reversed when travelling against the OSM way direction.
- A bare `lanes` count on a two-way way is the total of both directions and cannot be used as the
  directional count.
- Lane count, turn-lane column count, destination column count and access column count must agree;
  incompatible arrays are rejected rather than combined.
- Lane connectivity relations and `connectivity` tags are sparse. V6.7 does not invent connectivity
  that the data does not provide.

## 4. Existing lane architecture

Production pipeline before V6.7:

1. `OSRMRoutingProvider` decodes `intersections[0].lanes` into `LaneGuidance`.
2. `ValhallaRoutingProvider` always emitted `lanes: nil` and did not request `turn_lanes`.
3. `AppleRoutingProvider` emits no structured lanes.
4. `RouteValidator` preserves step lanes.
5. `ManeuverResolver` copies `step.lanes` into `NavigationManeuver`.
6. `NavigationProgress.activeLanes` shows the current maneuver's lanes within
   `appliesBeforeMeters`.
7. `NavigationScreen.activeNavigationLanes` falls back to `NavigationRoadIntelligence.details.lanes`
   when the route has no lanes. That fallback parses the matched current way with
   `intendedManeuver: .straight`, so it can show the wrong movement.
8. `LaneGuidanceStripView` renders the lanes; `RoutePreviewViews` renders `step.lanes`.
9. `NavigationVoice` has no lane-specific cue.

V6.7 keeps this single pipeline. It does not add a second lane engine. The new pieces are:

- a richer canonical lane model with evidence states and per-direction evidence;
- native Valhalla decoding;
- a robust OSRM decoder;
- an independent OSM lane resolver that associates an approach way with a departure;
- a contextual straight-through guidance state on live progress;
- presentation, signboard, voice, camera, settings and diagnostic extensions.

## 5. Provider capability matrix

| Source | Native recommendation | Native layout | Independent OSM per-maneuver | Apple route association | Notes |
| --- | --- | --- | --- | --- | --- |
| Apple | No | No | No | Forbidden | Current-road GPS layout may appear in Road Intelligence details only |
| Valhalla | Yes, when `valid`/`active` returned | Yes, when `lanes` returned | Yes, for Valhalla routes | Not applicable | Deployment/route dependent |
| OSRM | Yes, `valid` | Yes, `indications` | Yes, for OSRM routes | Not applicable | `none` is unknown, not straight |
| Independent OSM | Conditional | Yes, when reliable | Yes | Forbidden for Apple | Association must be topology-verified |
| Unavailable | No | No | No | — | Omit the panel; explain the reason in diagnostics |

Distinguish in settings and diagnostics:

- native lane guidance requested;
- native lane guidance returned;
- native lanes absent for this route;
- independent OSM guidance available;
- lane guidance unavailable.

## 6. Canonical lane model

`LaneGuidance.Lane` will carry:

- lane index and physical travel order;
- allowed movements (multiple directions per lane);
- per-direction evidence (preferred / recommended / compatible / available);
- lane-wide evidence state;
- restricted or unknown state;
- optional destination text and road references;
- source kind (`valhalla`, `osrm`, `openStreetMap`, `apple`, `unknown`);
- confidence;
- maneuver identity and approach/departure road identities where established.

The model must distinguish lane count from recommended lane count. It must not collapse multiple
direction bitmasks into one lane-wide boolean.

## 7. Timing and presentation

- Urban turns: 180–600 m.
- Motorway exits/forks: 500–1,500 m.
- Straight-through: 150–500 m.
- The window is bounded by speed, junction complexity and estimated approach time.
- One preparatory voice cue at approximately 60% of the display window.
- Immediate cue only when a single compatible lane exists or the provider establishes an active
  lane, and only while it is timely.
- No repeated cue on every GPS update.
- Lane panel is dismissed when the maneuver is passed, the route is recalculated, the provider
  changes, the evidence is invalidated or navigation ends.
- Preview shows the previewed maneuver's own lanes; it never reuses the live current-road array.

## 8. Czech voice examples

Use only when the lane evidence and destination are reliably established:

- Držte se v pravém pruhu.
- Použijte jeden ze dvou pravých pruhů.
- Držte se v levém pruhu.
- Pokračujte rovně prostředním pruhem.
- Držte se v jednom ze dvou prostředních pruhů.
- Připravte se na sjezd z dálnice.
- Pokračujte směrem na Olomouc.

Do not say a lane is mandatory unless the data establishes it.

## 9. Implementation plan

### Checkpoint 1 — build 36, Lane Intelligence Foundation

- V6.6 regression audit; correct the RoadLabel duplicate-reference defect and ambiguous bare numeric
  handling; add valid/ambiguous fixtures.
- Correct V6.6 documentation that still calls build 34 final.
- Split Full Verification inputs so targeted Debug tests and Release Smoke can both run.
- Canonical lane evidence model and compatibility updates.
- Valhalla `turn_lanes: true` request and native decoder with live-shape fixtures.
- OSRM decoder hardening (boolean/string/absent `valid`, `none` handling).
- Direction-aware OSM lane parser with count validation, access lanes and destination lanes.
- Independent lane-to-maneuver resolver using approach/departure topology, route geometry,
  connectivity and turn restrictions; no proximity-only matching.
- Remove the current-road HUD fallback. Preserve a labelled mapped-layout surface in Road
  Intelligence details for Apple/current-road use.
- Targeted unit tests.
- Version `1.9.0` build `36`; Fast IPA; handoff.

### Checkpoint 2 — build 37, Complete V6.7

- Contextual straight-through lane guidance.
- Motorway/complex junction lane guidance and adaptive timing.
- Highway signboard view and regional shield presentation.
- Multi-lane roundabout approach guidance; no speculative turbo internals.
- Maneuver preview lane/signboard integration.
- Czech lane voice guidance and priority integration.
- Junction camera framing with HUD obstructions.
- Settings and provider transparency.
- Diagnostics.
- Performance/regression protection.
- Final targeted tests, documentation, version build `37`, Fast IPA.

## 10. Verification strategy

- Unit tests: lane parsing, evidence semantics, Valhalla bitmask fixtures, OSRM fixtures, OSM
  direction/count/access/destination cases, resolver association and rejection cases.
- Navigation lifecycle tests: lane appearance, dismissal, route recalculation, stale callbacks,
  GPS degradation, preview independence, voice duplicate prevention and priority.
- Regression tests: `V66SearchRecoveryTests`, `V66ValhallaMetadataTests`,
  `V66RoadIntelligenceTests`, `V66CategorySearchUITests`, plus the existing V6.5/V6.4 suites.
- UI journeys: category search → place → directions → route → navigation → lane junction →
  signboard → preview → return → complete maneuver → stale guidance gone → recalculate.
- Full Verification workflow: targeted Debug XCTest and Release Smoke are separate supported
  inputs. Setting a test filter does not silently claim Release Smoke ran.
- Synthetic fixtures prove parser and UI behavior only. They do not prove live worldwide lane
  availability or physical-device acceptance.

### Manual Full Verification dispatch

Workflow: [Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/workflows/full-verification.yml)
Branch: `feature/v6-7-advanced-lane-guidance`; artifact code commit `5ce08f1`.

Targeted Debug + Release Smoke in one run:

- `test_filter = NovaMapsTests/V67LaneGuidanceTests`
- `run_release_smoke = true`
- `run_unit_tests = false` (targeted mode skips the full Debug suite)
- `run_ui_tests = false`
- `verify_full = false`
- `guidance_smoke_only = false`
- `smoke_apple = false`, `smoke_osm = false`

The workflow runs the targeted Debug test and then the Release (SideStore) simulator smoke test.
It still withholds `NovaMaps-SideStore-Verified` because a filter is not a complete verification
pass. Run separate targeted dispatches for `NovaMapsTests/V66ValhallaMetadataTests`,
`NovaMapsTests/V66RoadIntelligenceTests` and `NovaMapsTests/RoutingArchitectureTests`. A complete
run uses an empty `test_filter` with `run_unit_tests`, `run_ui_tests` and `run_release_smoke` true.

## 11. Checkpoint log

### 2026-12-04 — Grill Me closed and branch created

- Branch created from `08c14f3`.
- Nine decisions recorded.
- Live Valhalla lane evidence recorded.
- Next step: Checkpoint 1 implementation, starting with the canonical model and native Valhalla
  decoder.

### 2026-12-04 — Checkpoint 1 implementation (build 36 candidate)

Completed locally:

- Canonical `LaneGuidance` evidence model: preferred, recommended, compatible, available,
  restricted, unknown; per-direction evidence; source kind; maneuver and approach/departure ids;
  destination fields; no recommendation from directions alone.
- Valhalla `turn_lanes: true` top-level request and native `lanes` bitmask decoder (`directions`,
  `valid`, `active`), with a live-shape deterministic fixture.
- OSRM decoder hardening: boolean/string/absent `valid`, `none` as unknown, no route-wide decode
  failure from one malformed lane field.
- Direction-aware OSM parser: directional tags, one-way handling, count validation, restricted
  lanes, destination lanes, shared-centre and conditional-access rejection, layout-only mode.
- `ManeuverLaneResolver`: route-geometry approach/departure matching, directed graph connectivity,
  turn restrictions, movement derivation, single-compatible-lane recommendation only after
  association, no proximity-only matching.
- Removed the current-road HUD fallback. `NavigationProgress.activeLanes` accepts only
  provider-native maneuver lanes or contextual lanes carrying the exact maneuver id.
- Road Intelligence details expose a labelled mapped current-road lane layout for Apple and other
  providers, never as a route-specific recommendation.
- `RoadLabel.secondaryRef` no longer duplicates the primary reference when no human name exists.
  Bare numeric references equal to a provider exit identifier are rejected.
- Full Verification now permits targeted Debug tests and Release Smoke in the same run.
- V6.6 acceptance text now identifies build 35 as the final V6.6 artifact.
- Added `V67LaneGuidanceTests` and updated the V6.2 straight-through test expectations to the new
  evidence semantics.
- Version moved to `1.9.0` build `36`.

Build 36 Fast IPA (verified compile/package):

- [Run 47319967435](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435) succeeded at
  `ff3fa9f` in 1m 58s. Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435/artifacts/15833935227),
  `4,102,673` bytes, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.

Not yet executed:

- `V67LaneGuidanceTests` and the full existing unit/UI suite.
- Release Smoke.
- Any iPhone 14 journey.

Next step: dispatch targeted Full Verification for `NovaMapsTests/V67LaneGuidanceTests` plus the
V6.6 and routing suites, then continue Checkpoint 2 locally. Do not treat compilation as runtime
acceptance.

### 2026-12-04 — Checkpoint 2 implementation (build 37 candidate)

Completed locally:

- Contextual straight-through guidance: the resolver detects a verified junction on the current
  way, confirms the route geometry continues straight, and returns maneuver-identified lanes
  without creating a navigation maneuver. A nearer straight-through context outranks a farther
  canonical maneuver; native/provider lanes still win on ties.
- Lane panel caption and distance for contextual straight-through guidance.
- `HighwaySignboardView`: provider-sourced exit identifier, interchange, typed road shields,
  prioritised destinations and a source label. Regional styling for CZ/SK/DE/AT/PL/HU and other
  European countries, UK, US/CA; neutral card otherwise. No invented text or exit numbers.
- Road shield badges in the main HUD, secondary “Then” strip, signboard and route instruction list.
- Czech/English lane voice cues with preferred/recommended-only wording, single and multiple lane
  forms, a single preparatory cue at ~60% of the display window, and an immediate cue only when
  preparatory has not already fired.
- Lane voice toggle and Early/Normal/Late advance timing. Lane display timing uses the same
  multiplier.
- Signboard toggle and mapped-layout toggle in Road Intelligence settings.
- Camera: motorway/exit/fork complexity tightening, consecutive-turn framing and a bounded widening
  when the lane/signboard HUD reduces the usable map area. The existing single camera writer and
  top/bottom overlay insets are preserved.
- Predictive prefetch now covers the next two relevant guidance maneuvers, still cache-first,
  3 km horizon, 600 m evaluation cadence, 16-tile bound and 20 s pacing.
- Straight-through lane model cache bounded to 32 entries; invalidated with the graph/tile.
- GPS degradation suppresses lane panels when the fix is stale, estimated or unavailable.
- Diagnostics expose independent OSM source/kind, lane/restricted/recommended counts, approach and
  departure ways, straight-through context, window and rejection reason.
- Added voice, signboard, straight-through and HUD-lifecycle tests.

Build 37 Fast IPA (verified compile/package):

- [Run 47323615169](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169) succeeded at
  `5ce08f1` in 3m 21s. Artifact:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169/artifacts/15834787555),
  `4,166,409` bytes, artifact digest
  `sha256:2a7d3aaebe4f4759e8a50c644aecb86a1bc1dac73e1b34928e9e3b90f69e4367`,
  `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.

Not yet executed:

- `V67LaneGuidanceTests`, existing unit/UI suites, Release Smoke.
- Physical iPhone 14 acceptance.

Known limitations at this checkpoint:

- Independent roundabout approach lanes are withheld until the exit association is verified; a
  verified exit ordinal alone never selects a lane. Native provider roundabout lanes are preserved.
- Turbo-roundabout internal trajectories and solid-marking crossing are not inferred. No explicit
  turbo tag/relation is implemented in V6.7.
- OSM lane connectivity relations are not invented; only turn indications, access, counts and
  destination arrays are used.
- Apple route geometry/step text is never associated with OSM topology.

Next step: commit and push build 37, wait for Fast IPA, record the artifact, then run the targeted
Full Verification and the physical iPhone 14 checklist.
