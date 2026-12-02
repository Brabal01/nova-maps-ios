# Road intelligence

Nova Maps V4 uses a device-location feed to look up independent OpenStreetMap driving details. It reuses the active `NavigationSession` location subscription for guided driving and Free Drive. `MKDirections` still provides Apple driving and walking routes, and MapKit still draws the map and Apple's attribution.

| Surface | Available when there is dependable evidence |
| --- | --- |
| Guided driving and Free Drive | Posted speed, reliable GPS speed, a visual overspeed warning, optional sound and speech, and current road name or reference, bridge, tunnel and explicit toll status |
| Free Drive | Near-term change of posted speed along an unbranched, named continuation. Eligible mapped enforcement approaches and estimated average in eligible zones |
| Guided driving | Estimated average after an observed entry into an eligible zone |
| Settings | Opt-in road requests, speed and road controls, camera preferences, coverage, legal availability, data attribution, cache size and reset |

Uncertain match, expired data and GPS loss remove supplemental readouts. Apple guidance continues through its existing lifecycle. On an app pause, end, stop, permission change or stale GPS, the supplemental session drops the current match. A path computed by Apple never participates in the OSM matcher or an Overpass request. Only the GPS fix, driving mode and whether the session follows a route enter the integration. A route replacement updates Apple guidance without invalidating useful OSM tiles or installing results from an old route.

- [Provider, cache and coverage](ROAD_DATA_PROVIDERS.md)
- [Map matching](ROAD_MAP_MATCHING.md)
- [Speed limits](SPEED_LIMITS.md)
- [Lane guidance and route-specific information](LANE_GUIDANCE.md)
- [Mapped enforcement](SPEED_CAMERA_ALERTS.md)
- [Jurisdiction policy](RADAR_LEGAL_POLICY.md)
- [Source terms](DATA_LICENSING.md)
