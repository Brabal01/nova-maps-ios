# Advanced Lane Guidance (V6.2)

Implementation: `Sources/RoadIntelligence/OSMLaneParser.swift`, `Sources/Design/LaneGuidanceStripView.swift`, `Sources/Routing/RouteModels.swift`, `Sources/Routing/OSRMRoutingProvider.swift`.

## Straight-Through & Multi-Lane Support

- Parses OSM directional lane tags (`lanes`, `lanes:forward`, `lanes:backward`, `turn:lanes`, `turn:lanes:forward`, `turn:lanes:backward`, `bus:lanes`, `psv:lanes`, `vehicle:lanes`) in exact left-to-right travel order.
- **Continuing Straight:** Explicitly evaluates straight-through movements (`through`, `straight`, `none`), highlighting **all** valid lanes simultaneously (e.g., `left;through|through|right` highlights lanes 0 and 1; `left|through|through;right|right` highlights lanes 1 and 2).
- **Follow-Up Maneuver Preference:** When multiple lanes are valid for the current junction and a follow-up maneuver occurs within 260 m, marks the optimal lane as `isPreferred = true` while keeping all valid lanes highlighted as `recommended = true`.
- **Honest Suppression:** Returns `nil` whenever lane tags are absent, malformed, or yield zero valid lanes — never fabricates lanes.
- **UI Placement:** `LaneGuidanceStripView` renders directly **below** the main maneuver instruction card during active driving navigation and inside route maneuver previews (`RouteManeuversView`) when structured lane data is available.
- **Apple MapKit Isolation:** During default Apple `MKDirections` driving, OSM lanes are derived purely from the independent GPS-matched OSM `RoadGraph` tile without ever sending Apple route geometry to external servers.
