# Lane guidance and route enrichment

## V6.7 canonical pipeline

Lane guidance now has one canonical evidence model in `Sources/Routing/RouteModels.swift` and one
presentation path:

1. Provider-native evidence: Valhalla `lanes` (`directions`, optional `valid`, optional `active`)
   or OSRM intersection lanes (`indications`, optional `valid`).
2. Independent OSM evidence: `turn:lanes` for the directed approach way, with lane count, access and
   destination arrays validated.
3. Maneuver association: the independent resolver matches the route geometry before and after the
   maneuver to the approach and departure ways, verifies directed graph connectivity and mapped turn
   restrictions, and then derives the intended movement from the route bearing.
4. Evidence states: preferred, recommended, compatible, available, restricted, unknown. Provider
   `active` is preferred, provider `valid` is recommended, and `directions` alone is never a
   recommendation. A single verified independently compatible lane may become recommended; multiple
   compatible lanes remain compatible.
5. Presentation: `LaneGuidanceStripView` shows physical left-to-right order, combined movements,
   restricted/unknown lanes and recommended/preferred emphasis. The live HUD accepts only
   provider-native lanes attached to the maneuver or contextual lanes carrying the exact maneuver
   identity. A current-road layout is never used as the live turn recommendation.
6. Voice: natural Czech/English lane cues are emitted only for a verified recommendation, with one
   preparatory cue and an optional immediate cue. Alerts Only and Muted modes stay silent.
7. Straight-through: a verified junction with a straight route geometry can produce contextual lane
   guidance without creating a synthetic navigation maneuver. Native/provider straight maneuvers
   keep their own lanes.

## Provider capabilities

- **Valhalla:** native lanes are requested with top-level `turn_lanes: true`. The tested public
  `3.9.3` deployment returned lanes; another deployment or route may return none. Absence is not a
  provider failure and never triggers a provider switch. Independent OSM association is allowed for
  Valhalla routes.
- **OSRM:** preserves `indications` and `valid`. `none` means no dedicated indication and is shown as
  unknown, not as a straight arrow. `valid` may be a boolean, a string or absent. Independent OSM
  association is allowed for OSRM routes.
- **Apple:** public `MKDirections` supplies no structured lane arrows. Apple route geometry, step
  text and identifiers are never associated with OSM topology. A GPS-derived current-road layout may
  appear in Road Intelligence details as mapped layout only.
- **Independent OSM:** requires Road Intelligence consent, the existing GPS-derived tile and the
  cache-first predictive prefetch. It never creates per-junction or per-lane requests. OSM tagging
  quality varies; missing or inconsistent arrays are withheld.

## Deliberate limitations

- A verified roundabout exit ordinal alone does not select an approach lane. Independent roundabout
  approach lanes are withheld until the exit association is reliable; native provider lanes are
  preserved.
- Turbo-roundabout internal trajectories, spiral lanes and solid-marking crossings are not inferred
  from geometry. No explicit turbo tag/relation is implemented in V6.7.
- OSM lane connectivity relations are sparse and are not invented. The model keeps room for verified
  connectivity but only uses indications, access, counts and destination arrays today.
- Synthetic fixtures prove parsing and presentation behavior, not live worldwide coverage.

See [data licensing](DATA_LICENSING.md), [V6.7 tracking](V6_7_ADVANCED_LANE_GUIDANCE.md), and the
V6.2 straight-through implementation notes in [advanced lane guidance](ADVANCED_LANE_GUIDANCE.md).
