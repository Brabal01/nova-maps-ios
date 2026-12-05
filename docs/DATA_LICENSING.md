# Data licensing

The MIT license covers original Nova Maps material. Refer to the [third-party notices](../THIRD_PARTY_NOTICES.md) for bundled data and earlier asset exclusions, and the [V7 licensing review](V7_LICENSE_AND_TRANSIT_ELIGIBILITY.md) for the Transitous production eligibility record.

## V6.7 lane guidance boundary

- Valhalla native lanes are requested with the documented top-level `turn_lanes` option. The
  `directions`/`valid`/`active` arrays are transient route metadata and are not persisted as raw
  route histories or coordinates. Availability remains route- and deployment-dependent.
- Independent OpenStreetMap lane association is limited to Valhalla and OSRM routes. It uses the
  GPS-derived road tile, the same provider's route geometry, directed graph connectivity and mapped
  turn restrictions. It never associates Apple route geometry, Apple step text, Apple identifiers
  or Apple maneuver data with external OSM topology.
- Apple routes may show a current-road mapped lane layout in Road Intelligence details. That layout
  is GPS-derived only, is labelled as mapped layout, and is never presented as an Apple
  route-specific recommendation.
- No new external provider, key, account or backend was added. ODbL attribution remains visible.
  Lane count, turn indications, access restrictions and destination arrays are used only when the
  source arrays agree; missing or ambiguous data stays unknown.

## V6.6 search, Valhalla and road-intelligence boundary

Review date **2026-12-04**.

- Apple MapKit remains the primary category-search provider. Photon category requests use the
  public `photon.komoot.io` demo with `include=osm.*` filters, a bounding box, a bounded result
  limit and the existing request pacing. Photon's public demo provides no availability guarantee;
  Apple remains the fallback. No Google Places or Waze data is fetched.
- Valhalla responses come from the configured public `valhalla1.openstreetmap.de` demo endpoint.
  The new decoding separates provider fields but does not persist private route data. Regression
  fixtures contain trimmed structural fields from representative routes only; no user query,
  account or exact private journey is stored.
- OSM road attributes, restrictions, mapped signs and enforcement objects remain ODbL data fetched
  through the existing independent Overpass tile pipeline. The repository and IPA ship no OSM
  database. Attribution stays visible. A missing or conditional OSM attribute is never converted
  into a positive restriction.
- The road-fee/vignette catalog stores only country-level requirement summaries, official-source
  links and a last-verification date. It stores no prices and no reseller links. It is not a copy
  of an official database and is not legal advice. A country entry never proves that a selected
  route requires a fee; a missing entry is unknown, not toll-free.
- Give-way signs come from the same direction-verified OSM road-object path as STOP signs and
  railway crossings. They represent mapped infrastructure only, never live signal, gate or
  enforcement state.

## V6.5 radar, alerts and Waze boundary

Review date **2026-12-04**.

- OSM enforcement relations remain the only static radar source. The app builds multi-way sections
  only from complete, direction-consistent relations in the GPS-selected tile. No OSM geometry is
  associated with Apple route geometry, step text or identifiers. ODbL attribution remains visible.
- Guided camera warnings use the GPS fix, the independently matched OSM way, travel direction and
  section offset. This is the same independent OSM use already approved for Free Drive; it is not
  an Apple-route-to-OSM association.
- No Waze data is fetched. The public live-map GeoRSS endpoint is undocumented and returned 403;
  Kite's account/device impersonation path and Vela's closed PR were audited only. A future Waze
  for Cities partner feed requires an approved partner agreement, a partner-specific URL/token,
  permitted display/caching terms, attribution and explicit opt-in. See
  [WAZE_INTEGRATION.md](WAZE_INTEGRATION.md).
- No mobile enforcement or Czech live incident feed is enabled. The canonical `RoadAlert` model is
  provider-independent and keeps different providers separate unless an authorised canonical id is
  supplied. No synthetic Waze or community data is produced.
- OSM enforcement data does not certify that a device is active. The UI describes it as mapped
  static data and never as an official live enforcement measurement.

## V6.4.2 place enrichment boundary

- The global V6.1 enrichment hold is replaced by an explicit, default-off rule for **Photon results carrying a verified OSM object type and id** (`N`/`W`/`R` + numeric id). The Overpass request asks for that exact object only; no coordinates, route geometry, place name or nearby search is sent.
- Apple places are never enriched by name or proximity. Google content remains isolated and out of scope.
- Opening hours, phone, website, cuisine, accessibility, payment, parking, amenities and verified Wikimedia/Wikidata references are shown only when present on the exact object. Every image keeps author/licence/source attribution.
- The 30-minute in-memory cache is keyed by exact OSM identity. Missing/deleted objects simply produce no details. Public Overpass pacing and availability still apply.

## V6.3.1 provider boundaries

- Google Places remains unavailable in-app under the no-Cloud, no-billing requirements. User-initiated Google Maps URLs remain available. No Vela or Kite code was adopted. [Decision and sources](GOOGLE_PLACES_INTEGRATION_POLICY.md)
- The traffic coordinator allows route-derived external matching only for OSRM and Valhalla routes. Apple geometry and route-derived probe positions are excluded. Autobahn and optional TomTom stay available where the independent route and actual observation support them. Point warnings carry their source and may appear as markers. Only measured spans are painted on the route. [Traffic providers](GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md)

Source review **2026-12-02**.

- Apple Maps and public MapKit continue to display Apple data and preserve Apple's notices. `MKDirections` results remain part of the existing transient guidance flow. The OSM service receives only a GPS-derived bounds query. Apple route geometry, step text, identifiers and viewport are excluded from requests, OSM cache and OSM graph. Attachment 6 §2 restricts extraction, reutilization, derivative databases, comparison for another mapping service, and persistence. The terms reviewed provide no clear authorization for the proposed Apple-route-to-OSM lookup or persistent association. Written permission or a suitable independent route-context source would allow a new review. [Apple Developer Program License Agreement, Attachment 6](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/#attachment-6)
- OpenStreetMap data is available under ODbL. The interface displays linked contributor attribution beside the information and in settings. OSM replies and the independent way graph are local to the app, and the repository and IPA ship no OSM database. If the project publicly distributes a substantial derivative database or outputs that trigger ODbL requirements, review and honor the corresponding access and share-alike terms before delivery. [OSM copyright and license](https://www.openstreetmap.org/copyright) · [OSMF attribution guidelines](https://osmfoundation.org/wiki/Licence/Attribution_Guidelines)
- Public Overpass is the live source for independent road data. Query volume is capped for personal use. There is no public instance failover for quota evasion. Plan an operator-approved, separately hosted or equivalent source before wider distribution. [Overpass instance guidance](https://dev.overpass-api.de/overpass-doc/en/preface/commons.html)
- `RoadCountries.json` is a public-domain European subset of Natural Earth Admin 0 countries v5.1.2 at 1:50m. Country ISO codes are `ISO_A2_EH`. Generalized boundaries are used only for conservative country and time-zone policy. Time and daylight saving use Foundation's system time zones. [Natural Earth input](https://github.com/nvkelso/natural-earth-vector/blob/v5.1.2/geojson/ne_50m_admin_0_countries.geojson) · [Natural Earth terms](https://www.naturalearthdata.com/about/terms-of-use/) · [IANA time-zone database](https://www.iana.org/time-zones)

## V4.1 reassessment of route-specific road objects

Review date **2026-12-02**. Apple documents custom MapKit overlays, including independent geographic coordinates, and preserves attribution through the native map. The overlay developer controls and is responsible for alignment and for representing actual object coverage. Attachment 6 §§1.1–1.2 and 2.1–2.5 govern permitted API use, notices, reuse, derivative databases, combined display and caching. Displaying an independently located object is technically different from selecting and attributing an object by matching it to Apple's route. The documentation reviewed did not explicitly clear that second operation for this implementation.

A GPS-selected OSM tile, entirely evaluated against the OSM graph, can drive current-road information and an independent map layer. Geographic proximity to a vehicle or Apple route cannot prove a particular signal, stop or crossing is on the planned route and applies in the travel direction. A nearby cluster would defeat the requested relevance requirement. Static OSM objects also provide no current signal state. This release keeps these objects and route-specific lane and sign associations pending. It preserves independent V4 data retrieval and display. It does not send Apple polylines, instruction text or route identifiers to external providers or combine their databases.

A documented permission for in-memory association would allow a follow-up with independent road geometry, approach direction, level, explicit node membership and short-lived annotations. Alternatively, an authorized independent route provider such as Valhalla or OSRM can own the route and matching data, with MapKit as an attributed display surface. See [the alternatives](ROUTING_ALTERNATIVES.md). [Apple agreement](https://developer.apple.com/support/terms/apple-developer-program-license-agreement/#attachment-6) · [MapKit overlays](https://developer.apple.com/documentation/mapkit/displaying-overlays-on-a-map)

## V6 Keyless Open-Data Audit (Vela Maps, Kite Maps, Photon, OSM, Wikimedia, MapKit Traffic)

Review date **2026-12-02**.

- **Vela Maps (`PimpinPumpkin/Vela`) & Kite Maps (`matteofx1/kite-maps`) audit:** Both projects are licensed under **GPL-3.0** and obtain Google ratings, reviews, hours, photos, and traffic without an API key by anonymously scraping Google Maps' undocumented public web endpoints and loading reviews via an offscreen WebView. Nova Maps **rejects** this approach and copies **no code** from either repository: unauthorized automated scraping violates Google Maps Terms of Service, fails reliability requirements (breaks on protobuf/HTML changes and bot/CAPTCHA gates), and conflicts with Nova Maps' public-API policy.
- **Google Places SDK / Paid APIs:** Excluded from V6 by explicit project decision — zero mandatory API keys, zero Google Cloud Billing, and zero Google SDK dependencies. Place Details instead offers standard 1-tap external links (`Open in Apple Maps`, `Open in Google Maps`).
- **Photon (`https://photon.komoot.io/api`):** Public keyless OpenStreetMap geocoder operated by Komoot under ODbL/OSM attribution. Used as the optional open-data search provider and fallback in `HybridPlaceSearchProvider`, with a polite `User-Agent`, 5-minute in-memory TTL cache, and request tracking (`OpenDataRequestTracker`).
- **OpenStreetMap Overpass API (`https://overpass-api.de/api/interpreter`):** In V6.1, automatic place-detail enrichment via Overpass, Wikidata, and Wikimedia Commons is **temporarily suspended** (`PlaceEnrichmentPolicy.isTemporarilySuspended = true` and `externalPlaceEnrichmentEnabled = false`) as an interim safeguard for F-004 (preventing false cross-business matches such as Hotel vs. Restaurant sharing a name) and F-005 (preventing automatic unconsented external requests on place selection). Zero place-detail requests are sent to Overpass, Wikidata, or Wikimedia in V6.1; full reconstruction with strict entity matching and explicit opt-in consent is scheduled for V6.4. Primary Apple Maps and optional Photon search remain fully functional with native provider details.
- **Wikidata (CC0) & Wikimedia Commons (CC-BY-SA / CC0):** Used lazily on-demand (skipped in Low-Data mode) only when a strictly matched OSM entity carries a `wikidata`, `wikipedia`, or `wikimedia_commons` tag. Every displayed photo preserves mandatory author (`Artist`) and license (`LicenseShortName`) attribution plus a link to Wikimedia Commons.
- **Public MapKit Traffic API boundary:** Apple's public `MKRoute` exposes traffic-adjusted `expectedTravelTime` and `advisoryNotices`, and `MKMapView.showsTraffic` renders real-time traffic on the map tiles, **but Apple provides no public per-segment traffic array on `MKRoute` and `showsTraffic` is map-wide rather than polyline-scoped**. Nova Maps never fabricates fake congestion segments: when structured `TrafficSegment` data is available, `TrafficRenderingEngine` renders full blue/orange/red/dark-red/closure segments inside the continuous dark-blue active route casing independently of surrounding-road traffic; when only Apple MapKit is available, `HollowRouteCorridorRenderer` renders a transparent-center blue-railed corridor revealing Apple's native traffic layer cleanly (controlled by an explicit user toggle with disclosure).

## V6.2 Global Traffic & Extended Road Intelligence Licensing

Review date **2026-12-03**. See [GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md](GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md) and [GLOBAL_ARCHITECTURE_POLICY.md](GLOBAL_ARCHITECTURE_POLICY.md).

- **Autobahn App API (`https://verkehr.autobahn.de/o/autobahn`):** Official German federal open data (Autobahn GmbH des Bundes, DL-DE-BY-2.0), keyless and free. Used solely as a regional adapter when a route traverses Germany (`DE`) with attribution and rate-limit respect.
- **TomTom Traffic API (Optional User-Key Adapter):** Disabled by default; zero hardcoded keys, zero billing. Activates only if the user explicitly supplies their own TomTom Developer API key (stored locally in iOS Keychain) and opts in, with `© TomTom` attribution and strict TTL caching/rate-limiting.
- **OSM Extended Road Intelligence (`turn:lanes`, `highway=traffic_signals`, `highway=stop`, `railway=level_crossing`):** Fetched inside the existing single GPS-derived `RoadTile` Overpass query (zero extra HTTP calls, 48h cache, ODbL attribution). Apple route geometry, step text, and route identifiers are never sent to Overpass. Road objects are active strictly during driving navigation and Free Drive (never during route planning).

## V6.3 Search Experience 2.0 & Google Places EEA Policy (2026-12-03)

- **Apple + Photon Hybrid Search 2.0:** Combines Apple `MKLocalSearch` and Komoot Photon (`photon.komoot.io`, OpenStreetMap ODbL) using real `osm_tag=key:value` category filters, TTL caching, and multi-attribute safe deduplication without creating derivative databases or storing OSM extracts beyond transient recent-place references.
- **Google Places (EEA):** The Places API and Places UI Kit have different permitted uses. The UI Kit's required Cloud billing setup prevents V6.3.1 adoption under the release constraints. See [the provider decision](GOOGLE_PLACES_INTEGRATION_POLICY.md).
- **External POI Enrichment Hold:** `PlaceEnrichmentPolicy.isTemporarilySuspended = true` remains enforced until V6.4.
