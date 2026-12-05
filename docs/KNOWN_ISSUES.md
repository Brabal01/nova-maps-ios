# Known issues & verified limitations

## V7 Final build 47 checkpoint

- The [41-test inventory](V7_REGRESSION_RESOLUTION_REPORT.md) supersedes the earlier UI failure count. Candidate test results and gesture behavior remain open.
- The bounded radar Overpass repeat returned HTTP 502 on both attempts. A single alternate-instance check returned no usable JSON. The independent OSM object API confirmed four previously recorded camera nodes and their tags. Candidate app rendering and physical driving remain pending.
- Stable Transitous returns stop times and timetable geometry. Fintraffic and MassDOT returned observed vehicle positions for their regions. Vehicle positions have no production adapter in this checkpoint. The [license review](V7_LICENSE_AND_TRANSIT_ELIGIBILITY.md) records the low-volume eligibility conditions, validated feeds and unresolved identity matching.
- Map, search, planner, place, guidance and settings have received implementation changes. The [QA report](design/V7_VISUAL_QA_REPORT.md) distinguishes baseline screenshots from pending candidate inspections.

## V7 (`3.0.0` build `46`)

- **Tests are not executed by Fast IPA.** Targeted Full Verification passed the radar, transit and existing speed-camera suites, but the broader unit suite still has 43 legacy failures and the UI suite 8 failures. Do not treat build 46 as fully test-verified.
- **Radar map display is source/parser-verified, not device-screenshot-verified.** A real Olomouc Overpass check returned 8 standalone cameras; the parser retains them. Actual marker rendering, tap targets and clustering on iPhone 14 remain to be checked.
- **Directional accuracy depends on OSM evidence.** A camera with no direction tag on a two-way road is intentionally map-only. `direction=both` is not treated as proof of applicability to both carriageways. A one-way road or numeric/cardinal bearing can qualify an alert.
- **Coverage varies by region and OSM activity.** Only CZ and PL are enabled by policy. No coverage claim is made for other countries.
- **Mapped data does not certify active equipment.** The UI states this. No synthetic production cameras, limits or directions are inserted.
- **Overpass is a shared public service.** Requests are bounded to small viewport boxes and cached, but the public endpoint may be busy or rate-limited. Provider failure is reported honestly.
- **Radar audio acceptance is verified in source and targeted tests only.** Physical speaker, Bluetooth, interruption, mute and busy-navigation behavior remain unverified.
- **Average-speed tracking is conservatively partial after GPS loss.** Missing fixes never accrue predicted distance.
- **Transit live vehicle positions are unavailable.** Transitous/MOTIS stable endpoints used here supply timetables, stop times and trip shapes, not observed vehicle coordinates. The app does not animate predicted vehicles.
- **Transit line geometry and line colours are not drawn on the map layer.** The stop-map response does not contain complete line geometry. Departure rows use provider-supplied line colours.
- **Transit departure boards depend on source realtime feeds.** Missing realtime is shown as “Scheduled”, never as “On time”.
- **Transit planner mode filtering/accessibility filters/platform exits are not implemented.** Existing journey planning remains the single accepted path.
- **The transit layer is not shown inside active navigation.** It is a browsing/planning layer in this foundation.
- **Premium UI/UX 3.0 and screenshot QA are incomplete.** See [V7 Visual QA](design/V7_VISUAL_QA_REPORT.md). No visual verification is claimed.
- **Remaining V6.10 audit repairs are not all closed.** OSRM mode-contract transparency, accepted-itinerary edit atomicity, lane-arrow correctness, opening-hours timezone and other audit items remain tracked in [the audit matrix](audit/AUDIT_RESOLUTION_MATRIX.md).

## V6.8 (`2.0.0` build `42`)

- **Build 42 is the current compile/package candidate:**
  [run 47350757509](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509)
  **succeeded** at `2872a1a`; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509/artifacts/15849478290),
  `4,906,149` bytes, ZIP digest
  `sha256:1298b71dfe9e29b211cb1a23d14a6ebb4879f8f1122e257d59ebec2b607eb846`,
  `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. The IPA SHA-256 is inside the
  artifact manifest; it was not extracted on this host.
- **No automated test has been executed on this Windows host.** `V68ManeuverPreviewRecoveryTests`,
  `V68ManeuverPreviewUITests`, `V68TripPlannerTests`, `V68InsertionPlannerTests`,
  `V68ActiveItineraryTests` and the existing suites require manual Full Verification.
- **Preview latency separation is instrumented, not measured on a device.** The local snapshot
  index, target-cache hits/misses and rebuild time are exposed in the existing live diagnostics
  overlay. MapKit base-map tile loading and uncached remote imagery remain outside application
  control and are not claimed to be instant.
- **Opening hours depend on verified exact-identity OSM enrichment.** Unknown hours are neither
  open nor closed. A hard requirement without reliable hours is reported as unverifiable and the
  itinerary is not marked feasible.
- **Time-dependent optimization is not provided by the tested Valhalla deployment.** Arrive-by and
  matrix comparisons use static estimates and are labelled as such. OSRM matrix optimization is
  rejected when avoidance preferences cannot be honored.
- **Exact optimization scope is bounded.** Held-Karp exact search applies to fixed endpoints and
  ordinary static travel times; hard windows/opening hours use a constraint-aware bounded search,
  and unlocked endpoints use a deterministic heuristic. No global optimality is claimed for those
  cases.
- **Best-position insertion without Apple matrix consent uses a route-position suggestion.** It is
  validated by one real Apple route and is explicitly labelled as not time-optimal. With consent,
  one Valhalla/OSRM matrix request ranks positions by directed travel time.
- **Remaining-trip optimization requires at least two intermediate stops and explicit user action.**
  It performs one matrix request and one full-route validation, shows a comparison, and installs
  only after Apply. It never runs automatically in response to traffic.
- **Parking metadata is only as reliable as the mapped source.** Apple POIs provide discovery;
  exact-identity Photon/OSM results may add fee, height, capacity, access, type and opening hours.
  Capacity is not live occupancy, walking distance is straight-line until a pedestrian route is
  calculated, and unsupported fields stay unknown.
- **Motorway assistant reuses verified route/road data.** It does not invent exit numbers, service
  availability, prices or live charging status. Service discovery is user-initiated and limited to
  the existing Apple+Photon search; a dedicated Overpass `highway=services`/`rest_area` query was
  not added in this build.
- **Parked-car saving is explicit.** No automatic detection or background tracking is used, and no
  live parking availability is claimed.
- **Trip history is opt-in and local-only.** Active recovery now preserves completed and skipped
  stop identities, provider, preferences, schedule and visit metadata; it still does not persist a
  continuous location trace.
- **Advanced display mode reuses existing verified contextual surfaces.** No new verified
  motorway-service-area dataset, prices, opening hours or live charging availability was added.
- **No local Xcode; build 42 is a compile/package candidate only.** XCTest, Release Smoke and the
  physical iPhone 14 checklist remain mandatory.

## V6.7 (`1.9.0` builds `36`/`37`)

- **Build 36 compiled and packaged only.** Build 37 remains the final candidate; automated XCTest,
  Release Smoke and physical iPhone 14 acceptance must run separately. Compilation is not runtime
  acceptance.
- **Native Valhalla lane availability is route/deployment-dependent.** The public `3.9.3` endpoint
  returned `lanes` with top-level `turn_lanes: true`; a different deployment or an individual route
  may return none. The UI handles absence honestly and never switches providers solely for lanes.
- **The V6.6 “no Valhalla lanes” note is superseded.** The earlier probe used a request shape that
  did not place `turn_lanes` at the top level. Native lanes are now verified for the tested
  deployment.
- **Independent OSM lanes require Road Intelligence consent.** The shared Overpass tile, cache-first
  prefetch and graph connectivity are used; there are no per-junction or per-lane requests. OSM lane
  coverage and tagging quality vary by region; missing or inconsistent arrays are withheld.
- **Apple remains isolated.** Apple route geometry, step text and identifiers are never associated
  with OSM lane topology. A current-road mapped layout can appear in Road Intelligence details only
  and is not a route-specific recommendation.
- **Roundabout and turbo limitations.** A verified exit ordinal alone never selects an approach
  lane. Independent roundabout approach lanes are withheld until the exit association is verified.
  Turbo internal trajectories, spiral lanes and solid-marking crossings are not inferred; no explicit
  turbo tag/relation is implemented in V6.7.
- **OSM connectivity relations are sparse.** V6.7 uses turn indications, access, counts and
  destination arrays. It does not invent lane-to-lane connectivity.
- **Lane voice, signboards and camera framing are compile-verified only.** Czech wording and
  priorities require the physical checklist.

## V6.6 (`1.8.0` builds `33`/`34`/`35`)

- **Builds 33, 34 and 35 compiled and packaged only.** Build 35 is the final V6.6 artifact.
  Automated XCTest and UI journeys have not been executed on this Windows host. The targeted
  `Full Verification` workflow and physical iPhone 14 checklist remain mandatory before claiming
  runtime acceptance.
- **Category-search fix is compile-verified, not device-verified.** The delayed SwiftUI callback
  and local-filter regressions are covered by unit tests and a deterministic UI journey, but the
  results require a Full Verification run and a real-device confirmation.
- **Local eligibility can produce an honest empty state.** Sparse rural areas may need the explicit
  “Search wider area” action. The filter never expands silently to distant cities.
- **Photon category coverage depends on the public demo instance.** The q-less `include=osm.*`
  path is verified against `photon.komoot.io`; another Photon deployment may expose different
  categories or limits. Apple POI search remains the primary provider and fallback.
- **Valhalla metadata depends on the configured deployment.** The tested public endpoint exposes
  `text`/`consecutive_count` sign elements and no `is_route_number`; some ambiguous numeric
  references are deliberately omitted instead of guessed. Lane guidance is unavailable because
  no `lanes` array was returned even with `turn_lanes: true`.
- **Road attributes depend on OSM tagging.** Conditional or implausible height, width, weight,
  length and access values are omitted. A missing attribute is unknown, not a claim that no
  restriction exists. Mapped signs never represent live signal, gate or enforcement state.
- **Road-fee catalog is country-level.** It contains verified official-source entries for Czechia,
  Slovakia, Austria, Germany, Poland and Hungary, no prices and no reseller links. It does not
  prove that a specific route requires a vignette; countries outside the catalog are unknown, not
  toll-free.
- **No new regional traffic provider was added.** Waze, Google Places, live Czech NDIC/ŘSD and
  mobile enforcement remain unavailable under the existing constraints.
- **No local Xcode; Fast IPA compiles/packages only.** Manual `Full Verification` is required.

## V6.5 (`1.7.0` build `29`/`31`)

- **Waze is unavailable.** No authorised keyless read source exists. Vela's PR #861 is closed and
  non-functional; Kite's GeoRSS/RT path uses account registration and device impersonation and was
  not copied. No Waze toggle, marker, voice prompt or fixture is presented as live data.
- **Mobile enforcement is unavailable.** The category, provider seam and disabled settings row are
  present, but no live source is approved. No fake markers or generic-police-to-camera mapping.
- **Czech live incidents are unavailable.** The ŘSD/NDIC live flow requires an operator agreement;
  no authorised keyless feed was added.
- **Average-speed sections depend on complete OSM enforcement relations.** Relations whose anchors
  are ways, whose section members are incomplete, or whose directed path cannot be resolved inside
  the loaded tile are rejected rather than guessed. A section spanning beyond the tile may not be
  measurable.
- **Partial measurement is not a full-section average.** If the entry was not observed, the card
  labels the reading partial and uses only observed distance/time. A gap over 12 s removes the
  measured average until a new observed segment starts.
- **Camera warning policy is not a legal guarantee.** The CZ/PL allowlist is the initial operating
  policy, not a current legal assessment for every device type. No new country was enabled.
- **No local Xcode.** Builds 29 and 31 compiled and packaged; build 32 is the final artifact.
  Automated XCTest and UI journeys require manual `Full Verification`. Physical iPhone 14 evidence
  is pending.

## V6.4.2 (`1.6.2` build `28`)

- **Apple roundabout exit numbers remain text-only.** Public MapKit supplies no structured exit field, and the documented Apple/OSM boundary prevents associating Apple route geometry with independent topology. An instruction without an ordinal intentionally stays blank. Valhalla/OSRM can use structured counts and verified topology; the settings screen explains the difference.
- **Turbo and heavily split roundabouts may stay unknown.** The counter requires an unambiguous directed ring, approach and departure match; it never guesses from turn angle. Adjacent or linked roundabouts may also remain unresolved.
- **No live cross-provider audit was executed on the Windows host.** The in-app diagnostics expose detected, verified, provider/text/topology and unresolved counters for representative device routes.
- **Place enrichment is opt-in and limited to Photon identities.** Apple places are never enriched by name/proximity. Missing/deleted OSM objects leave the section unavailable. Public Overpass availability/pacing can still delay enrichment.
- **Holiday/seasonal opening hours are not evaluated offline.** Such schedules show normal weekday ranges plus an explicit limitation and no confident open-now badge.
- **Search marker labels remain MapKit annotation titles.** The collision pass decides which labels are forced visible, but MapKit can still move/hide a whole marker at extreme density.
- **Native traffic bands are native `MKPolylineRenderer` polylines with butt caps.** Adjacent measured bands share endpoints; a sub-pixel seam is possible at extreme zoom. No custom renderer was reintroduced.
- **Automated tests:** `Fast IPA Build` compiles/packages only. `V642MapSearchNavigationTests`, the aligned UI journeys and all updated suites require manual `Full Verification`. Physical device acceptance is pending.
- **Fast IPA build 28:** [run 47228314697](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697) succeeded; artifact `NovaMaps-SideStore-Fast` (`3,868,626` bytes) is `UNVERIFIED - DEVICE TEST BUILD` with tests `NOT RUN`.
- **Physical iPhone 14 evidence:** none for build 28 at the time of writing.

## V6.4.1 (`1.6.1` build `24`) - Checkpoint 2 (build 22/23 compile fixes)

- **Google review text, rating distribution, owner responses, popular times and live busyness are unavailable.** They are not part of the anonymous public response; obtaining them requires Google's rendered/authenticated page (hidden WebView or signed tokens), which Nova Maps does not load. The detail sheet shows rating and review count only, and says photographs are unavailable when they are.
- **Google photos depend on the public gallery RPC.** It currently returns 10 photos per page in a limited anonymous session (50 requested). Pagination and photo categories are not implemented; categories additionally require the rendered page.
- **Google metadata is memory only.** Opening the same Google place again after process restart re-fetches it; recent places and saved pins retain only provider identity and coordinates.
- **Native traffic bands are new overlays.** They are native `MKPolylineRenderer` lines with butt caps; adjacent bands share explicit endpoints, and rounding at sharp turns may show a sub-pixel seam at very high zoom. This is a visual limitation, not a correctness issue.
- **Automated tests:** `Fast IPA Build` compiles and packages only. `V641GooglePlacesCompletionTests`, `V641RoutingRendererRecoveryTests` and the updated renderer suites require a manual targeted `Full Verification`.

## V6.4.1 (`1.6.1` build `21`) - Checkpoint 1

- **Driving traffic colours are temporarily suppressed.** Build 21 draws a solid blue route with a casing through native `MKPolylineRenderer` overlays only. Measured congestion bands (orange/red/dark red) and the gray traveled prefix are not painted; the data pipeline and diagnostics are intact and native band overlays are scheduled for build 22.
- **The Directions crash is not confirmed fixed.** Removing the custom renderer is evidence-driven, but only the iPhone 14 reproduction can confirm it.
- **Automated iOS tests:** `Fast IPA Build` compiles and packages only. `V641RoutingRendererRecoveryTests` requires a manual targeted `Full Verification`.

## V6.4 (`1.6.0` build `20`) — Checkpoint 3

- **Google Places is experimental and opt-in.** It relies on the public Google Maps web interface, which is undocumented and may change or restrict access without notice. A restriction makes the provider unavailable and the app falls back to Apple + Photon; it is never bypassed.
- **Google metadata coverage is partial:** name, address, coordinates, feature/place IDs, rating, review count, website, category and open/closed text. Phone, photos, full review text and popular times are not fetched and are shown as absent.
- **Google autocomplete** reuses the search endpoint rather than the separate suggestion endpoint, so each keystroke is a heavier request; the provider is rate limited and circuit-broken.
- **Rights to Google data are separate from the source-code licence.** The provider stays experimental until its availability, permitted usage and stability are verified.

## V6.4 (`1.6.0` build `19`) — Checkpoint 2

- **Search camera:** the rendered-viewport cap, padding pre-compensation and strong title matching are implemented and unit-tested, but the Šantovka/Olomouc field behaviour still needs an iPhone 14 confirmation.
- **Camera authority covers browse / search / selected place / route planning.** Active navigation and maneuver preview keep their existing controllers; they are modelled in the coordinator but not yet claimed by `NavigationScreen`.
- **Google Places unchanged in this build** (Checkpoint 3 scope).

## V6.4 (`1.6.0` build `18`) — Checkpoint 1

- **Directions crash root cause still unconfirmed:** no `.ips` report from the iPhone 14 exists yet. The two deferred MapKit/CoreGraphics vectors found on the real path (transparency-layer inflation in `SegmentedDrivingRouteRenderer`, un-world-clamped `MKMapRect` in `MapGeometrySafety.safeMapRect`) are fixed, and the transition defects are fixed, but physical reproduction is still required before declaring the crash resolved.
- **Search camera and Google Places are unchanged in this build.** Excessive zoom-out, search relevance and the Google provider are Checkpoint 2 and 3 scope.
- **Automated iOS tests:** `Fast IPA Build` compiles and packages only. A manual `Full Verification` run is required to execute `V64RoutingRecoveryTests`, `V64DirectionsFlowUITests` and the Release smoke suites.

## V6.3.3 (`1.5.6` build `17`)

- **Physical iPhone 14 crash root cause unconfirmed without `.ips`:** No `.ips` crash report from the physical iPhone 14 crash in V6.3.2 was available during implementation. All P0/P1 runtime crash, OOM, MapKit geometry, and concurrency vectors identified by static audit were fixed (`SegmentedDrivingRouteRenderer`, `Dictionary(uniqueKeysWithValues:)`, `MapGeometrySafety`, `Task.sleep` clamping, `InteractivePanel` bounds, `MapCanvas.dismantleUIView`, corrupted cache self-healing), but physical device launch & field testing on iPhone 14 is still required before declaring the build stable.
- **Automated iOS tests:** `Fast IPA Build` compiles and validates the Release SideStore IPA only (`automatedTestsStatus: "NOT RUN"`). Manual Variant A `Full Verification` (`run_release_smoke: true` + `test_filter: NovaMapsTests`) is required to compile and run the V6.3.3 unit suites and Release smoke tests on simulator.
- **Unchanged external blockers:** Google Places production integration and live Czech DATEX II/TPEG traffic flow remain unavailable under project constraints; `PlaceEnrichmentPolicy.isTemporarilySuspended = true` remains intact until V6.4.

## V6.3.2 (`1.5.5` build `16`)

- The default Apple route has native map-layer traffic where available. Current permissions do not establish on-route matching with independently measured traffic. Czech flow from ŘSD/NDIC requires a subscriber agreement and live coverage validation. Existing optional TomTom data can inform an eligible independent route when a directed measurement matches.
- Google Places Text Search needs a credential, and the published billing-free Demo Key is prototype-only. A production integration within Nova Maps' requirements remains blocked. [Google Places policy](GOOGLE_PLACES_INTEGRATION_POLICY.md)
- Overpass returned an HTTP 502 capacity response for a production Olomouc tile probe. Device diagnostics distinguish tile availability, graph matching and map annotations. iPhone 14 field acceptance is pending. [Recovery report](V6_3_2_RECOVERY.md)

## V6.3.1 (`1.5.4` build `15`)

- Google Places UI Kit requires a billing-enabled Cloud project and an app API key. The consumer web interfaces examined do not provide an authorized developer data feed. [Integration decision](GOOGLE_PLACES_INTEGRATION_POLICY.md)
- Apple MapKit provides a zoom-dependent map-wide traffic display. Apple routes use solid blue by default and can opt into a translucent fallback. Independent traffic adapters cover only verified, matched observations on supported route providers. [Traffic provider research](GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md)
- Field acceptance is pending. Recheck the reported V6.3 roundabout icon, Prague zoom-dependent traffic, rapid maneuver swipes and panel gestures on iPhone 14. [Acceptance checklist](V6_3_1_GOOGLE_NAVIGATION_POLISH.md)

## V6.3 (`1.5.3` build `14`)

- **Audit Findings Resolved in V6.3:**
  - **F-006 (Resolved — Implemented, simulator verification pending manual Full Verification):** `HybridPlaceSearchProvider` + `HybridSearchQualityEvaluator` now augment sparse or low-relevance Apple search results with Photon/OSM results instead of acting solely as an empty-result fallback.
  - **F-007 (Resolved — Implemented, simulator verification pending manual Full Verification):** `PhotonPlaceSearchProvider` now uses official Photon `osm_tag=key:value` category filters across all 13 global categories.
  - **F-024 (Resolved — Implemented, simulator verification pending manual Full Verification):** `PlaceResult.areLikelySamePlace` enforces multi-attribute deduplication (provider ID, strict name, compatible category, non-conflicting house number, `≤ 35 m`) so distinct businesses in the same building are never merged.
- **Google Places research:** V6.3 reserved a provider identity without Google network access. V6.3.1 records the integration decision above.
- **Fast IPA Build Verification Status:** `NovaMaps-SideStore-Fast` is an `UNVERIFIED — DEVICE TEST BUILD` (Release compile + strict IPA validation passed; automated unit/UI/smoke tests `NOT RUN` until manual `Full Verification`). Latest successful run: [47159886674](https://github.com/Brabal01/nova-maps-ios/actions/runs/47159886674) on `72e5996` (artifact `NovaMaps-SideStore-Fast`).
- **V6.3 test suites not compiled by Fast IPA:** `Fast IPA Build` builds only the app target, so `V63NavigationAndRenderingTests`, `V63PedestrianMapMatchingTests`, and `V63SearchAndGlobalMatrixTests` are compiled and executed only by the manual `Full Verification` workflow. Invalid initializer call sites found by static review were repaired in `72e5996`, but no compile/run evidence exists yet; the first `Full Verification` run may still surface failures.
- **External POI enrichment remains suspended (F-004 / F-005 — Deferred to V6.4):** `PlaceEnrichmentPolicy.isTemporarilySuspended = true` remains intact.
- **Physical iPhone 14 feedback:** The owner tested the V6.3 Fast IPA and reported issues with roundabouts, preview interaction, traffic and panel gestures. The V6.3.1 section links the follow-up device checks.

## V6.2 (`1.5.2` build `13`)

- **Global keyless per-segment live traffic coverage (External Blocker — F-001):** No universal free, keyless global live traffic flow API exists without violating provider terms or scraping. Release V6.2 supports keyless German federal motorway open data (`AutobahnOpenTrafficProvider`) and optional user-configured TomTom live traffic (Keychain API key, OFF by default). Outside covered regions without a user key, Nova Maps uses the fixed `HollowRouteCorridorRenderer` Apple Native Traffic fallback (transparent center revealing Apple's native traffic layer, with clear disclosure that MapKit shows surrounding roads too) and never fabricates congestion segments.
- **Apple MapKit Attachment 6 Isolation:** Apple `MKDirections` routes remain strictly isolated from external servers. Straight-through lane guidance, traffic lights, railway crossings, and stop signs during default Apple driving come from the independent GPS-derived OSM `RoadGraph` tile (when Road Intelligence is enabled); route-planning lane guidance appears when using structured providers (OSRM/Valhalla).
- **External POI enrichment remains suspended (F-004 / F-005 — Deferred to V6.4):** `PlaceEnrichmentPolicy.isTemporarilySuspended = true` and `externalPlaceEnrichmentEnabled = false` are preserved unchanged from V6.1.
- **Physical iPhone 14 field verification pending:** Simulator verification and pixel-level unit rendering tests run in Xcode 27.2 CI; live driving GPS, real-world Olomouc Vejdovského roundabout approach, Bluetooth audio ducking, and SideStore upgrade checks remain pending on physical iPhone 14 hardware.

## V6.1 (`1.5.1` build `12`)

- **Real-time per-segment traffic data in Release (Deferred to V6.2):** Public Apple `MKRoute` does not expose per-segment congestion arrays. Release V6/V6.1 uses Apple MapKit's native traffic layer inside a translucent blue corridor fallback without fabricating congestion segments. Real per-segment traffic data integration is tracked for **V6.2 — Route Rendering & Traffic 2.0**.
- **External POI enrichment temporarily suspended (F-004 / F-005 — Deferred to V6.4):** Automatic OpenStreetMap Overpass / Wikidata / Wikimedia Commons place-detail enrichment is intentionally paused in V6.1 (`PlaceEnrichmentPolicy.isTemporarilySuspended = true`) to prevent misattributed business details (e.g., Hotel vs. Restaurant sharing a name) and unconsented external requests. Apple Maps and Photon search + native details continue working normally.
- **Physical SideStore upgrade check pending:** Automated Release IPA validation confirms bundle structure, `PrivacyInfo.xcprivacy`, localizations, ARM64 architecture, and absence of Debug fixtures, but does not replace live SideStore/LiveContainer installation and upgrade verification on a physical iPhone 14.

## V5.1

V5.1: the physical V5 crash has no confirmed stack trace. For V6, verify provider availability of regional sign conventions and direction-specific roundabout geometry. Visual and physical-device acceptance require a build from the candidate commit.

1. **Physical iPhone field testing pending**: All V5 changes were engineered on Windows without a local Mac/iPhone. Live GPS behavior, Bluetooth audio ducking, lock-screen background execution, and real-world driving accuracy require verification on a physical iPhone via SideStore IPA.
2. **CI build status**: Compilation and XCTest / XCUITest execution on Xcode 27.2 occur in GitHub Actions (see `docs/PROJECT_STATUS.md` for the latest verified run status).
3. **Public routing demo servers**: Valhalla (`valhalla1.openstreetmap.de`), OSRM (`router.project-osrm.org`), and Transitous (`api.transitous.org`) are free public community endpoints with fair-use limits and no commercial SLA. High-volume production use would require self-hosting or a hosted key.
4. **Live Activities Widget Extension**: `NavigationActivityState` maintains a single-source telemetry snapshot synchronized from `NavigationSession`, but no separate WidgetKit extension target or App Group entitlement is added to `project.yml` so that the unsigned SideStore target remains viable under free Apple account 3-App-ID limits.
5. **Apple `MKDirections` structured data limits**: Apple's public `MKRoute.Step` API still does not expose lane guidance, highway shields, or structured roundabout exit counts; those appear automatically when routing via Valhalla/OSRM (or when explicitly selected in Advanced Settings).
6. **Underground metro / tunnel positioning**: Without GPS signal underground, `TransitNavigationTracker` estimates stop progress from GTFS/real-time schedules and explicitly marks the status as `Estimated`.
