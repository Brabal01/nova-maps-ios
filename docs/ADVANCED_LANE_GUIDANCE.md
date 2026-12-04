# Advanced Lane Guidance

## V6.7 current pipeline

Implementation: `Sources/RoadIntelligence/OSMLaneParser.swift`,
`Sources/RoadIntelligence/ManeuverLaneResolver.swift`,
`Sources/Design/LaneGuidanceStripView.swift`, `Sources/Design/HighwaySignboardView.swift`,
`Sources/Routing/RouteModels.swift`, `Sources/Routing/ValhallaRoutingProvider.swift`,
`Sources/Routing/OSRMRoutingProvider.swift`.

- Parses OSM directional lane tags (`lanes`, `lanes:forward`, `lanes:backward`, `turn:lanes`,
  `turn:lanes:forward`, `turn:lanes:backward`, `access:lanes`, `bus:lanes`, `psv:lanes`,
  `vehicle:lanes`, `destination:lanes`, `destination:ref:lanes`) in left-to-right travel order.
- Continuing straight is supported through the common evidence model. A verified straight-through
  junction can produce contextual lanes without creating a synthetic navigation maneuver. Multiple
  compatible lanes remain compatible; a single verified compatible lane may become recommended.
- `none` and empty columns are unknown movements, not fabricated straight arrows. Count, access,
  destination and conditional arrays are validated. Shared-centre and conditional lane access are
  withheld.
- Unsuffixed `turn:lanes` is used only for a forward one-way way. A `oneway=-1` unsuffixed array is
  not blindly reversed.
- Provider-native Valhalla lanes (`directions`/`valid`/`active`) and OSRM lanes
  (`indications`/`valid`) take precedence over independent OSM evidence.
- Independent OSM lanes require a verified approach/departure graph connection and movement. The live
  HUD never falls back to the current-road layout. Apple route geometry and step text are never
  associated with OSM topology.
- Lane guidance is presented below the main maneuver instruction and in maneuver previews. Highway
  signboards use verified provider signpost fields and regional shield styling.

## V6.2 historical notes

The V6.2 implementation introduced the original `OSMLaneParser` and `LaneGuidanceStripView`,
including straight-through evaluation and multi-lane display. Its follow-up preference heuristic and
`none`-as-straight handling were superseded by the V6.7 evidence model. The V6.2 UI placement and
MapKit isolation principles remain.

See [lane guidance](LANE_GUIDANCE.md) and [V6.7](V6_7_ADVANCED_LANE_GUIDANCE.md) for the complete
pipeline and limitations.
