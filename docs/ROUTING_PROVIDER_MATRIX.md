# Routing provider capability matrix

Only capabilities genuinely provided by each public API and consumed by Nova Maps are marked supported.

| Capability | Apple MapKit (`MKDirections`) | Valhalla (`valhalla1.openstreetmap.de`) | OSRM (`router.project-osrm.org`) | Transitous (`api.transitous.org`) |
| --- | --- | --- | --- | --- |
| Driving | Yes (default) | Yes (fallback / opt-in) | Yes (fallback / opt-in) | No |
| Walking | Yes (default) | Yes (fallback / opt-in) | No | Walking transfer legs |
| Cycling | iOS 26+ only | Yes (default) | No | No |
| Public transit | No structured routing | No | No | Yes (default: bus, tram, metro, rail, ferry) |
| Structured maneuver kinds | No (localized text + geometry) | Yes (typed 0–38 + shape indices) | Yes (type + modifier + location) | Yes (walk + transit legs) |
| Roundabout exit count | Text-parsed only | Yes (`roundabout_exit_count`) | Yes (`maneuver.exit`) | N/A |
| Lane guidance | No | Limited | Yes (`intersections[].lanes[]`) | N/A |
| Signposts / road refs | No | Yes (`sign` elements) | Yes (`destinations`, `ref`, `exits`) | Line badge + headsign + platform |
| Alternatives | Yes | Yes (`alternates: 2`) | Yes (`alternatives=true`) | Yes (`numItineraries=4`) |
| Waypoints | Yes (multi-leg) | Yes (multi-leg) | Yes (multi-leg) | Origin -> Destination |
| Heading-aware reroute | No | Yes (`heading` + tolerance) | Yes (`bearings`) | N/A |
| Live traffic / delays | Traffic-aware ETA (region-dependent) | No (static OSM speeds) | No (static OSM speeds) | Real-time GTFS-RT delays where available |
| Czech Republic coverage | High | High (OSM) | High (OSM) | High (PID / IDOS / European GTFS) |
| License / cost | Apple SDK terms (free) | MIT / FOSSGIS fair-use demo (free) | BSD-2-Clause / OSRM demo (free) | Open-data MOTIS public API (free) |

> [!NOTE]
> Public Valhalla, OSRM, and Transitous endpoints are community fair-use servers without a commercial SLA. Nova Maps applies polite `User-Agent` headers, 30–45 s in-memory TTL caching, request cancellation, and rate-limited rerouting.

The configured OSRM deployment uses a driving graph. Its walking and cycling paths returned the same route as driving in the [bounded deployment check](V6_10_FUNCTIONAL_RECOVERY_PREMIUM_UI.md#routing-deployment-check). Nova Maps applies the driving-only capability to routes, alternatives, and optimization matrices.
