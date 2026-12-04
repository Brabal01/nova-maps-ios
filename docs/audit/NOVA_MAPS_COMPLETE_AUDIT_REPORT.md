# Nova Maps independent application audit

**Baseline** · V6.9 · 2.1.0 (45) · 4 December 2026 · Static application audit and bounded provider checks

## 1. Executive summary

Nova Maps can be packaged for device testing. Build 45 has no verified end-to-end app result for guidance, camera warnings, background execution, or recovery. The highest-priority routing issue is the public OSRM endpoint accepting walking and cycling profile paths and returning the same car-like geometry, distance, and duration as driving on two sampled routes. The navigation session also suspends accepted guidance during optional edits, records some skipped stops before accepting the replacement itinerary, and loses audible enforcement events before playback. Resolve these before broadening provider coverage or redesigning the HUD.

Waze data and routing are unavailable in Nova Maps. Official Waze deep links could support an optional external handoff. Waze for Cities and Transport SDK access depend on eligibility, approval and data terms. Road Intelligence uses independent map data and conservative jurisdiction rules. Camera warnings have multiple independently sufficient failure points in the current code.

**Finding totals** · 24 findings (P0 1, P1 9, P2 12, P3 1, U 1). See [finding register](FINDINGS.md) for severity, confidence, deterministic repro cases, change points and acceptance gates. The feature matrix marks two rows **BROKEN** at the evidenced layer. Waze and Google are **DEFERRED** capabilities. The reserved Waze enum and dormant Google code do not activate a production integration. No finding has a physical reproduction in this audit.

## 2. Audited branch, commit and version

| Item | Observed |
|---|---|
| Local and remote branch | `feature/v6-9-background-navigation-battery-stability` |
| Audited full SHA | `8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af` |
| Version / build / deployment | `project.yml:4–17` declares iOS 18.0, Swift 5 language mode, 2.1.0 and 45 |
| Latest compiled revision on branch | `83a87ee27d9c454040a1e49f5c5726b6e2057e71`. HEAD changes four Markdown files; source, config and workflows match that build. [Run and jobs](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054) |
| SideStore artifact | [Build 45 · NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054/artifacts/15854899102). GitHub API reported unexpired, expiry 18 Dec 2026, 16:29 Prague time. Downloaded through the authenticated GitHub connector and inspected in memory. ZIP SHA-256 `8ebb2b5a5a5f80159c1e5085f00c582bc0da53637d388d97d08c80e5241c153f` matches GitHub metadata. IPA SHA-256 `e5d2330aa49a1bb2e02cb1374bab1b30186ed6118199ba77afec6d1710eb6933` matches the embedded manifest. IPA size 5,106,484 bytes. |
| Branch CI history | 43 candidate failed in build/package on `0d58da7` ([run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47359170495)). The failed job logs identify missing Encodable conformance for NavigationRecovery and two RouteWaypoint-to-GeoPoint type mismatches at that older SHA. Revised 43, 44 and 45 build/package passed. All four branch runs are Fast IPA. |
| Latest test evidence located | The older default-branch [iOS build 46949189426](https://github.com/Brabal01/nova-maps-ios/actions/runs/46949189426) at `0dfebf061936dabfe9ff136b5c90b4948dfc4dca` on Xcode 27.2 passed eight XCTest cases and one ExplorerSmokeTests UI case according to the job log. The unit cases covered GeoPoint, search late-response protection and settings/library. The log shows one passing iteration per case. Results do not transfer to V6.9. |
| Contradictions | V6.9 tracking header calls 44 final and its manual inputs section still names 44. Its final checkpoint and GitHub agree on 45. The default branch advertises the historical iOS workflow, while the feature branch contains Fast IPA and Full Verification. See CI-001. |

## 3. Audit methodology

Read the V6.9 decisions before tracing implementation. Used Git source and history, production call sites, test and interaction inventories, name and reference searches, GitHub Actions REST run and job data, primary upstream documentation, and limited read-only provider requests. Driver journeys and deterministic event sequences are derived from source. Finding confidence distinguishes static behavior, provider responses, logic that still needs a controlled fixture and hardware-dependent behavior. All line references are to the audited SHA. Relative source names are rooted in this repository.

## 4. Actual coverage and limitations

[Coverage index](COVERAGE_INDEX.md) records the source/resource/script tree, the test methods located in every test file and the interaction candidate locations. Deep review concentrated on the app shell, provider adapters and boundaries, guided navigation and Free Drive, radar, audio, itinerary mutation, active traffic, search, place details, parking, recovery, release workflows and the visible SwiftUI surfaces. Many smaller files and historical tests were inspected by signatures, references or inventory only. Rendering edge cases, localization keys across every execution path, state-space combinations and the behavior of each control were not exhaustively audited. The button appendix distinguishes connected actions reviewed from the static inventory.

The inventory lists 133 production Swift files, 46 unit-test Swift files, 10 UI-test Swift files, 447 matching test declarations and 478 interaction candidates. These counts describe the source tree. No Xcode, iOS simulator or physical device was available on Windows. No XCTest, UI test, Release Smoke, accessibility session, profiling or installation was performed. No current device screenshot was independently inspected. Provider responses are narrowly scoped to the named endpoint and fixture. Availability, street-level data coverage, legality outside the reviewed jurisdictions and physical outcomes remain open.

## 5. Overall application health

| Area | Assessment |
|---|---|
| Build and distribution | Recent fast artifact exists. Manual verification registration and release claim are outstanding. |
| Routing and guidance | Provider boundaries and route validation are established. Mode validity and active edit transactions need release-priority work. |
| Road awareness | Connected to GPS and HUD. Coverage, policy, matching and delivery gates independently limit warnings. |
| Trip planning and recovery | Broad architecture and real directed matrices. Several edit and recovery paths need cross-layer tests. |
| Interface | Mature set of native components with competing navigation surfaces. Static interaction audit supports a map-first consolidation. |
| Maintainability | Existing provider seams, generation checks and native renderers provide a basis for incremental changes. |

## 6. Feature-status matrix

**Implemented, not verified** indicates a traced production entry point with no current app execution. **Partially working** identifies a source-confirmed limitation within a connected feature. **Broken** refers to the specified mode/path. A bounded provider success is evidence for that endpoint only. No app journey qualifies as **VERIFIED WORKING**.

| Feature and access | Status | Production and verification notes |
|---|---|---|
| Map pan/zoom, recenter, compass, pitch, layer and style | Implemented, not verified | Explorer and navigation use native map coordination. UI journey tests exist. Camera gesture ownership needs device checks. |
| Map traffic | Implemented, not verified | MapKit map layer, controlled by layers and native fallback. Separate from structured route paint. |
| Structured traffic, incident markers and attribution | Provider limited | Independent routes only. German motorway warnings plus opt-in TomTom samples. Freshness tests exist. |
| Route alternatives and faster offers | Implemented, not verified | Provider alternatives are validated. Active comparison issues a replacement request and checks corridor overlap. |
| Provider selection and Automatic | Partially working | Defaults persist and fallback is surfaced in route preview. iOS 18 excludes Apple cycling even when selected. OSRM capability issue and Apple avoidance omission below. |
| Driving, Apple/Valhalla/OSRM | Implemented, not verified | Direct route, alternative, multi-leg and Start flows exist. ETA and restrictions vary. |
| Walking and cycling, OSRM | **Broken** | Configured deployment returned driving-equivalent guidance for both profile paths in bounded test. ROUTE-001. |
| Walking, Apple and Valhalla | Implemented, not verified | Pedestrian matcher and route progression have fixture suites. Test dense junctions and wrong-side starts. |
| Cycling, Apple and Valhalla | Platform/provider limited | Apple iOS 26+ guarded. Valhalla bicycle costing. Cycling recovery excluded. |
| Transit planning and progress | Provider limited | Transitous plan and leg tracker wired. GTFS coverage and freshness vary. No recovery. |
| Avoid highways, tolls, ferries | Partially working | Native Apple highway/toll preferences and Valhalla costing are advisory. Apple ferry choice silently unsupported. OSRM explicitly omits driving avoids. |
| GPS filtering, location puck, tunnel prediction and reroute | Implemented, not verified | Confirmed fixes drive matching and decisions. Tick uses estimated positions for display and stale-state work. |
| Maneuvers, roundabouts, road refs, signboards | Implemented, not verified | Native or inferred evidence varies. Road references and exit numbers remain independent. Independent roundabout topology limited to acceptable provenance. |
| Lane guidance | Provider limited | Valhalla native lanes observed on deployment. OSRM native and OSM association have evidence-gated paths. Apple lane array unavailable. Voice conditional. |
| Manual preview, recenter preview, return live | Implemented, not verified | V6.8 UI tests and distinct camera authority. Verify drag completion, latest preview selection and automatic return. |
| Pause, resume, repeat, mute, audio route change | Partially working | Guided cues connected. Camera audio has separate loss paths. Verify output and interruptions on hardware. |
| Overspeed warning and speed-limit sign | Partially working | Requires consent, fresh road match and known limit. Free Drive audible warning unreachable through guided-only consumer. |
| Upcoming/advisory limits, signs, crossings, road attributes | Provider limited | OSM directional or topology-gated; branch ambiguity suppresses inference. Road fee catalog uses a limited country set. |
| Free Drive location, map and road HUD | Implemented, not verified | Independent current GPS match, foreground only, no route required. |
| Free Drive audible road alerts | **Broken** | Event producer reachable, voice consumer gated by guided progress and state. RADAR-001. |
| Fixed, red-light and average-speed camera visuals | Partially working | OSM relations, consent and allowed regions; incomplete source types, selection and continuity limitations. |
| Combined camera and mobile reports | Not implemented | Types exist. No matching combined parser or authorized mobile feed. |
| Waze data/routing and external Waze open | Deferred / not implemented | No production adapter or deep-link action. Diagnostics states unavailable. |
| Google Places | Deferred | Prior private-client code present with no active production wiring found. Apple + Photon remains the relevant route. |
| Address, business, suggestions, category, nearby and history | Implemented, not verified | Committed batches drive list and markers. Hybrid country and locality depend on real provider data. Cancellation and category UI fixtures exist. |
| Search this area, markers, clustering, dropped pin | Implemented, not verified | Viewport and selected place are tracked. Detail resolution and user action remain separate opportunities for simplification. |
| Place details, Directions, Save, share | Implemented, not verified | Apple details and exact-identity OSM enrichment. User actions connected. |
| Hours, contact, website, accessibility, photography, Look Around | Provider limited | Optional fields and eligible imagery only. No verified ratings feed and no general availability claim. |
| Planner multiple stops, endpoint reorder, locks, limit, undo | Implemented, not verified | Stable waypoint identities, ten positions, editor, undo and draft restore. Tests primarily schedule and optimizer helpers. |
| Directed optimization, hard/soft windows, visits, opening hours, depart/arrive, round trip | Implemented, not verified | Valhalla/OSRM matrix policy and constraint evaluation. Validate final route after reordering and actual DST/timezone cases. |
| Save, favorite, duplicate, restore and share itinerary | Implemented, not verified | Route library, interchange and draft recovery. Verify compatibility and preservation of constraints. |
| Active insert next/best, replace, reorder, optimize, remove, skip | Partially working | Route validation and generation gates exist; edit temporarily suspends guidance and skip bookkeeping is premature. |
| Arrived at stop, Stay, Continue, departure evidence | Implemented, not verified | Distinct lifecycle, persisted Stay and no instant advance. Verify physically. |
| Car park discovery and navigation handoff | Partially working | Approximate walk distance and source-aware metadata. One short approach look-up, independently sourced POIs. Occupancy unavailable. |
| Motorway service areas | Partially working | On-demand, latest reliable fix and consent. Nearby/forward heuristic gives no carriageway guarantee. |
| Saved pin collections, route recents, parked car, summaries | Implemented, not verified | Local stores, share/restore and clear/remove actions. Verify round trips, process kill and corrupt record behavior. |
| Backup import/export | Implemented, not verified | Local decoded interchange and backup safety helpers. Verify no partial writes on failure. |
| Recovery | Implemented, not verified | Driving 24 h, walking 12 h, cycling/transit excluded. Review notices and legacy/previous record handling exist. |
| Background guided navigation and adaptive resources | Platform limited | Core Location background modes and voice session configured. Current user permission, suspension and signing environment govern behavior. |
| Explicit offline deviation behavior | Implemented, not verified | Keeps route and suppresses unsuitable guidance. Online reroute requires reachability and a reliable fix. Offline routing is unavailable. |
| Diagnostics and JSON export | Implemented, not verified | Review/share path and bounded counters. Review source plus inspect an actual export on device. |
| Live Activities and Dynamic Island | Deferred | V11. No extension target. |
| Offline basemap/routes and live parking occupancy | Not implemented | No product guarantee or enabled provider. |

## 7. Highest-priority findings

Read [FINDINGS.md](FINDINGS.md) before implementation. Start with ROUTE-001, NAV-001, TRIP-001, RADAR-003, RADAR-001 and RADAR-002. In parallel establish the existing manual verification path (CI-001). Keep Waze status factual. Preserve the native polyline pipeline, provider provenance, conservative enforcement decisions, stationary Stay recovery and foreground-only Free Drive.

## 8. Radar system investigation

`RoadIntelligenceViews` and `NavigationSettings.RoadValues` define consent/enabled settings plus category, marker, visual, sound, voice and adaptive distance controls. Tone and speech default off. On driving fixes, `NavigationSession.receive` sends observed GPS to `NavigationRoadIntelligence.receive` independently of Apple route geometry. Source/fix age, 22 m accuracy ceiling, approved jurisdiction and enabled outputs determine the tile variant. Regular road data can operate where enforcement is suppressed. The tile uses 650 ms debounce, HTTPS Overpass, bounded response size, provider cooldown, 48 h tile and 72 h source bounds. Match accepted edges before reading enforcement sections. See [FINDINGS.md](FINDINGS.md) for the batch-prefetch exception to strict geography.

Overpass returns road ways and relation members from selected road nodes/ways. `SpeedCameraProvider.section` accepts typed relation tags, explicit role members, a unique directed path and valid on-path device geometry. `cameraEvents` selects current-way sections, respects direction/category and computes along-road remaining distance. It produces HUD state and native markers separately from a one-shot event. It marks an approach alerted for five minutes before the voice consumer accepts it. The audio consumer only runs in guided valid-instruction state, can suppress an event near a maneuver, and the voice service rejects it while busy. These are source-confirmed omissions independent of OSM coverage.

| Type | Production support and conditions |
|---|---|
| Fixed speed | Relations with `enforcement=maxspeed`. Standalone `highway=speed_camera` nodes are absent from this query/index. Existing relationship evidence is deliberately conservative. |
| Traffic-light | `enforcement=traffic_signals` plus validated direction, path and member device. |
| Average speed | `enforcement=average_speed`. Requires whole directed path and valid roles. Entry/exit samples feed a monotonic tracker. Graph install clears active measurement, even when relation identity survives. |
| Combined | Enum, labels and display cases exist. The production tag-to-kind switch cannot create combined enforcement. |
| Mobile and police | No authorized production feed. No static substitute. |

Localization and unit checks should include numeric/mph limits, locale-based conversion, sign availability and Czech speech. Stale source, low-quality GPS, border uncertainty, disabled consent/toggles, unrelated/ambiguous roads and unknown matching suppress output intentionally. A rejected match is insufficient evidence of an unmapped camera. The parser’s mixed-way test compares digitization relative to *each* way, rejecting a valid travel path solely because one bidirectional way was digitized the other way. A separate current-way lookup loses warning lead when a credible approach starts on a predecessor way. Move to per-segment direction and prove unique connected approaches before extending the look-ahead.

Add a bounded alert trace with stages `policy`, `query`, `graph`, `relation`, `road match`, `approach`, `delivery` and reason codes. Test a rotated/reversed OSM way fixture, device offset, tile seam, low-accuracy gap, repeated legitimate approach, speed/lead boundaries, legal transition, muted voice, busy audio, Free Drive lock and foreground return. An Olomouc acceptance run should use a pre-reviewed, legally allowed, correctly mapped public-road fixture and normal legal driving speeds. No location-specific live radar check was executed in this audit. Preserve detections based on road topology, current accepted location and evidence rather than proximity alone.

CZ and PL are the code allowlist, with interior geography and fail-closed unknown handling. Germany restricts driver use of enforcement-warning functions on multifunction devices. Switzerland’s Article 98a and FEDRO guidance support conservative suppression. France’s Code de la route addresses devices that warn of enforcement locations. Czech rules on interference must be distinguished from map-based locations. Keep existing conservative policy and verify each proposed jurisdiction and display, sound, marker and fetch behavior before deployment. [Germany StVO §23](https://www.gesetze-im-internet.de/stvo_2013/__23.html) · [Switzerland SVG](https://www.fedlex.admin.ch/eli/cc/1959/679_705_685/de) · [France R413-15](https://www.legifrance.gouv.fr/loda/article_lc/LEGIARTI000025111528) · [Czech Act 361/2000](https://e-sbirka.gov.cz/sb/2000/361) · [Repository policy and Poland sources](../RADAR_LEGAL_POLICY.md).


## 9. Waze integration investigation

`git grep -in waze` across tracked files found two production symbols, the reserved `wazePartner` source and an unavailable diagnostic row. No Waze provider, credentials, deep link or UI action consumes Waze. The historical implementation review found external approaches based on undocumented or restricted endpoints. Those were evaluated and declined. The audit did not retry them. See WAZE-001 and [repository history](../WAZE_INTEGRATION.md).

| Capability | Legitimate current feasibility |
|---|---|
| Open an existing Waze destination or start Waze | Official HTTPS app link. Native iOS can open it without API key, paid service or backend. Requires user action and communicates the chosen destination. Verify installed/uninstalled behavior. [Deep links](https://developers.google.com/waze/deeplinks/) |
| Routing inside Nova Maps | No public keyless Waze routing endpoint located. Approved Transport SDK partners have limited trip information handoff, including ETA, route points and turn details, tied to the Waze app. Eligibility is focused on transportation companies. [Transport SDK](https://developers.google.com/waze/intro-transport) |
| Congestion, alerts, closures, police/mobile enforcement | Waze for Cities provides approved data for approved polygons to eligible organizations. Its feed is a partner-ID/token URL. Eligibility, report types and display/caching/redistribution rights depend on the agreement. An embedded token in an unsigned distributed app is unsuitable. A lawful feed usually needs a credential boundary operated by the approved partner. [Eligibility](https://support.google.com/waze/partners/answer/10453062?hl=en-GB) · [Reader specification](https://support.google.com/waze/partners/answer/13458165?hl=en) |
| Submit government road closures or incidents to Waze | Approved partner publishing via CIFS or other accepted formats. This is a separate interface from feed retrieval. [Publishing specification](https://developers.google.com/waze/data-feed/overview) |
| Cost and terms | Waze traffic sharing for partners is described as free. Public redistribution, specific mobile/police coverage and keyless client access are unestablished. [Partner attribution](https://support.google.com/waze/partners/answer/10618825) |

Under current owner constraints there is no compatible in-app Waze data or routing path. Legitimate substitutes by capability are Apple basemap traffic, externally sourced regional closures with approved display terms, existing optional TomTom and independent mapped OSM enforcement where allowed. There is no verified live mobile-enforcement substitute in this branch.

## 10. Traffic provider investigation

MapKit basemap traffic is native. The Apple native fallback uses translucent route paint so the MapKit layer can show through and may also activate surrounding roads. It does not expose a congestion array. Native blue driving paint is route identity. It carries no free-flow meaning. In planning, `RouteFlow` requests snapshots for alternatives and presents coverage plus attribution. In driving, `NavigationScreen.startTrafficLoop` refreshes and stamps results by route identity. `TrafficRenderState` determines map traffic and route paint independently, except for the explicitly coupled native fallback. `TrafficProviders` checks matching provenance for every leg before adapter work. German motorway warnings contain incidents, not general segment speeds. Opt-in TomTom traffic samples on independent routes use measured current/free-flow speed if matched to the route. Production fixture synthesis was not found in the release traffic path. [MapKit traffic](https://developer.apple.com/documentation/mapkit/mkmapview/showstraffic) · [Repository provider research](../GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md).

No adapter, no matched observations, expiration and dropped non-fresh responses can each remove bands. Build 45 retains a still-fresh accepted snapshot across certain empty refreshes. `Sources/Map/GlobalTrafficProviders.swift:645–749` aggregates source timestamps and expires the combined snapshot using the earliest expiry. This can temporarily hide fresh coverage when a different source expires. A mixed incident-plus-flow clock fixture should guide the per-source retention change (TRAFFIC-001). Validate that incident-only German warnings can be shown with unavailable flow clearly, and that structured delay is not double-counted or added to an ETA that already includes traffic. Tests include `TrafficRenderingEngineTests` and `GlobalTrafficAndRenderingV62Tests`. No endpoint freshness or routes were sampled for TomTom, Germany, or Apple during this audit.

## 11. Routing and navigation findings

`RoutePlanningSession` owns drafts and calculation revisions. `RoutePlanningEngine` requests legs and assembles validated alternatives. `CompositeRoutingProvider` chooses provider candidates and preserves each option’s actual provider metadata, including fallback and known unsupported preferences. Calculation generation and cancel checks exist. A mixed route may contain legs from different providers, each retaining its own geometry and steps. The active and planner renderers use native MapKit polyline rendering.

- Automatic driving and walking try Apple → Valhalla → OSRM with fallback enabled. Automatic cycling tries Valhalla first and only includes Apple on iOS 26+. Explicit Apple cycling on iOS 18 selects a different eligible provider as the primary chain entry. Validate the displayed actual provider there.
- Explicit Valhalla uses Valhalla → OSRM → Apple, and OSRM uses OSRM → Valhalla → Apple. Individual provider availability and valid response determine success. Transit is Transitous only. Default provider preference, fallback and constraints should remain distinct.
- Valhalla attaches driving costing options, near-origin heading when provided, language and top-level `turn_lanes`. Its status returned engine `3.9.3-abbd278` and advertised `sources_to_targets`, `trace_route`, `trace_attributes`, `locate` and `route`. One read-only route with public Prague points and `turn_lanes: true` returned several native maneuver lane arrays, including a 64 active direction. This shows data availability for the sample. It cannot certify coverage or permission for larger workloads. [Valhalla request schema](https://github.com/valhalla/valhalla/blob/master/docs/docs/api/openapi.yaml).
- Both OSRM car, foot and bike URL-path probes returned matching full encoded geometry, distance and duration across the three profiles. ROUTE-001 is the release-priority mode issue. OSRM profiles are determined during graph preparation. [OSRM profiles](https://github.com/Project-OSRM/osrm-backend/blob/master/docs/profiles.md).
- Apple ferry omission is ROUTE-002. Apple freeway/toll and Valhalla avoidance use routing preferences. Preserve explicit wording for unsupported avoids and transparent route preview explanations on provider fallback.

Instructions combine provider-specific maneuver types and speech with canonical geometry, direction and local formatting. Valhalla relation between route references and sign exits stays explicit. The upstream maneuver enum identifies type 17 as straight ramp, while `Sources/Routing/ValhallaRoutingProvider.swift:328–334` maps it to generic straight. Preserve structured ramp semantics in a future fixture; verify icon and Czech speech before changing intended wording. See NAV-002. Native roundabout type and ordinal are used when present; text/topology fallbacks remain evidence-dependent. Test split exits, left/right-hand traffic and ordinal absence. [Valhalla maneuver enum at sampled version](https://github.com/valhalla/valhalla/blob/abbd278/proto/descriptors/directions.proto).

## 12. GPS and road-matching findings

`NavigationLocationProvider` owns guided location and heading; `LocationEngine` handles explorer context. `NavigationMotion`, `NavigationProgress`, `RouteGeometryIndex` and `RoadNetworkMatcher` implement distinct navigation and independent OSM matching. The navigation segment scorer considers continuity, direction and accuracy. Road Intelligence additionally imposes its own fix age/accuracy gates. GPS prediction in tick is display-oriented, while accepted input drives confirmed progress, arrival and rerouting. No confirmed predicted-fix corruption was found in the main receive/tick trace. Test repeated reports, adverse acceleration, sparse fixes, motorway parallel routes, opposite carriageway, interrupted tunnel and re-entry. Confirm no predicted travel enters average-speed or mileage buckets.

Driving uses a high-speed deviation path, deemed recovery GPS, freshness and distinct departure evidence. Walking uses a pedestrian match corridor and separate heading behavior. Walking and cycling require distinct runtime fixture tracks through junctions and pedestrian-/bicycle-only links. The 5 s stabilization path and no-noise GPS warning should be exercised after reconnect. The reliable route match is not a substitute for independent road-match correctness.

## 13. Lane-guidance findings

Three inputs are distinguished. Valhalla top-level `turn_lanes` returns allowed, preferred `active` and supported `valid` bitmasks, converted in travel order in `ValhallaRoutingProvider.swift:253–313`. OSRM uses first step intersection and lane validity. Independent OSM lane parse and maneuver association require provenance and directional evidence; current-road layouts and route-specific choices are separate. Apple cannot associate external route-derived maneuvers or geometry to OSM lanes. Verify only the independent current-road context is shown where applicable.

One OSRM presentation concern is that `OSRMRoutingProvider.swift:222–248` assigns recommended evidence to **all** arrows on a valid lane, including the straight arrow on a valid straight-and-right lane for a right turn. The documented `valid` field is lane-level. The lane glyph reads this exact per-arrow evidence for its color. Validate the legibility and actual voice behavior on device. See LANE-001. Keep the compatible arrow separate from the route-matching arrow. Test Valhalla lanes without active/valid preference, contradictory masks, left-hand travel layout, straight-through splits, roundabout approaches and route change mid-cue. V67 tests focus on semantics and lifecycle fixtures. [OSRM lanes](https://project-osrm.org/docs/v5.24.0/api/#lane-object) · [Nova lane design](../ADVANCED_LANE_GUIDANCE.md).

## 14. Road Intelligence findings

Road data derives from admitted highway types, direction, tag parsing, optional conditional timezones, matched OSM topology and source freshness. Upcoming limits require a numeric current speed and a unique named or referenced continuation within the bounded look-ahead. Known signal, STOP, give-way and crossing nodes require local geometry and applicable direction. Road fee catalog, advisory and truck restrictions have narrow source semantics; a mapped restriction never establishes legal compliance. Surface, signboard and speed limit detail are not globally complete. No authorized independent hazard network was found. Do not treat unknown or a stale tile as affirmative clearance. Include a signed-direction STOP, opposite fork, numeric mph and km/h, road class boundary, time-conditioned limit, motorway sign and no-data fixture. See [road intelligence architecture](../ROAD_INTELLIGENCE.md).

## 15. Search and place findings

`ExplorerView` commits typed, category/history and search-this-area requests through search entry handlers. `SearchEngine` debounces suggestions and checks request IDs before ranking and publishing. `HybridPlaceSearchProvider` integrates Apple plus Photon. Viewport filtering, identity and ranking feed a shared map/list batch, with async selection and details managed separately. Programmatic display updates follow a distinct path. Current taps are documented in the design appendix. Sources of locality risk include mixed provider ranking, search-area context and sparse Photon data. Test remote same-name result, another country or script, diacritics, search Retry and out-of-order cancellation. No current device timing or remote result incorrectly ranked was directly observed.

`PlaceDetailView` conditionally displays native and enriched data. `PlaceEnrichmentService.swift:114–139,229–243,315–350` gates exact Photon/OSM identity before requesting details. Phone, website, accessibility, supported hours, optional Wikimedia media and Apple Look Around depend on real provider data. No reliable ratings source. Place hours use a parsed subset and a regional timezone lookup, then store a verified-identity snapshot for itinerary use. The schedule snapshot currently stamps the device timezone even when a place calendar was used for display. The country-level timezone table is also imprecise in multizone countries. See TRIP-002. Google client artifacts remain dormant in the source; confirm compilation reachability independently before eventual cleanup. [Photon server and acceptable use](https://github.com/komoot/photon) · [Google decision](../GOOGLE_PLACES_INTEGRATION_POLICY.md).

## 16. Trip-planning findings

Stable waypoint IDs support up to ten total positions, intermediate drag order, endpoint moves, locks, visit duration, hard/soft time windows, departure/arrive-by, round trips, saved itineraries, favorites, duplication, sharing and undo. `RoutePlanningSession.requestOptimization` selects a matrix provider and scopes cross-provider opt-in. `ItineraryOptimizer` uses directed durations and distances, then a candidate itinerary proceeds through final route calculation and comparison. `ItineraryScheduler` preserves wait and visit semantics. No straight-line fallback for the planner’s matrix objective was observed. Apply uses the candidate plan held in the preview, but skips the separate draft persistence call (DATA-001). Regression domains include snapshot expiry, DST gap/fold, time constraint increase after the final route, explicit provider selection and preservation of IDs in import.

## 17. Active-navigation editing findings

Quick actions use the latest route/target identity and insertion offer token, and a final candidate can be reused if identity and freshness match. One matrix plus validation routing precedes many decisions. A detailed editor also exposes reordering, remove/skip and remaining-trip optimization. `NavigationStopEditor.swift:668–678` starts a free-standing Task for best insertion. Audit its cancellation/re-entry and avoid making a stale index actionable. Controlled timing remains needed to establish an incorrect commit in that path. NAV-001 and TRIP-001 are confirmed. Parking metadata must become transactional too (PARK-001). Preserve essential rerouting if constraints become infeasible, and ensure the explicit override reports the particular affected constraint.

## 18. Parking and motorway findings

Parking uses Apple and independent OSM/Photon nearby discovery, a bounded approach trigger and parking rank; clearance after V6.9 accepts vehicle-specific height fields. Approximate walking distance is not a calculated walk leg. Mapped capacity/fees/notes can be useful with provenance; no live occupancy. `checkParking` marks its discovery attempted before the calls, so transient errors can show no suggestions for one approach. Verify a bounded retry for empty vs error and whether fixing PARK-001 changes follow-up state. Guided parking selection preserves intended original destination only on an accepted transaction after repair. Parked-car store and walk-back entry points exist.

Motorway assistant has road context, nearby categories and on-demand `highway=services/rest_area` listing. Fuel, charging, restaurant, toilets and parking badges reflect tags when present. Its “ahead” inference is geographic rather than route-connected. Validate lawful access, detour and direction, and retain current-position-only requests, conservative consent and provider attribution. See PARK-002 and PERF-001.

## 19. Background navigation findings

Navigation settings and Info.plist expose background location and audio. `NavigationLocationProvider.configure` enables background updates during authorized guidance as applicable. Scene callbacks, session settings and the resource policy govern service lifetime. Guided sessions may retain a road session across a background transition. Free Drive stops the road session and location when backgrounded. Audio teardown should be explicitly tested and enforced as radar delivery becomes reachable. iOS controls permission, process suspension, termination and execution. Review 60-minute and multi-hour physical behavior, route instructions, reduced accuracy, screen lock and permission change. No silent audio or Live Activities support was found. No claim about battery gain is possible before measuring a controlled pair. [Apple background location](https://developer.apple.com/documentation/corelocation/handling-location-updates-in-the-background).

## 20. Audio findings

`NavigationVoice` serializes cues, can preempt with higher priority, retires obsolete utterances and configures a `playback`/`voicePrompt` session. Interrupted replay has a cancellable settle delay, short interruption window and current cue validation. Route change cancellation and AV callbacks arrive through separate tasks. Verify output removal, priority, ducking, mute during settle, handoff after interruption and loss of valid maneuver during editing. Radar events are not replayable and use a strict audio availability gate. See RADAR-001/002 and BG-001. [Apple audio session](https://developer.apple.com/documentation/avfaudio/avaudiosession).

## 21. Performance findings

Current mitigations include route spatial indexes, cached tiles, short-lived matcher and preview state, independent overlay reconciliation, refresh pacing, bounded diagnostics and memory-pressure policy. Largest unmeasured workload suspects are road-graph indexing and enforcement path construction on tile install, map geometry and annotation updates, on-device rendering during detent drag, repeated distance/ETA formatting with hot state and independent service tasks. PERF-001 describes a concrete ownership gap. Profile time, allocations and energy on build 45, then compare the same trip, screen, brightness and network on each change. Capture time-to-first-route/search, fix-to-HUD lag, tile decode/install time, overlay rebuild count, running requests, memory plateau and GPS recovery. Preserve native renderers and semantic identities. Simulated fixes assess workload but cannot prove physical energy use.


## 22. Full UI/UX findings

The proposed hierarchy keeps the map dominant, protects the next maneuver and moves rarely used navigation choices into one predictable drawer. Main-map search, rows and marker selection become direct route entry points. Design uses adaptive typography, map insets, button hierarchy and progressive disclosure throughout. [Screen-by-screen UI/UX audit](DESIGN_AND_CONTROLS.md).

## 23. Button audit

[Control dispositions and target behaviors](DESIGN_AND_CONTROLS.md) document production entry points, known behavior and proposed changes. [Control inventory](COVERAGE_INDEX.md) provides pinned source locations for the broader button, toggle, picker, menu and gesture sweep. No arbitrary no-op button was confirmed. The known empty cancel-role closures are real dismiss actions. The deliberately disabled mobile-camera switch explains the absence of an authorized feed. The functional issue behind apparently silent Free Drive warnings is in the event consumer.

## 24. Proposed Nova Maps design system

Use native adaptive color roles, one material layer, tabular guidance metrics, purpose-labeled actions, one primary button per decision, accessible groupings, readable dark mode and status that survives without color. Keep the existing iOS 18 material fallback and native route renderer. [Design system specification](DESIGN_AND_CONTROLS.md#proposed-nova-maps-design-system).

## 25. Screen-by-screen redesign

The [conceptual wireframes and surface proposals](DESIGN_AND_CONTROLS.md#conceptual-wireframes) cover the main map, search, place, planner, itinerary, guided driving, lane guidance, camera warning, Free Drive, parking and settings. The screen table adds current entry points, accessibility risks and existing components for secondary surfaces. These are text wireframes derived from source, with no simulator imagery.

## 26. User journeys

The [journey table](DESIGN_AND_CONTROLS.md#user-journeys) compares current and proposed actions across 16 representative tasks. Prioritize direct route entry from search, quick upcoming-stop choices, provider access from the planner, explicit “Resume guidance” and meaningful transport, voice and privacy labels. Preserve stop intent and explicit confirmation where necessary.

## 27. Architecture findings

`NovaMapsApp` constructs the root SwiftUI environment. `ExplorerView` connects map, library, search, route planner and navigation session. `NavigationScreen` owns much of the rendering and navigation UI task lifecycle. `NavigationSession` owns route selection, progress, lifecycle, clock, voice, parking, recovery, road information, diagnostics and resource policy. Location services and route provider implementations are separable. The provider abstractions and the transition controller offer useful reuse points. Native `MKPolylineRenderer` remains production for driving routes. Do not revive the removed custom driving renderer on this evidence.

Extract one accepted-itinerary transaction boundary, then consolidate scene ownership. Keep cross-provider geometry and step provenance validated at the leg boundary. For observation performance, introduce narrow view-facing presentation snapshots only where profiling shows invalidation churn. See ARCH-001 and [repository architecture](../../ARCHITECTURE.md).

## 28. Swift concurrency findings

Main-actor ownership serializes UI mutations but does not stop stale observations across awaits. Search generations and request cancellation are largely disciplined, as are replacement route generations and recovery cancellation. Transactional failures in TRIP-001 and PARK-001 exist even on the main actor. Service-area coalescing has a separate transport task, and active detail insertion has an unowned task opportunity. Route readiness checks should cover identity, task generation, after-await lifetime and an authoritative accepted fix.

Since `project.yml` sets Swift 5 language mode, admission plan is to run complete strict-concurrency diagnostics on existing configs, fix boundary values and task ownership, measure contention and migrate target by target. Verify delegate callbacks and teardown of AVFoundation and MapKit before switching language mode. No compiler upgrade or strict check was performed. [Swift 6 migration](https://www.swift.org/migration/).

## 29. Persistence and recovery

Saved places/collections, library and recent itineraries, optional trip summary, preferences, parked-car metadata, active navigation recovery and route drafts have distinct storage and release requirements. `PersistenceGuard` and import/export utilities validate class and size boundaries; inspect unavailable/legacy/corrupt states and protected backups on device. `NavigationSessionStore` encodes a validated envelope, retains a previous slot, prefers valid current or previous records, and attaches review notes for unresolved/unsupported records. This is logic-level preservation across write attempts. App termination and storage flush are device concerns. A 24 h driving / 12 h walking retention applies; transit/cycling excluded. Trip libraries are independent. Verify original destination, stable stop IDs, completed/skipped history and recoverable editor state (DATA-001, TRIP-001, PARK-001).

Trip history remains opt-in and saved car/history are individually removable. Verify actual import recovery with corrupt primary and usable backup, duplicate entries and legacy coordinates. Keep prefer-current behavior and move through schema versions with an immutable fixture corpus. Retain timezone provenance on new waypoint opening-hour snapshots (TRIP-002).

## 30. Security, privacy and licensing

| Data movement | Observed boundary and follow-up |
|---|---|
| Route endpoints and matrix inputs | Raw or selected waypoint coordinates go to the requested or fallback route provider. Ensure provider choice and cross-provider optimization consent reflect actual request recipients. Apple route geometry is guarded from external matching. Review mixed-leg and fallback cases with a redacted network capture. |
| Search and enrichment | Search text and contextual area can reach Apple and Photon under the selected mode. Exact identity OSM details use opt-in and entity IDs. Wikimedia queries depend on enrichment data and provider eligibility. Explain cross-provider fallback at access point. |
| Road intelligence | Overpass receives a geographic road tile; consent and jurisdiction matter. Service area sends the user’s observed current coordinate in a URL query. PRIV-001 records the contrast between the approximate-area disclosure and the exact coordinates sent by the distinct on-demand action. RADAR-003 identifies a source-confirmed policy divergence for prefetch. |
| Traffic credentials | Opt-in TomTom has a Keychain store. Ensure key-bearing service URLs never appear in exported diagnostics or user-visible error strings. Public endpoints’ limits and terms still apply. |
| On-device retention | Saved pins, destinations, parked car, summaries and recovery are sensitive. Data and backups should follow existing protection classes and retention rules. Verify iOS backup/import and uninstall/container behavior independently. |
| Diagnostics | `NavigationEventLog.export` and review UI limit and summarize operational data. Unit fixtures assert absence of personal values in synthetic export. Inspect actual exported JSON for raw location, route geometry, search text, destination names, Bluetooth names and credential values. |
| Apple, OSM and third parties | Honor Apple provenance boundary. Retain contributor and per-source attribution. Review terms before persisting, caching, redistributing or combining new sources. No specific unlawful data use established from the audit evidence. [Repository licensing policy](../DATA_LICENSING.md) · [OSM license](https://www.openstreetmap.org/copyright). |

## 31. Test coverage findings

The [test inventory](COVERAGE_INDEX.md) enumerates every tracked test suite and method by source. Representative coverage includes V69 store lifecycle, resource policy and log bounds, V68 schedule, insertion, active itinerary and preview, V67 lane semantics, V66 search/Valhalla/road data, routing and navigation replay, persistence/POI safety and older UI journeys. UI smoke traverses visible flows. A build 45 runtime result is absent.

| Suite groups | Existing assertion level | Verification gap |
|---|---|---|
| Speed camera and road intelligence | Parser, directions, matching, warning/section helper fixtures and some Debug UI | Full session alert output in Free Drive and guided, policy fetch, audio receipt, lane/road false positives |
| Routing and navigation | Provider decode, route assembly, fixture progression and replay | Configured deployment mode contract, optional edit + reroute + arrival interleavings |
| Itinerary, persistence and recovery | Schedule/helpers and lifecycle store records | Real accepted transaction plus disk snapshot, periodical location events, cross-zone migration and storage restoration |
| Search and UI | Fixture batches, category and screen journeys | Slow failing providers and real devices, UX / accessibility, repeated viewport and nested return |
| Resource policy and long session | Decision thresholds, logs and declared cache bounds | Thermal and power under sustained hardware, background life and request cancellation |
| Release Smoke | Basic coordinate search and navigation surface launch without Debug wiring | Release artifact on iPhone, packaging/signing runtime, real provider substantiation |

TEST-001 defines required execution evidence. Historical simulator success applies to the SHA in §2. There were no audited-branch unit, UI, Release Smoke, Full Verification or device results recorded in the available Actions history. Known branch build failures are recorded in §2. The existing failed-skip test asserts route identity and pending stops but omits skipped history. No specific existing test was proven flaky by this review. Timing-dependent waits warrant scrutiny if reruns show instability.

## 32. CI and distribution findings

Fast IPA workflow on the feature SHA checks out, uses XcodeGen, compiles arm64 SideStore Release, strips signing assumptions through the packaging path, validates Info.plist and package layout and publishes manifest+logs. It uses ref-scoped cancellation, manual dispatch and automatic feature/main triggers in the feature branch definition. Supported status is `UNVERIFIED — DEVICE TEST BUILD`. Package digest is separate from the ZIP digest. Full Verification has optional unit/UI/Release Smoke and exact test filters. Only successful required gates and the intended no-flake check qualify verified output. Release Smoke is a separate configuration path and should run even when a targeted debug filter is used, without marking the targeted run fully verified.

CI-001 blocks the documented manual feature-branch verification path through current default-branch workflow registration. Read-only GitHub evidence included the successful build, uploaded package and historical simulator logs. Independent ZIP and IPA digest verification matched both GitHub metadata and the embedded release manifest. The binary IPA plist declares bundle cz.novamaps.ios, 2.1.0 (45), iOS minimum 18.0, device family 1, iPhoneOS SDK 27.2 and background modes location/audio. The executable header identifies arm64 Mach-O. The 15 ZIP entries include both localizations, warning audio, privacy resources and road region data, with no embedded provisioning profile, signature directory or entitlement files. Actual SideStore and LiveContainer installation is unknown. Use one release SHA across checkpoints, key builds by source/manifest and avoid packaging a duplicate artifact unless needed for verification policy. Do not promote Fast artifacts by name change. [GitHub workflow dispatch requirements](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_dispatch).

## 33. Technology upgrade opportunities

| Technology / current state | Proposed adoption and timing | Value and costs / compatibility |
|---|---|---|
| Swift 5 language mode, current CI configured Xcode 27.2 | Complete strict-concurrency diagnostics, migrate targets in stages | Correctness and better compiler checks. Medium effort. No API key, app entitlement or iOS floor change. Audit of runtime isolation still required. [Migration guide](https://www.swift.org/migration/) |
| SwiftUI + UIKit MapKit bridge, iOS 18 baseline | Use native adaptive layout, semantic accessibility and view isolation in design phase. Gate newer appearances after verifying installed SDK and runtime. | Larger UI gains come from composition and state decisions. Keep native map bridge and stable overlays. No subscription or new runtime dependency. [SwiftUI](https://developer.apple.com/documentation/swiftui) · [UIKit](https://developer.apple.com/documentation/uikit) |
| MapKit directions and map traffic | Preserve native overview, attribution and optional Look Around; investigate Apple cycling on supported iOS and public API differences only | System data varies by region. No new key in app. Preserve iOS 18 alternatives and authorization; no structured traffic extraction. [MapKit](https://developer.apple.com/documentation/mapkit) |
| Core Location manager + AVAudioSession | Evaluate modern Core Location background sessions only after hardware baseline. Improve cue lifetime/acknowledgement first. | Medium/high migration risk; evaluate consent, Background Modes and SideStore/LiveContainer separately. No promise of more execution time or lower power. [Core Location](https://developer.apple.com/documentation/corelocation) · [AVFAudio](https://developer.apple.com/documentation/avfaudio) |
| Valhalla 3.9.3-abbd278 endpoint observed | Keep native lanes and directed matrix; bounded proof-of-concept for authorized trace/locate on independent data, independent of Apple geometry | No key observed for probed status/route. Additional usage depends on deployment policy, privacy, rate and possible hosting costs. Higher request and on-device complexity. [Valhalla OpenAPI](https://github.com/valhalla/valhalla/blob/master/docs/docs/api/openapi.yaml) |
| OSRM v1 public HTTP path, server build unknown | Gate mode claims by actual deployed profile. Later evaluate designated service profile and production-use permission | Immediate correctness benefit. Mode-specific hosting can cost money and processing. OSRM upstream language/profile features do not imply public-demo capabilities. [OSRM HTTP API](https://project-osrm.org/docs/v5.24.0/api/) |
| Photon public instance, deployment version unknown | Validate ranking and radius per existing instance. Respect usage policy. Self-host only if quality or quota needs justify it | Keyless demo path remains bounded. A host introduces infra and OSM obligations. [Photon](https://github.com/komoot/photon) |
| OSM + Overpass road and point data, API version unverified | Broaden parser only with replay evidence. Share request ownership and protect policy first. | No direct API-key need for current access. Coverage is mapper-dependent. Respect public usage, attribution and ODbL. [Overpass](https://wiki.openstreetmap.org/wiki/Overpass_API) · [OSM copyright](https://www.openstreetmap.org/copyright) |
| Transitous v1 plan, backend version unverified | Improve leg provenance, trip updates and recovery after road release work | Provider data coverage/feeds vary. Terms and service budget review before higher-volume usage. Native iOS plan can remain no mandatory key. [Transitous](https://transitous.org/) |
| MapLibre Native, no dependency in Nova | Optional feasibility for an independent offline map milestone only | Renderer alone supplies neither tiles nor offline routing. Requires tiles/styles, download rights, attributed data, storage and distribution compatibility. High cost and engineering effort; retain native MapKit baseline meanwhile. [MapLibre Native iOS](https://maplibre.org/maplibre-native/ios/latest/documentation/maplibre/) |

## 34. Missing feature opportunities

| Opportunity | Priority, risk and viability |
|---|---|
| Clear provider/fallback and “why no camera warning” diagnostics | Immediate. Uses existing route/road seams with bounded, privacy-safe reasons. High value with no new cost, key, entitlement or dependency. |
| Parking/service actual detour and accessibility attributes | After transactional navigation. User-initiated existing provider calls and independently verified access. No occupancy claim. Bounded cost and privacy impact through reused endpoint choices. |
| Walk/cycle mode-specific journey and quality confidence | After ROUTE-001. Use existing Valhalla modes and OS-supported Apple modes. Keyless if current terms cover use; external coordinates disclosed. |
| Local offline itinerary and last-known station/road context | Existing local data and actual freshness. Full offline routing requires fresh maps/graph, storage and terms. High complexity and device/container budget concerns. |
| Optional Waze handoff and approved regional closure feeds | External handoff is low effort and discloses a destination through explicit action. Regional feeds require separate lawful access and attribution. Live enforcement is intentionally unavailable until an approved source exists. |
| Accessible driving glance and personalizable density | Design phase. High value, modest runtime cost, no new data or entitlements. Share Minimal/Standard/Advanced logic and test each. |
| Transit freshness and V11 Live Activities | Defer. Transit leg model, regional feeds and recovery after road corrections. Live Activities require separate extension/signing/container assessment. |

## 35. Provider capability matrix

| Provider | Modes / participation | Traffic and lane provenance | Cost, auth and known constraints |
|---|---|---|---|
| Apple MapKit | Drive/walk and OS-gated cycling; search, context, POIs and imagery | Native map traffic and provider advisories, no external segment or lane array | System framework and regional support; no new API key; keep Apple geometry local |
| Valhalla endpoint | Drive/walk/bike, multi-leg via planner, directed matrix API | Native lane/maneuver arrays observed for one route; no general live traffic confirmed | Open endpoint responded without a key; limits and production-use policies apply |
| OSRM demo | Driving plausible; walking/cycling fail capability check on sample; v1 route/table | Native step intersection lane evidence where provided | Keyless probe; server version unknown; data graph determines profile |
| Transitous | Transit plan and leg tracking | GTFS/source-dependent trip information | Public service; check regional inputs/terms |
| Apple + Photon + Overpass | Hybrid search and independently attributed mapped details | OSM road graph, static enforcement, no live police | Keyless deployment paths, consent/eligibility and provider budgets |
| German Autobahn | Regional motorway warnings only | Incidents / closure evidence where valid | Open endpoint in code; no runtime sample |
| TomTom optional | Not a routing provider in app; samples eligible independent geometry | Real flow sample if matched | Opt-in key, quota, terms; no audited request |
| Waze/Google Places | Neither integrated in production | No ingested feed | Official options have separate scopes and conditions |

## 36. Physical-device acceptance plan

[Device and CI execution plan](DEVICE_AND_BACKLOG.md) covers setup, steps, expected behavior, failure signals, diagnostics and IDs for iPhone 14.

## 37. Recommended implementation phases

Run repair and acceptance preparation concurrently where they share no code. Confirm the release test gate early. Phase 1 stops unsafe provider output and preserves accepted route state. Phase 2 addresses radar and remaining functional correctness. Phase 3 redesigns proven flows. Phase 4 measures and refactors. Phase 5 formalizes release evidence. Phase 6 is optional. [Backlog and checkpoints](DEVICE_AND_BACKLOG.md).

## 38. Dependency graph

```mermaid
flowchart TD
  R["ROUTE-001 mode capability"] --> RP["ROUTE-002 provider UI"]
  R --> G["Provider fixture and device matrix"]
  N["NAV-001 accepted itinerary transaction"] --> T["TRIP-001 and PARK-001"]
  N --> U["UI-001 and UX-001 guidance redesign"]
  C["CI-001 manual workflow registration"] --> V["TEST-001 manual verification"]
  S["RADAR-003 policy gate"] --> F["RADAR-004 parser and continuity"]
  A["RADAR-002 delivery window"] --> D["RADAR-001 and BG-001 Free Drive"]
  F --> V
  D --> V
  G --> V
  T --> V
  H["TRIP-002 timezone and DATA-001 draft"] --> V
  U --> P["ARCH-001 performance and focused observation"]
  V --> Z["iPhone 14 acceptance evidence"]
```

## 39. Codex-ready implementation backlog

The [implementation backlog](DEVICE_AND_BACKLOG.md#implementation-backlog) maps every registered finding to an owner module, required changes, tests, acceptance, build checkpoint and rollback. Release verification applies to the exact resulting SHA when owner-approved.

## 40. Remaining uncertainties

- Actual iPhone 14 radio, GPS, speed, lane, camera, background and multi-hour behavior. Runtime defect frequency is unknown.
- Build 45 archive and manifest integrity were checked. SideStore and LiveContainer have separate install and runtime acceptance, both still pending.
- Motorway accessibility, parking candidates and camera relation coverage need real, legally suitable fixtures across multiple regions. No location-specific live camera data was fetched in this audit.
- Native traffic coverage, transit freshness, search latency and screen accessibility are unmeasured. Public service versions aside from the sampled Valhalla deployment are unknown.
- Some small components, localization keys, historic assertions and alternative state sequences received index or spot-check coverage. The controls inventory is a starting point for the device script, not an executed UI checklist.

## 41. Final recommendation

Treat build 45 as a device-test baseline. Remove unsupported walking/cycling use of the current OSRM deployment, keep accepted route guidance live through optional itinerary edits, fix stop and parking transactions, and close the enforcement prefetch and audio gaps. Protect validated local-time constraints and recoverable drafts. Register and run the existing Full Verification workflow after owner authorization. Prioritize physical driving reliability before increasing data breadth or UI density. Translate the tested workflows into the proposed map-first interface and measure their interaction and runtime behavior on iPhone 14.

