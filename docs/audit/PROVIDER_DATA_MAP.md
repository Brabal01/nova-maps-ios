# Nova Maps provider data map (A3)

Scope: current production adapters only. This is a source-derived inventory, not a live provider
qualification. No live endpoint was called while preparing it.

| Adapter | Transport and endpoint | Request fields | Response used | Failure and freshness behavior |
|---|---|---|---|---|
| Apple MapKit | `MKLocalSearch`, `MKDirections` / MapKit | Query or category, visible region, route waypoints and travel mode | `MKMapItem`, `MKRoute`, route geometry and steps | `MKError` offline and loading-throttled mapping in `AppleRoutingProvider`/`ApplePlaceSearchProvider`; no app-owned cache |
| Photon / OSM | `https://photon.komoot.io/api` | `q` or `include`, `lat`, `lon`, `limit`, `lang`, `osm_tag`, visible `bbox` | GeoJSON features and OSM identity | HTTP 429 → `.throttled`; offline transport → `.offline`; other non-2xx → `.unavailable`; 300 s in-memory cache |
| Valhalla | `https://valhalla1.openstreetmap.de/route` | JSON start, end, waypoints, costing, preferences | Trip legs, maneuvers, native lane data | HTTP 400 → no route; 429 → `.throttled`; 5xx → `.unavailable`; no app-owned cache |
| OSRM | `https://router.project-osrm.org/route/v1`, `.../table/v1` | Start/end coordinates, profile and route/table parameters | Route geometry, steps, matrix durations/distances | 429 → `.throttled`; other non-success → `.unavailable`; provider capability and mode eligibility remain explicit |
| Transitous | `https://api.transitous.org/api/v6` (`map/stops`, `stop`, `trip`, `plan`) | Bounds, language, stop ID, departure time, transit filters | Stop summaries, boards, trip legs, realtime fields when supplied | 429 and local pacing → `.throttled`; offline transport → `.offline`; cached stop data is exposed with `fetchedAt` and stale/unavailable states |
| Overpass road/radar | `https://overpass-api.de/api/interpreter` | Bounded bounding box and tagged OSM query | OSM ways, nodes, relations, enforcement and road attributes | 429/503/504 → busy/deferred; stale source lifetime and tile cache are explicit; no fabricated coverage |
| Autobahn open traffic | `https://verkehr.autobahn.de/o/autobahn/...` | German motorway list and warning service | Warning records from the official open endpoint | Provider failure is reported as unavailable; no key and no cross-border assumption |
| TomTom traffic (optional) | `https://api.tomtom.com/traffic/services/4/flowSegmentData/...` | Optional Keychain-held key and segment coordinates | Flow segment data | Disabled unless the user supplies a key; quota, terms and availability remain provider-dependent |
| Wikimedia / Wikipedia / Wikidata | `wikipedia.org`, `wikidata.org`, `commons.wikimedia.org` | Verified entity/title identity, not a place-name guess | Description, verified hours and attributed media | Enrichment is opt-in and only for exact OSM identities; failures leave the place usable |
| Google Places | No Release transport | None | None | SEC-001 retired the unofficial web transport. Debug-only parser fixtures remain behind `#if DEBUG`; saved Google provenance is read-only identity data |

## Privacy and diagnostics

- Search sends the query and a coarse visible-region centre; routing sends the selected start,
  destination and waypoints. Transit sends the selected stop/area. These fields are not written to
  diagnostics.
- `CrashBreadcrumbs`, `NavigationEventLog` and provider status counters contain stage names and
  counts, not coordinates, payloads, titles, notes or queries.
- Cached provider data always keeps its `fetchedAt`; missing data is represented as unavailable or
  stale rather than synthesized.
- Google provenance may still appear on a saved pin, recent place or identifier. It is not a
  request path and must not activate the retired transport.

## Open qualification

- Provider terms, quotas and regional eligibility still need owner-approved operational review.
- Live 429/stale/offline behavior must be verified against authorized test doubles and, where
  permitted, a minimal manual check. No new service or operator consent is assumed here.
