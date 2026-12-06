# Changelog

## 3.0.0 build 49 — Blue night-mode redesign, P1 keyboard fix & full stabilization

- **P1 keyboard & search panel:** Removed manual double keyboard inset in `ExplorerView`; native SwiftUI keyboard safe area now owns keyboard occlusion with zero map gap above the keyboard and full scroll reachability. Added zero-gap UI assertions and Czech dark-mode regression coverage.
- **Blue night-mode design system:** Adopted dark-first navy surfaces (`#0B1220`, `#121C2E`, `#1A263A`, `#22314A`) with luminous blue accent (`#78AFFF`, `#071A34` button foreground) and light royal blue (`#1D4ED8`).
- **Unified navigation & map controls:** Consolidated all Explorer modal sheets under `SheetCoordinator`, moved My Location to bottom-right thumb reach above the dock, consolidated 2D/3D into `FloatingLayersPanel` with 44pt close hit target, made Compass contextual, and removed duplicate Map layers from Settings.
- **Search, planner, guidance & radar:** Distinguished HTTP 429 throttled vs offline vs unavailable search failures while preserving user queries, cancelled overlapping Photon suggestions, invalidated previous-mode routes immediately on `RoutePlanningSession.setMode`, added `MapCanvas` manual gesture fallback for maneuver preview, fixed radar/transit double-debounce resets, and added mode-specific guidance views (`FreeDriveBottomBar`, `ModeGuidanceBadge`).
- **Public transport & library:** Added shared `TransitousRequestCoordinator` (host budget, Retry-After, GET coalescing), bounded 60s foreground active-trip refresh keyed by `tripID` without auto-boarding, unified `LibraryExperience` (Places/Routes/History over existing storage keys), and off-main `LocalLibrary.previewImportAsync` validation.
- **Verification:** 1,340/1,340 EN/CS localization parity (0 duplicates, 0 diffs), new unit/performance tests (`V7PerformanceAndStabilityTests`, `SearchJourneyTests`, `RoutePlanningTests`, `V7TransitFoundationTests`), and 3 uninterrupted E2E UI journeys (`V8EndToEndJourneyTests`).

## 3.0.0 build 48 — V7 visual review corrections

- Radar and transit detail sheets use the solid adaptive surface. The road consent action explicitly names what is skipped in English and Czech.
- The search viewport exposes an accessibility container. The maneuver cue and preview status have separate reading order and interaction regions. The camera test fixture starts stationary to keep the gesture lifecycle under test.
- The complete unfiltered [verification run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524047249) is tracked separately from the prior build 47 evidence.

## 3.0.0 build 47 — V7 Final checkpoint

- Active itinerary edits validate replacements while guidance continues. Failed or cancelled skips preserve the accepted itinerary and skipped-stop history. Recovery accepts a stationary stop that also appears in completed history.
- The OSRM deployment serves driving only. Routing and matrix requests enforce the same mode rule. Route previews identify actual providers, fallback and unsupported avoidance preferences.
- Radar markers have independent map consent and remain visible with driving warning categories disabled. Debug coverage exercises the real marker presentation and camera details.
- Browse, search, place, planner, guidance, Free Drive and settings use the adaptive white/charcoal and teal system. The teal actions retain the blue driving-route palette.
- Transitous serves line listings, trip details and ordered stops. Journey filters, scheduled and updated times, cancellations and attribution use the verified provider contract. The online prototype and [distribution conditions](docs/V7_LICENSE_AND_TRANSIT_ELIGIBILITY.md) are recorded separately.
- [MIT](LICENSE) and [third-party notices](THIRD_PARTY_NOTICES.md) ship in the app bundle. Original V7 artwork and a synthesized warning cue replace assets with unresolved provenance.
- The [build 47 Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47519727316/artifacts/15932238905) passed package validation at `a7862cc`. It is an unverified device test build.
- [Regression inventory](docs/V7_REGRESSION_RESOLUTION_REPORT.md) and [visual baseline](docs/design/V7_VISUAL_QA_REPORT.md) recovered from CI. Full candidate verification and hardware acceptance remain pending.

## 3.0.0 build 46 - V7 Radar Engine 3.0, Public Transport Foundation & Premium UI/UX 3.0

- **Radar acquisition:** standalone `node[highway=speed_camera]`, documented enforcement relations and relation member geometry are requested in a bounded Overpass query. The old relation-only query could not return the 8 standalone Olomouc cameras found by a live check.
- **Canonical repository:** stable source identities, source timestamps, direction evidence, limits, section length, deduplication by node identity, bounded 6 h/48 h cache, 20 s pacing, cancellation and backoff.
- **Independent map layer:** radar markers no longer require a route, road match, speed limit or audio permission. States distinguish loading, available, empty, stale, unavailable, restricted, unknown region, consent required and too-wide zoom. Markers cluster and open a source-honest detail sheet.
- **Approach and alerts:** fixed, red-light, average and standalone devices use direction-safe current-way and unambiguous forward-corridor matching. Unknown direction remains map-only. Free Drive and guided driving share an explicit detected/pending/delivered/expired/suppressed lifecycle; busy audio is retried instead of consumed.
- **Average speed:** graph replacement preserves tracking only for equivalent section length; GPS gaps remain partial; no distance is inferred from predicted positions.
- **Prefetch:** predictive topology requests no longer include enforcement; enforcement acquisition is current-fix only.
- **Settings/diagnostics:** redesigned Radar and road alerts settings, consent flow, category/audio separation, preview tone and privacy-safe diagnostics.
- **Public transport:** Transitous `/api/v6/map/stops` layer, stop detail, realtime-aware departure board, local favorite stops, and `/api/v6/plan` journey planning. Live vehicle positions are not invented because the stable API does not expose observed coordinates.
- **Verification:** Fast IPA [47453014313](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313) compiled and packaged build 46 at `0a42967`; artifact [15902997315](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313/artifacts/15902997315), `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN` in the Fast manifest. Targeted Full Verification passed 13 radar, 5 transit and 10 existing speed-camera tests ([camera run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014411)). The broader unit suite executed 430 tests with 43 legacy failures outside radar/transit. Screenshots and device checks remain open.
- **Open:** Premium UI/UX 3.0 redesign, screenshot QA, remaining V6.10 functional audit repairs and physical iPhone 14 acceptance.

## 2.1.0 build 45 - V6.9 Background Navigation, Battery Intelligence & Long-Trip Stability

- **Recovery v2:** canonical lifecycle (navigating, paused, arrived at stop, staying at stop, preparing, awaiting confirmation, completed) plus separate completed/skipped visit history. A restored arrived/staying stop reopens stationary, requires explicit Continue, never repeats the completed stop and never drops the next destination. Legacy V6.8 records migrate.
- **Transactional persistence:** versioned envelope with SHA-256 integrity, primary and previous-valid slots, write validation before replacement, 24 h driving / 12 h walking retention, cycling and transit unsupported until V7. An unresolved newer stop never destroys a valid record; review-only records are restored but never auto-routed.
- **Intermediate stops:** arrival no longer auto-advances. `continueAtStops` requires six distinct reliable fixes over ten seconds, mode-specific speed, 20 m accuracy and distance beyond the stop radius. Explicit Stay overrides the preference and movement alone cannot cancel it.
- **Insertion:** one directed matrix rejects every position that projects a hard arrival-window or verified-opening-hours conflict before ranking. Manual insertion requires an explicit override, the final calculated schedule is validated before a user edit replaces the active route, matrix estimates are labelled separately from validated routes, and the validated alternative is reused when still fresh. Stale sheet indices are rejected.
- **Parking:** only `maxheight` / `parking:maxheight` are vehicle clearance; generic `height` is never promoted.
- **Background lifecycle:** essential location, progress, maneuvers, Czech voice and recovery stay session-owned. Optional traffic refresh is cancelled when the map is not visible. Free Drive remains foreground-only. No silent-audio keep-alive.
- **Battery/thermal/memory:** one automatic resource policy with hysteresis (Balanced, Battery Saver, Maximum Accuracy), observing Low Power Mode, thermal state, memory pressure, GPS quality, speed and maneuver proximity. Accuracy is never reduced near a maneuver or while walking. Memory pressure releases only reconstructible caches.
- **GPS/offline:** 5 s display-only dead reckoning preserved; one spoken GPS-loss notice per genuine outage after ~60 s; five-second stabilization before ordinary rerouting; offline deviation stops obsolete guidance, avoids polling and retries once through the request gate when connectivity returns.
- **Audio:** one-second cancellable interruption replay with strict route/maneuver/cue-window/state validation; output loss cancels speech and never restarts through the speaker; music ducking and speech priorities preserved.
- **Motorway service areas:** user-initiated, cache-first Overpass lookup for `highway=services` / `highway=rest_area` within 30 km of the user's own reliable fix, direction-aware, with mapped-facility attribution and no live-availability claim.
- **Diagnostics:** runtime section plus privacy-safe counters for transitions, memory pressure, recovery writes, accepted/rejected fixes, audio events, thermal state, Low Power Mode and policy.
- **Build 43:** Fast IPA [47361449170](https://github.com/Brabal01/nova-maps-ios/actions/runs/47361449170) succeeded at `501bbe7`; artifact `5,039,073` bytes, ZIP SHA-256 `5d76fddfcc9c4e113d66e4ca7d5dbc79f4d394f5aa9b648df599b0c01c19f970`.
- **Build 44 (intermediate):** [47363243398](https://github.com/Brabal01/nova-maps-ios/actions/runs/47363243398) succeeded at `79f80f7`; artifact `5,107,375` bytes, ZIP SHA-256 `df0a2b1d1eed2f0c07d60bce989a06d3fa3023c46febba9a17bd88da20019d4e`.
- **Build 45 (final):** [47364402054](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054) succeeded at `83a87ee`; [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054/artifacts/15854899102), `5,107,627` bytes, ZIP SHA-256 `8ebb2b5a5a5f80159c1e5085f00c582bc0da53637d388d97d08c80e5241c153f`, expected IPA `NovaMaps-v2.1.0-SideStore.ipa`, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. The IPA SHA-256 is inside the artifact manifest.
- **Manual verification:** [Full Verification 47411880567](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567) failed at `44ba880`. The package passed validation. A UI test compilation error blocked Debug and Release Smoke before any test case ran. [Diagnostic IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567/artifacts/15884222243).
- **Open acceptance:** physical iPhone 14 checks for SideStore and LiveContainer. Live Activities are deferred to V11. Google Places and Waze remain deferred.

## 2.0.0 build 42 - V6.8 Checkpoints 2-4: Active Itinerary, Recovery, Parking & Premium Polish

- **Active itinerary:** remaining-trip schedule projection with arrival, waiting, planned visit, final arrival and soft/hard conflicts; visit/constraint editing; reorder, skip and remove; completed/skipped history preserved across route replacement.
- **Insertion:** directed matrix best-position insertion with one matrix request, plus a route-position fallback validated by one real Apple route when matrix consent is absent. Confirmation is required before replacing the active route; failures preserve the original itinerary.
- **Remaining-trip optimization:** explicit matrix comparison followed by one full-route validation; the accepted route is installed only on Apply and only while the current fix still connects. Locked stops, hard windows and the original destination are preserved.
- **Map selection:** native MapKit feature selection plus dropped-pin fallback; distance, added-time estimates and verified opening status; next/best/destination actions.
- **Recovery:** completed/skipped identities, provider, preferences, schedule and visit metadata persist locally; a review sheet offers Continue or Discard. Unfinished planning drafts are stored separately and can be restored or discarded.
- **Parking:** Apple+Photon suggestions with exact-identity OSM fee, height, capacity, access, type and opening details where mapped; approximate walking distance, confirmation, original-destination preservation and walking continuation. Parked-car marker and walking return added.
- **Premium driving:** Free Drive → navigation transition; advanced motorway assistant using verified limits, tolls, restrictions and exits with user-initiated service search; trip summary planned-visit and arrival comparison.
- **Display modes:** Minimal hides the secondary maneuver and rich contextual strips; Standard remains the default; Advanced adds itinerary progress, final arrival and motorway context. Existing toggles remain authoritative.
- **Build 42 verification:** Fast IPA [47350757509](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509) **succeeded** at `2872a1a`. Artifact [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509/artifacts/15849478290), `4,906,149` bytes, ZIP digest `sha256:1298b71dfe9e29b211cb1a23d14a6ebb4879f8f1122e257d59ebec2b607eb846`, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`. Expected IPA `NovaMaps-v2.0.0-SideStore.ipa`; targeted Full Verification and physical iPhone 14 acceptance remain mandatory.

## 2.0.0 build 40 - V6.8 Candidate: Active Navigation, Parked Car, Trip Summary & Display Modes

- **Active navigation:** native MapKit place selection through `MKMapFeatureAnnotation`, quick add-next/best-position insertion, explicit destination replacement, direction-aware insertion planning, remaining-itinerary reorder/skip, completed/skipped history, and stay/continue at intermediate stops.
- **Parked car:** local-only save/update/remove with optional notes and floor/section, plus walking navigation back to the car. No background detection or tracking.
- **Trip summary:** observed route distance from reliable progress, completed/skipped stops, planned vs observed arrival/distance, and optional local-only history (off by default, deletable).
- **Display modes:** Minimal, Standard and Advanced presentation ceilings. Existing individual toggles remain authoritative; safety warnings stay available in every mode.
- **Smart alternatives:** offered route final arrival and difference are shown without inventing stop-level savings.
- **Build 39 checkpoint:** Fast IPA [47338495783](https://github.com/Brabal01/nova-maps-ios/actions/runs/47338495783) **succeeded** at `f4ef6bb`; artifact `NovaMaps-SideStore-Fast`, `4,580,063` bytes, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.
- **Build 40 verification:** Fast IPA [47341079250](https://github.com/Brabal01/nova-maps-ios/actions/runs/47341079250) **succeeded** at `e525993`. Artifact [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47341079250/artifacts/15845261051), `4,665,209` bytes, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`. Expected IPA `NovaMaps-v2.0.0-SideStore.ipa`; SHA-256 is inside the artifact manifest. Targeted Full Verification and the physical iPhone 14 checklist remain mandatory.

## 2.0.0 build 38 - V6.8 Checkpoints 0-1: Maneuver Recovery & Smart Trip Planner

- **Manual camera ownership:** a dedicated `maneuverPreviewManual` state keeps the selected maneuver, preview marker and instruction while the user pinch-zooms, pans or rotates. Gesture completion no longer restores automatic preview framing.
- **Gesture correctness:** a pure multi-recognizer tracker begins ownership on the first gesture and releases it only when every simultaneous or cancelled recognizer has ended.
- **Zoom retention:** the user's preview zoom factor is preserved across ordinary swipes, recentered on the new junction and clamped only when the junction would otherwise be unreadable. `Vycentrovat pokyn` restores automatic framing without leaving preview.
- **Latest selection wins:** monotonic preview generations reject stale camera frames; a delayed frame from the gesture's starting generation cannot reclaim manual ownership. Nearby transitions use 0.26 s, far transitions and Reduce Motion reposition immediately.
- **Preview latency:** `ManeuverPreviewIndex` caches the resolved upcoming sequence and a bounded camera-target window. Ordinary GPS/SwiftUI updates no longer rebuild the full maneuver list, and preview browsing issues no routing requests or route-overlay rebuilds.
- **Canonical itinerary:** ten positions, origin/destination drag reorder, role reassignment, locks, reverse, undo, planned visit durations, soft/hard arrival windows, public titles and endpoint fixing.
- **Scheduling:** forward and arrive-by schedules include visits, waiting, overnight opening hours, whole-visit checks, local time zones and DST. Verified exact-identity OSM hours are captured into saved trips; unknown hours never imply open or closed.
- **Optimization:** directed Valhalla matrix and OSRM table providers; Held-Karp exact search for ordinary static trips; constraint-aware exhaustive or bounded heuristic search for hard constraints and unlocked endpoints; explicit Apple cross-provider consent; final full-route validation with the selected provider; comparison sheet with matrix-vs-validated honesty.
- **Saved trips and sharing:** favorites, private notes, duplicate with distinct identity, share preview with default exclusion of private labels, notes, precise coordinates, route geometry and restricted provider data.
- **Verification:** `V68ManeuverPreviewRecoveryTests`, `V68ManeuverPreviewUITests`, `V68TripPlannerTests` and the `--ui-test-preview-68` fixture added. Fast IPA [47336300516](https://github.com/Brabal01/nova-maps-ios/actions/runs/47336300516) **succeeded** at `4d06fa2` (1m 36s). Artifact [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47336300516/artifacts/15841004096), `4,489,754` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. Targeted Full Verification and physical iPhone 14 acceptance remain mandatory.

## 1.9.0 build 37 - V6.7 Complete: Straight-Through, Signboards & Lane Voice

- **Straight-through guidance:** contextual lane guidance is attached to a verified straight-through junction without creating a synthetic navigation maneuver. A nearer straight-through context outranks a farther canonical maneuver; native/provider lanes win on ties.
- **Highway signboards:** provider-first native card with verified exit identifier, interchange, typed road shields and prioritised destinations. Regional styling for CZ/SK/DE/AT/PL/HU and other European countries, UK and US/CA; neutral otherwise. OSM text is never invented.
- **Road shields:** typed badges are shared by the main HUD, secondary strip, signboard and route instruction list.
- **Lane voice:** natural Czech/English single and multiple lane instructions, one preparatory cue at ~60% of the display window, optional immediate cue, duplicate prevention and Full/Alerts/Muted respect. Lane voice toggle and Early/Normal/Late timing.
- **Camera:** motorway/exit/fork tightening, consecutive-turn framing and bounded widening for a tall lane/signboard HUD.
- **Networking:** predictive prefetch covers the next two relevant guidance maneuvers within the existing 3 km horizon, 600 m cadence, 16-tile bound and 20 s pacing.
- **Verification:** Fast IPA [47323615169](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169) **succeeded** at `5ce08f1` (3m 21s). [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169/artifacts/15834787555) is `4,166,409` bytes, digest `sha256:2a7d3aaebe4f4759e8a50c644aecb86a1bc1dac73e1b34928e9e3b90f69e4367`, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`. Targeted Full Verification and physical iPhone 14 acceptance remain mandatory.

## 1.9.0 build 36 - V6.7 Checkpoint 1: Lane Intelligence Foundation

- **Native Valhalla lanes:** `turn_lanes: true` is sent at the top level; `directions`, `valid` and `active` bitmasks are decoded. `active` is preferred, `valid` is recommended, directions alone are not a recommendation. Native availability remains deployment-dependent.
- **Canonical evidence model:** preferred, recommended, compatible, available, restricted and unknown, with per-direction evidence, source kind, maneuver/approach/departure identity and destination fields.
- **OSRM hardening:** boolean/string/absent `valid` decoding; `none` is unknown rather than a fabricated straight arrow.
- **Independent OSM lanes:** direction-aware parsing, count/access/destination validation, approach/departure graph connectivity and turn restrictions. Proximity-only, parallel-road and opposite-carriageway matches are rejected.
- **HUD correction:** the unconditional current-road lane fallback is removed. Only provider-native maneuver lanes or contextual lanes carrying the exact maneuver identity are shown. Apple current-road layout remains in Road Intelligence details, labelled as mapped layout.
- **Road references:** `secondaryRef` no longer duplicates a primary reference when no human name exists; bare numeric references equal to a provider exit number are rejected; road-like aliases no longer become primary street names.
- **Verification:** Fast IPA [47319967435](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435) **succeeded** at `ff3fa9f` (1m 58s). [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47319967435/artifacts/15833935227) is `4,102,673` bytes, `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.
- **Tests added:** `V67LaneGuidanceTests`; V6.2 straight-through expectations updated to the explicit evidence model.

## 1.8.0 build 35 - V6.6 Final: Directional Road-Sign Relevance

- **Final relevance fix:** STOP and give-way nodes carrying an explicit travel direction are accepted even at a shared junction; undirected shared-junction nodes remain suppressed. This preserves the conservative side-road protection while honoring direction-specific mapped signs.
- **Final artifact:** build 35 is the final V6.6 SideStore IPA. Build 34 remains a verified checkpoint artifact.
- **Verification:** Fast IPA [47310358810](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810) **succeeded** at `8b7e719` (3m 58s). [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47310358810/artifacts/15829860619) is `4,039,124` bytes, digest `sha256:06e7b793774dbabab93551427c73f8bb3ad0cff112bf90be54ec2ed27ac2ce94`, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`. Targeted Full Verification and physical iPhone 14 acceptance remain mandatory.

## 1.8.0 build 34 - V6.6 Checkpoint 2: Global Road Intelligence 2.0 (verified)

- **Typed road attributes:** road class, surface, access, toll, advisory limit, layer, lanes, bridge/tunnel, destination and height/width/weight/length restrictions are parsed from the existing independent OSM tile. Conditional, implausible or ambiguous values are omitted instead of guessed.
- **Canonical road signs:** typed restrictions and direction-verified mapped STOP, give-way and railway-crossing objects now form one presentation model. Give-way is fetched, matched, counted and rendered with a distinct marker.
- **Upcoming limits:** the independent OSM forward-corridor prediction now runs during guided navigation as well as Free Drive; side roads, junctions and conditional changes remain excluded.
- **Presentation and settings:** critical height/weight/access restrictions and unpaved surfaces appear in the road context; a new toggle controls them; current-road attributes and give-way counts appear in diagnostics.
- **Toll and vignette catalog:** verified official-source entries for Czechia, Slovakia, Austria, Germany, Poland and Hungary, with vehicle category, requirement type, official link and last-verification date. No prices, no reseller links and no country-level claim presented as a route requirement. A route toll hint names traversed countries with verified entries.
- **Tests:** `V66RoadIntelligenceTests` covers attribute parsing, conditional omission, direction-aware access, imperial conversion, the canonical sign model and the fee catalog.
- **Verification:** Fast IPA [47309236734](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734) **succeeded** at `7d31cb8` (4m 38s). [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47309236734/artifacts/15828123494) is `4,038,953` bytes, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.

## 1.8.0 build 33 - V6.6 Checkpoint 1: Category Search & Valhalla Recovery

- **Category search root cause:** the main-panel category tap is executed while the search field is focused. The programmatic `search.query` assignment re-entered `SearchEngine.queryChanged`, cancelled the committed category request and started a 260 ms autocomplete. The upper strip worked because it is only visible while unfocused.
- **One committed search action:** the upper strip, main panel, typed category, category suggestion and history all resolve through `SearchEngine.submitCategory`. Programmatic display text is assigned inside the engine and is isolated from the TextField's user-typing binding; no arbitrary delay is used.
- **State ownership:** monotonic request generations and autocomplete cancellation counters reject late callbacks; a committed category batch cannot be replaced by a stale suggestion. Focus changes and provider switches no longer clear a committed result.
- **Local relevance:** category and local-chain searches use `clamp(1.25 x visible radius, 10 km, 35 km)` around the manual map context. Distant results are removed from the batch, list, markers, counts and camera targets. Explicit locality, remote and international searches are not filtered; `Search wider area` bypasses the local radius; an empty local result shows the honest empty state.
- **Photon categories:** category retrieval now uses q-less `include=osm.*` filters with `bbox`, `lat/lon` and a bounded limit. Apple POI search remains primary and is augmented below six local results. Verified Olomouc examples such as Kikiriki, Hi5h and La Boca Grande remain eligible without the category word in their names.
- **Valhalla metadata:** `street_names`/`begin_street_names` are split into human names, aliases and verified references. `exit_name_elements` are interchange names, never road numbers; `exit_number_elements` remain exit identifiers; `exit_branch_elements` feed verified branch references; `exit_toward_elements` remain destinations. Bare numeric references require motorway/ramp/continuation evidence. Approach and departure roads are separate, unknown maneuver types stay unknown, and `RouteValidator` preserves the typed metadata.
- **Valhalla limits:** the configured deployment returned no `lanes` with `turn_lanes: true`; lane guidance remains `false`. The selected Valhalla preference is preserved.
- **Tests:** `V66SearchRecoveryTests`, `V66ValhallaMetadataTests` and `V66CategorySearchUITests`.
- **Verification:** Fast IPA [47306541936](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936) succeeded at `d4274b3` (4m 19s). [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47306541936/artifacts/15826684339) is `3,991,449` bytes, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`.

## 1.7.0 build 32 - V6.5 Final: Road Alerts, Radar Polish & Handoff

- **Canonical alert store:** the OSM enforcement index now feeds the provider-independent `RoadAlertStore`, which deduplicates by source/id, merges across providers only with an authorised canonical id, expires stale entries, and reports canonical/expired/duplicate counts in diagnostics. No synthetic Waze, mobile or Czech live data is added.
- **Radar polish:** short category titles (“Stacionární radar”, “Kamera na červenou”, “Úsekové měření”, “Kombinovaná kamera”), natural Czech camera speech, and marker visibility filtered by the user's per-category preferences.
- **Documentation:** final architecture, radar, Waze, licensing, roadmap, status, known-issues and iPhone 14 acceptance documents updated. Build 31 Fast IPA [47236128279](https://github.com/Brabal01/nova-maps-ios/actions/runs/47236128279) succeeded at `167d5a3`.
- **Verification:** final Fast IPA [47237098683](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683) **succeeded** at `67559a2` (4m 14s). [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47237098683/artifacts/15788409277) is `3,954,315` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. Physical acceptance remains pending.
- See [V6.5 tracking](docs/V6_5_NAVIGATION_ENGINE_2_0.md), [radar](docs/RADAR_INTELLIGENCE_2_0.md), [Waze audit](docs/WAZE_INTEGRATION.md).

## 1.7.0 build 31 - V6.5 Checkpoints 2-3: Guidance, Radar Intelligence & Multi-Way Sections

- **Guided radar warnings:** the over-broad `guard !guided` was removed. GPS-derived current-road fixed, red-light and verified average-speed warnings now work in Apple, OSRM and Valhalla guidance and Free Drive. Apple route geometry, steps and identifiers never enter OSM matching or requests.
- **Multi-way average sections:** `SpeedCameraProvider` is now a graph-wide index built once per tile. Sections carry ordered directed segments, cumulative offsets, stable relation identity and a verified marker offset. The tracker follows the relation id across OSM way transitions instead of resetting on a way change.
- **Honest measurement:** entry must be bracketed within 40 m and 4 s. Starting inside is labelled partial. A gap over 12 s keeps the section visible but removes the measured average; reversal and identity changes invalidate. Distance uses observed section offsets and monotonic time, never predicted movement or instantaneous speed samples.
- **Adaptive warning distance:** `clamp(speed x 10 s, 150 m, 600 m) x preference`, Short 0.75 / Normal 1.0 / Long 1.3, average entry x1.2, final bound 700 m. Existing stored `cameraDistance` migrates to fixed mode; fresh setups start adaptive.
- **Radar UI:** a compact card below the maneuver instruction shows category, remaining distance, verified limit and current speed, or the active average section with limit, current speed, observed average, remaining distance, progress, partial and low-confidence status. Distinct native markers use stable relation/role identity; passed markers dim.
- **Czech guidance:** maneuver clauses use natural “Za 500 metrů odbočte doprava” grammar; camera speech uses “Pozor, stacionární radar”, “Pozor, úsekové měření” and related phrases.
- **Heading and voice:** added 359°→1° short-arc coverage. Camera warning speech no longer uses a generic mapped-camera label.
- **Road alert architecture:** added `RoadAlert`, `RoadAlertProvider`, `RoadAlertBounds`, `RoadAlertError`, a bounded source-aware `RoadAlertStore` and an OSM enforcement adapter. Waze remains unavailable with an honest reason; mobile enforcement has no live provider.
- **Tests:** `SpeedCameraTests` covers adaptive distance, multi-way identity/offset, way-transition continuity, partial start, reversal, long gap, alert dedup/expiry and the OSM adapter. `V65NavigationAccuracyTests` adds heading wraparound.
- **Verification:** build 29 Fast IPA succeeded at `c675ebd` ([run 47234112386](https://github.com/Brabal01/nova-maps-ios/actions/runs/47234112386)); build 31 succeeded at `167d5a3` ([run 47236128279](https://github.com/Brabal01/nova-maps-ios/actions/runs/47236128279)). Automated tests require manual Full Verification.

## 1.7.0 build 29 - V6.5 Checkpoint 1: Navigation Accuracy Foundation

- **GPS quality is separate from route matching.** `NavigationGPSQuality` distinguishes reliable, reduced-accuracy, approximate, stale, estimated and unavailable fixes. A poor fix no longer reads as a missed turn, and the diagnostics keep the categories distinct.
- **Progress-jump protection.** `RouteGeometryIndex.match` now scores plausible travel from elapsed time and reported speed, adds a continuity factor to confidence, and marks an impossible forward jump unreliable. `NavigationTracker` freezes confirmed progress, maneuver advancement and arrival until a credible match returns.
- **Short-outage continuity.** A 5-second display-only dead-reckoning estimate keeps the navigation marker moving through a tunnel/dropout. The estimate is never used for confirmed progress, maneuver/arrival events or average-speed distance.
- **Faster, cleaner rerouting.** A confirmed deviation pre-empts an in-flight faster-route check; alternative checks no longer consume the replacement request gate. Replacement responses are validated against the current position and candidate geometry instead of rejecting a usable route because the origin moved during a slow response.
- **Reroute diagnostics.** Attempts, installed routes, failures, cancellations, stale responses and last/average latency are exported in the navigation report.
- **Prompt high-speed missed turns.** Driving deviations above ~79 km/h confirm after three samples and 3 seconds, while urban driving keeps the 4-second window. The deviation reason distinguishes a missed pending maneuver.
- **Arrival at large venues.** Once the route endpoint is reached and the vehicle is stopped, a bounded venue radius handles imprecise destination pins. The strict radius remains while moving.
- **Tests:** `V65NavigationAccuracyTests` covers GPS quality, implausible jumps, high-speed deviation, venue arrival and dead-reckoning bounds.
- **Verification:** no local Xcode on the Windows host. Fast IPA build 29 compiles/packages only; automated tests require manual Full Verification.
- See [V6.5 tracking](docs/V6_5_NAVIGATION_ENGINE_2_0.md), [radar](docs/RADAR_INTELLIGENCE_2_0.md), [Waze audit](docs/WAZE_INTEGRATION.md).

## 1.6.2 build 28 - V6.4.2 Map Search Experience 4.0, Roundabout Intelligence 3.0 & Navigation Polish

- **Map-first search:** an explicit search now presents its result layer automatically and settles into a compact summary instead of a half-height list. The complete list is one deliberate expansion away. A single unambiguous result focuses its red pin and opens the compact detail.
- **Panel-aware visibility:** search selection and label collision now use the actual unobstructed map area after the results sheet settles. The camera performs at most one layout-aware correction per search batch, and a pan-only reveal exposes results that would otherwise sit behind the sheet. Manual gestures invalidate pending automated corrections.
- **Search lifetime:** result markers remain while browsing, dragging the panel, opening a detail, swiping between results and panning/zooming. Route planning still hides them; closing the planner restores the search batch, previous viewport where applicable and selected-place focus.
- **Provider POIs:** native Apple background POIs are temporarily excluded only while the application search layer is visible; the stored `showPOIs` preference is restored unchanged when search ends.
- **Roundabout Intelligence 3.0:** broader multilingual roundabout instruction detection, Czech/English/numeric ordinal parsing for exits 1–12, explicit rejection of road numbers, target-node multi-branch topology resolution, and sanitized diagnostics for source, topology availability/freshness, candidate exits and unresolved reason.
- **Independent topology prefetch:** active OSRM/Valhalla driving navigation can warm the next independent route tiles (cache-first, 600 m cadence, 3 km horizon, bounded memory and existing 20 s pacing). Route planning makes no additional Overpass requests and Apple routes are never associated with OSM topology.
- **Place enrichment restored narrowly:** opt-in, default OFF, only for Photon results with a verified OSM type/id. The lookup is by exact object id (no name or proximity matching), with 30-minute cache, cancellation, pacing, OSM/Wikimedia attribution and safe missing/deleted-object handling. Expanded amenities include cuisine, accessibility, Wi-Fi, parking, payment, toilets, smoking, brand/operator and contact data.
- **Opening hours honesty:** public-holiday/seasonal rules are marked as a limitation and never produce a confident “Open now” state.
- **Road Intelligence verification:** diagnostics now distinguish disabled, GPS-rejected, loading, unmatched and matched states and report matched signals/stops/crossings plus recently passed objects.
- **Native rendering preserved:** no custom driving/transparency renderer is reintroduced. Congestion bands remain native full-width `MKPolylineRenderer` overlays above the blue fill and below the traveled prefix.
- **Tests:** `V642MapSearchNavigationTests` covers panel-aware marker/label geometry, roundabout phrase/ordinal parsing and unknown honesty, exact OSM enrichment identity, holiday hours and native traffic-band identity/width. Existing enrichment-policy tests were updated.
- **Verification:** no local Xcode on the Windows host. **Fast IPA build 28 succeeded** at `e70cfd3`: [run 47228314697](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697), [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47228314697/artifacts/15784652418) (`3,868,626` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`). Automated tests require the manual Full Verification workflow. Physical iPhone 14 evidence is still required before claiming runtime acceptance.
- See [V6.4.2 tracking](docs/V6_4_2_MAP_SEARCH_NAVIGATION_INTELLIGENCE.md).

## 1.6.1 build 24 - V6.4.1 Checkpoint 2: Google Places Completion & Native Traffic Bands (build 22/23 compile fixes)

- **Google metadata completed:** the existing keyless map-search response now yields phone, weekly opening hours with timezone, localized open/closed status, editorial description, accessibility/amenity attributes, price level, CID and the hero photo. A typed `GooglePlaceRecord` flows through `PlaceResult` and `MapSelection` into `PlaceDetailView`, so the detail sheet shows rating, review count, hours, description, attributes, call/website actions and photos without putting business data into `MKMapItem`.
- **Photo gallery:** `GooglePlacesClient.photos(featureID:)` reads one page of the public `hspqX` gallery RPC, parses the chunked `wrb.fr` reply, resizes `googleusercontent` URLs for carousel/full-screen, and keeps a 10-minute memory-only cache (32 places). Loading cancels when the selected place changes; a photo failure only hides the photo section.
- **Honest limits:** individual reviews, rating distribution, owner responses, popular times and live busyness are not present in the anonymous payload and are neither fetched nor simulated.
- **Provider status:** `GooglePlacesStatusStore` distinguishes selected/connecting/active/empty/unsupported/unavailable/restricted/fallback and counts requests, successes, restrictions, transport and photo outcomes. Shown in the search header and Navigation diagnostics. Fallback results are always labelled Apple + Photon.
- **Duplicate-free results:** repeated Google records collapse on place ID, then feature ID, then normalized name + quantized coordinates; branches and same-building businesses remain distinct. Google stays authoritative; fallback replaces the batch instead of mixing.
- **Native traffic bands:** `RouteMapContent.appendDrivingBands` creates stable native overlays for each measured congestion band (orange/red/dark red) and the traveled prefix, drawn by `MKPolylineRenderer` at full inner width with fill < band < traveled ordering. Only the traveled overlay is replaced per GPS tick.
- **Tests:** `V641GooglePlacesCompletionTests` covers metadata extraction, opening-hours decisions, photo RPC request/response, dedup identity, typed record propagation and native band identity/rendering.
- **Fast IPA Build (`48aaf21`):** [run 47215582150](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150) succeeded. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47215582150/artifacts/15779739758) (`3,759,442` bytes) is `UNVERIFIED - DEVICE TEST BUILD` with automated tests `NOT RUN`.
- See [V6.4.1 tracking](docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md).

## 1.6.1 build 21 - V6.4.1 Checkpoint 1: Native Driving Renderer Recovery

- **P0 renderer recovery:** the custom `SegmentedDrivingRouteRenderer` and `TranslucentTrafficCorridorRenderer` are removed from the application target after physical breadcrumbs stopped at `route.renderer.create.driving`. The driving route is now a casing polyline plus a solid blue fill polyline, both drawn by MapKit's own `MKPolylineRenderer`; no custom `draw`, transparency layer or CoreGraphics masking remains on any route path.
- **Traffic pipeline preserved:** `DrivingRoutePaint` (now `Sources/Map/DrivingRoutePaint.swift`) still slices measured segments and feeds `trafficSegmentCount` diagnostics. Congestion colours are intentionally not painted in this build; native band overlays follow in build 22.
- **Diagnostics:** breadcrumbs now separate `route.renderer.native.*`, `route.overlay.add.*` and `route.camera.apply.*`, so the next abnormal termination is attributable to renderer creation, overlay registration or the route camera write.
- **Tests:** new `V641RoutingRendererRecoveryTests` (two-leg casing/fill, overlay identity across five replacements, world-scale and degenerate geometry, mixed styles, no custom renderer class). Existing renderer tests updated to the native path.
- **Limitation:** compilation and packaging are verified on GitHub Actions; the Windows host cannot build. The crash is not considered fixed until the iPhone 14 reproduces the Directions flow without termination.
- **Fast IPA Build (`ae21e57`):** [run 47208608961](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961) succeeded. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47208608961/artifacts/15775068828) (`3,655,808` bytes) is `UNVERIFIED - DEVICE TEST BUILD` with automated tests `NOT RUN`.
- See [V6.4.1 tracking](docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md).

## 1.6.0 build 20 — V6.4 Checkpoint 3: Experimental Google Places Provider

- **New experimental provider:** `GooglePlacesPlaceSearchProvider` implements the existing `PlaceSearchProvider`/`NearbyRouteSearchProvider` with a clean-room Swift client (independent request parameter, shape-based parser, no copied GPL code). Selectable as *Google Places (experimental)*, never a default, with automatic fallback to Apple + Photon.
- **Access model:** no account, API key, billing, Google SDK, cookies or fabricated consent. A consent wall, CAPTCHA, 401/403, 429 or unexpected payload marks the provider unavailable instead of retrying aggressively or bypassing the control.
- **Stability:** 12 s timeout, ephemeral session with no cookie store or disk cache, 450 ms request spacing, three-failure circuit breaker with 60 s cooldown, no force unwraps, every absent field left `nil`.
- **Isolation:** results keep `PlaceProviderKind.googlePlaces` (`requiresLicenseIsolation`), never enter `LocalLibrary`, exports or diagnostics. Google suggestions carry coordinates and resolve instantly.
- **Diagnostics:** runtime health now records camera authority, camera reason and requested vs. rendered camera span.
- **Tests:** `V64GooglePlacesTests` (record shape, consent/HTML rejection, parameter construction, mapping, category mapping, bounded spans, instant selection).
- See [V6.4 tracking](docs/V6_4_ROUTING_SEARCH_GOOGLE.md).
- **Fast IPA Build (`3f627d5`):** [run 47196334215](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215) succeeded. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47196334215/artifacts/15769917920) (`3,664,938` bytes) is `UNVERIFIED — DEVICE TEST BUILD` with automated tests `NOT RUN`.

## 1.6.0 build 19 — V6.4 Checkpoint 2: Search Camera Authority & Local Zoom Recovery

- **Unified camera authority:** new `MapCameraCoordinator` with seven explicit contexts and generation-based invalidation. All `MKMapView` camera writes (engine `.focus`, search fit, route fit, 210 ms viewport re-focus) now pass a single permit check, so an older asynchronous command can no longer overwrite a newer context. Opening the route planner invalidates pending search/selection/viewport commands.
- **The cap now applies to what the user sees:** `SearchCameraController.apply` pre-compensates MapKit's edge-padding inflation (≈1.86× with the results panel settled) before `setVisibleMapRect`, and a one-shot verification reads the resulting `map.region` and corrects at most once if the rendered span still exceeds the cap.
- **Relevance:** `SearchIntentParser.isStrongTitleMatch` accepts whole-token containment and singular/plural forms, so `"Galerie Šantovka"` counts as a strong match for `"Šantovka"` and `"Lidl Olomouc"` for `"Lidl"`. Prefix-only matching used to mark these ambiguous, suppressing auto-selection and leaving the camera at country scale. The local-chain promotion uses the same predicate.
- **Tests:** `V64CameraAndSearchRecoveryTests` (Šantovka with/without diacritics, local chain from country zoom, explicit distant place, manual pan, edge-padding inflation, real `MKMapView` rendered span, authority invalidation).
- See [V6.4 tracking](docs/V6_4_ROUTING_SEARCH_GOOGLE.md).

## 1.6.0 build 18 — V6.4 Checkpoint 1: P0 Directions Crash Recovery

- **P0 routing crash:** bounded the driving-route renderer's transparency layer to the actual MapKit clip box instead of a rect inflated by `13 / zoomScale` (which reached ~13 000 map points per side at country zoom and could request a multi-gigabyte CoreGraphics backing store), and clamped `MapGeometrySafety.safeMapRect` into `MKMapRect.world` so an antimeridian-unwrapped route rect can no longer raise an invalid-region exception in `setVisibleMapRect`. Both are labelled hypotheses until the iPhone 14 `.ips` report or a field reproduction confirms them.
- **Atomic place → planner transition:** `openRoutePlanner` stops the selected-place focus (previously re-applied by `MapCanvas.viewportChanged` 210 ms later), installs the routing is invoked with the correct `currentPosition`/`isOffline` providers, ignores a rapid second Directions tap while the planner is still loading, and the panel/tracking `onChange` handlers no longer re-focus the place or mutate observable state during a view update.
- **Crash diagnostics:** new privacy-safe, bounded `CrashBreadcrumbs` trail persisted across launches (stage identifiers only, no coordinates, queries or place names), shown in Navigation diagnostics.
- **Tests:** `V64RoutingRecoveryTests` (world clamping, non-finite rejection, renderer at country zoom, every `RouteWaypoint` selection kind, repeated planner open/close, breadcrumb rotation) and `V64DirectionsFlowUITests` (fixture-backed search → detail → Directions → planner → preview → map, three iterations).
- See [V6.4 tracking](docs/V6_4_ROUTING_SEARCH_GOOGLE.md).
- **Fast IPA Build (`01bf1c2`):** [run 47192291219](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219) succeeded. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47192291219/artifacts/15767604138) contains `NovaMaps-v1.6.0-SideStore.ipa` (`UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`).

## 1.5.6 build 17 — V6.3.3 Stability Recovery & Search Experience 3.0

- **Crash & Stability Recovery (Milestone A):** Replaced `CGPath.copy(strokingWithWidth:)` in `SegmentedDrivingRouteRenderer` with tile-bounded `.sourceAtop` hardware raster masking (eliminating multi-threaded stroke tessellation OOM/CoreGraphics abort risks), removed `Dictionary(uniqueKeysWithValues:)` fatal traps in `SavedMapMarkers` and `RouteFlow`, added `MapGeometrySafety` region and bottom-panel-aware `edgePadding` clamping, guarded `Task.sleep` traffic expiry intervals against `.distantFuture`/NaN overflow, added bounds guards in `InteractivePanel`, implemented `MapCanvas.dismantleUIView` teardown and camera-task cancellation, added corrupted road-tile cache self-healing in `OSMRoadDataProvider`, and guarded non-finite numeric conversions in `NavigationEventLog`, `RouteGeometryIndex`, `OSRMRoutingProvider`, `RoadGraph`, and `TransitNavigationTracker`.
- **Search Camera Engine 3.0 & Outlier Detection 2.0 (Milestone B):** Added deterministic multilingual `SearchIntentParser` and `SearchCameraController` with Date-Line-safe clustering and 2-result outlier rejection so local searches in Olomouc (or any city) never zoom out to Europe, keep the current viewport when relevant results are already visible, never use a continent-wide viewport as a local cap, respect manual map panning, and still fly smoothly to explicit cities, landmarks, addresses, and coordinates.
- **Search Experience 3.0 & Hybrid Search 3.0 (Milestone C):** Added deterministic refresh-stable `PlaceResult` UUIDs, Smart Relevance Ranking 3.0 (Czech diacritics, 1-edit typo tolerance, explicit locality boost, intent-aware distance weighting), Hybrid Search 3.0 geographic irrelevance trigger and anti-flood guard, stale autocomplete token protection, bounded LRU caches in `SearchEngine` and `PhotonPlaceSearchProvider`, and off-main Photon GeoJSON decoding.
- **Search Results on Map 3.0 & Interactive UX (Milestones D–E):** Added viewport-aware spatial marker selection (panning reveals loaded batch results), screen-space collision-aware visible place labels, smart cluster tap (smooth zoom-in for separable clusters vs. compact `"Places at this location"` list for same-building businesses), flicker-free diff-based marker updates, top-center `"Search this area"` pill preserving current viewport, conditional `"In this area"` / `"Further away"` grouping only when distant outliers exist, and `"Search wider area"` empty-state recovery.
- **Release & Search Diagnostics + Regression Tests (Milestones G–H):** Added anonymized `RuntimeHealthSnapshot` and full `SearchDiagnosticsSnapshot` to `NavigationDiagnosticsView` and JSON export, 26 new 1:1 EN/CS localization keys, `V633CrashStabilityTests`, `V633SearchEngineAndCameraTests` (20 scenarios), `V633MapRenderingAndMarkersTests`, and updated `ReleaseSmokeTests`. See [V6.3.3 report](docs/V6_3_3_STABILITY_SEARCH_EXPERIENCE.md).
- **Fast IPA Build (`4ff29eb`):** Release SideStore ARM64 compiled, packaged, and passed `validate-ipa.py` in [run 47185765403](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403). Automated iOS tests remain `NOT RUN` (`UNVERIFIED — DEVICE TEST BUILD`) and iPhone 14 physical acceptance is pending. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47185765403/artifacts/15766070319)

## 1.5.5 build 16 — V6.3.2 Recovery

- Added a one-time Road Intelligence choice before the first drive. Fixed backward traversal, protected STOP applicability and kept unchanged road-object annotations on the map across updates.
- Added topology-based roundabout exit verification for eligible independent routes. The planner, navigation preview and voice share the resolved ordinal.
- Kept fresh route-traffic snapshots through refresh errors and painted the same route legs in planning and guidance. Added measured coverage, expiry and provider diagnostics to Release.
- Verified Google Places access boundaries and Czech flow sample formats. Google Places and a new Czech live flow feed remain unavailable in this build. See [recovery findings and physical acceptance](docs/V6_3_2_RECOVERY.md).
- Release SideStore compiled on `66c1266`. The downloaded IPA and manifest passed checksum confirmation. Automated tests are `NOT RUN` and field acceptance is pending. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47176312537/artifacts/15761181523)

## 1.5.4 build 15 — V6.3.1 Navigation Polish

- Fixed inflected Czech and additional international roundabout instructions. Planning and guidance use the canonical resolved maneuver. The icon shows a known exit number in the ring and uses a geometry-derived angle.
- Added finger-tracked maneuver paging and cancellation-safe preview expiry. Driving uses a 30-second inactivity deadline and cycling uses 45 seconds. Adaptive safety return uses confirmed approach to the live maneuver.
- Reworked driving route paint into one renderer per continuous leg with a shared stroke mask for blue, verified traffic and gray progress. Kept Apple map traffic opt-in when used as a fallback and blocked external traffic matching for Apple routes.
- Added finger-tracked bottom panel detents and protected scroll and carousel gestures. The map receives settled panel insets.
- Google Places is unavailable without an authorized integration that meets the no-key, no-Cloud and no-billing requirements. Added focused regression cases for maneuver, traffic and panel behavior. See [verification status](docs/PROJECT_STATUS.md).
- Fast IPA Release SideStore compiled and the IPA passed validation on build commit `baad496`. Automated iOS tests are `NOT RUN` and device acceptance is pending. [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47168242550/artifacts/15756727405)

## 1.5.3 build 14 — V6.3 Search Experience 2.0 & Navigation Experience (`feature/v6-3-search-experience-google-places`)

- **Fast IPA Distribution (Phase A):** Split CI into default automatic `Fast IPA Build` (`.github/workflows/fast-ipa.yml`, Release SideStore compile + validation + SHA-256 + `NovaMaps-SideStore-Fast` labeled `UNVERIFIED — DEVICE TEST BUILD`) and manual-only `Full Verification` (`.github/workflows/full-verification.yml`, `workflow_dispatch` only, gating `NovaMaps-SideStore-Verified`), removing duplicate legacy `ios.yml` triggers and adding API-key-leak scanning to `scripts/validate-ipa.py`.
- **Solid Driving Route Fix (Milestone B1):** Restored solid vibrant Apple-Maps-style blue (`#007AFF`) active/planned driving routes by default (`appleNativeTrafficFallback` defaults to `false` with clean V6.2 upgrade migration preserving explicit user opt-in) and replaced `HollowRouteCorridorRenderer` with continuous `TranslucentTrafficCorridorRenderer`.
- **Smooth Navigation Recenter (Milestone B2):** Unified `MapCameraState` (`following`, `freeExploration`, `recentering`, `routeOverview`, `maneuverPreview`) and single-animation 380 ms coalescing `NavigationCameraController` eliminating animation stacking and recenter lag.
- **Compass & Map Orientation (Milestone B3):** Added always-visible Apple-style `CompassControlButton` in browse and active navigation with per-mode persisted defaults (Browse/Walking = `North Up`, Driving/Cycling/Free Drive = `Course Up`), 1-tap toggle/North alignment, strictly separated from Recenter and 2D/3D pitch.
- **Apple-Style Location Indicator & Heading Cone (Milestone B4):** Added `HeadingFilter` + foreground-only Core Location heading in `LocationEngine` and `UserLocationConeAnnotationView` (blue dot, real horizontal-accuracy halo, radial-gradient blue heading cone rotating smoothly while stationary, zero double rotation in Heading Up, stale GPS dimming).
- **Pedestrian Map Matching 2.0 (Milestone B5):** Separated `GPSValidityState` from `RouteMatchState`, eliminated false `.gpsUnavailable` on 19–55 m walking GPS fixes, added GPS-trajectory `PedestrianMotionEstimator` (decoupled from phone compass) + adaptive `PedestrianCorridorModel`, preserved true filtered sidewalk marker position, and expanded anonymized `NavigationEventLog`.
- **Swipeable Maneuver Preview (Milestone B6):** Added `ManeuverPreviewController` + `ManeuverPreviewAutoReturnPolicy`, horizontal swipe & VoiceOver adjustable action on top HUD, `"Preview"` badge, `"Back to navigation"` pill, and smooth junction camera framing with `.maneuverPreview` marker.
- **Search Experience 2.0 & Hybrid Search 2.0 (Phase C):** Added unified 1-tap `PlaceSelectionCoordinator`, horizontal swipeable result paging in `PlaceDetailView`, prominent red selected pin (`#EA4335`, never clustered), 13 global categories, anti-outlier `SearchViewport.fitPoints`, true Apple+Photon Hybrid Search 2.0 (**F-006**), real Photon `osm_tag` category filters (**F-007**), safe multi-attribute deduplication (**F-024**), `RecentPlaceEntry` + individual history deletion, `POIProviderMode.off`, `MapOrientationSettingsView`, and modular `PlaceProviderKind.googlePlaces` readiness (real Google Places UI Kit deferred to **V6.3.1** per owner decision).
- **Tests, Localizations & Docs:** Added 1:1 EN/CS localizations, `V63NavigationAndRenderingTests`, `V63PedestrianMapMatchingTests` (17 replay scenarios), `V63SearchAndGlobalMatrixTests` (16 international cities), and full V6.3 + V6.3.1 handover documentation.
- **Build Recovery (`72e5996`):** Fixed the Fast IPA compile failure (`photonLanguageCode()` is now `nonisolated`, since it only reads `Locale.current`) and repaired invalid initializer call sites in the new V6.3 test suites. `Fast IPA Build` [47159886674](https://github.com/Brabal01/nova-maps-ios/actions/runs/47159886674) succeeded and published `NovaMaps-SideStore-Fast`; automated tests remain `NOT RUN` until a manual `Full Verification`.

## 1.5.2 build 13 — V6.2 Global Traffic, Route Rendering & Navigation Experience (`feature/v6-2-global-traffic-route-rendering`)

- **V6.1 CI Blocker Fix:** Fixed `UITests/ReleaseSmokeTests.swift` returning to `.browse` via `cancelPlaceSearch` after closing coordinate detail so both Debug and `SideStore` Release smoke tests pass cleanly.
- **Global-First Architecture:** Added permanent Global-First policy to `AGENTS.md` and `docs/GLOBAL_ARCHITECTURE_POLICY.md`, created `GlobalRegionEngine` (worldwide country/LHD/RHD/units/cross-border resolution), and expanded `RoadRegionIndex.timeZone(for:)` globally.
- **Global Traffic Providers & Research (F-001):** Added `docs/GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md`, extended `TrafficRenderingEngine` (`.closed` severity, provider/staleness/visual-content equivalence), and built `GlobalTrafficProviders.swift` (`GlobalTrafficCoordinator`, strict `TrafficSegmentMatcher`, keyless German `AutobahnOpenTrafficProvider`, and opt-in Keychain-backed `TomTomTrafficProvider` disabled by default).
- **Traffic & Route Rendering 2.0 (F-002, F-012, F-014, F-015, F-016):** Added `HollowRouteCorridorRenderer` (transparent interior revealing native Apple traffic cleanly), `ClosureTrafficOverlayRenderer`, centralized `RouteStyleSpec` with full inner-width traffic & traveled lines, continuous solid cyan (`#0EA5E9`) walking routes (zero dots/dashes), deterministic duplicate overlay ID deduplication (F-014), overlay+annotation sync verification (F-015), timestamp-invariant visual equality & conditional traffic refresh loop (F-016), and explicit `appleNativeTrafficFallback` toggle.
- **Navigation Camera 2.0:** Added `NavigationCameraMath` placing the vehicle arrow in the 70–80% band of usable map space with top/bottom HUD inset awareness, 3D pitch calibration, speed/roundabout adaptive zoom, stationary heading lock, and GPS-loss safe hold.
- **Street Names & Road Labels:** Fixed Czech/multilingual `ManeuverResolver.extractRoadName` (`"Na kruhovém objezdu pokračujte na Vejdovského"` → `"Vejdovského"`), isolated `currentRoadTitle` strictly to verified current-road OSM matching, kept sharp native MapKit street labels during navigation, and added collision-aware contextual target street map labels.
- **Roundabout Intelligence:** Added `RoundaboutResolver`, `RoundaboutIconView` (exit number directly inside ring, LHD/RHD rotation, dynamic exit arm geometry), `RoundaboutVoiceFormatter` (Czech ordinal inflection & English), and fixed 1st-exit short-arc roundabouts never degrading to generic arrows.
- **Advanced Lane Guidance:** Added `OSMLaneParser` supporting straight-through multi-lane highlighting (`left;through|through|right`, `left|through|through;right|right`) + follow-up preferred lanes, upgraded `OSRMRoutingProvider`, and added `LaneGuidanceStripView` placed directly below the main maneuver instruction and in route maneuver previews.
- **Road Objects (Active Driving & Free Drive Only):** Extended the single GPS `RoadTile` Overpass query (zero extra HTTP requests) with `RoadObjectsEngine` and `RoadObjectAnnotationView` for direction-verified traffic signals, railway level crossings (barrier/protected/unprotected, excluding bridges/tunnels), and STOP signs.
- **Maneuver Consistency, Formatting, Voice & ETA Bubbles (F-008, F-013, F-022):** Deduplicated `"Then"` panel steps, fixed duration formatting (`"2 min"` instead of `"2m"`), added `NavigationVoice` priority queue (F-013), added fallback avoidance preference warnings (F-008), and added `ETABubbleLayout` unique-branch placement + collision solver (F-022).
- **Tests, Localizations & Docs:** Added 1:1 EN/CS localizations, `GlobalTrafficAndRenderingV62Tests`, `NavigationCameraAndStreetNamesV62Tests`, `RoundaboutLaneAndRoadObjectsV62Tests` (including 15-city Global Verification Matrix & Olomouc Vejdovského regression), `V62VisualVerificationTests`, and full V6.2 technical documentation.

## 1.5.1 build 12 — V6.1 Foundation & Release Safety (`feature/v6-1-foundation-release-safety`)

- **Safe Persistence Engine (F-003):** Added `PersistenceGuard.swift` (`VersionedStorageEnvelope`, `PersistenceHealthState`, `PersistenceBackupStore` with 5-snapshot ring + protected quarantine slot, `LossyArrayDecoder`). Upgraded `LocalLibrary` (`library.store.v2`, `schemaVersion = 2`) and `RouteLibrary` (`routing.store.v2`, `schemaVersion = 2`) with safe legacy v1 migration, element-by-element partial recovery, downgrade protection for unknown future schemas, write-protection against silently overwriting corrupted data, and zero PII in diagnostic logs.
- **Secure Transactional Import & Export (F-019):** Added `LibraryImportExport.swift` enforcing 5 MB / 5,000 pins / 200 collections limits, archive schema validation (`1...2`), strict finite coordinate checks (`NaN`/`Infinity`/bounds), exact ID/reference deduplication (never merging distinct nearby places), 2-phase `previewImport` → `commitImport` with automatic pre-import/pre-replace backup, Merge vs Replace all modes, explicit confirmation for partial corrupted items, and compact recovery/backup UI in `SavedPlacesView`.
- **Temporary POI Data Safety (F-004, F-005):** Added separate `externalPlaceEnrichmentEnabled` setting (default `false`, independent of `searchProvider`) and temporary hard suspension `PlaceEnrichmentPolicy.isTemporarilySuspended = true` in `PlaceEnrichmentService` (zero network calls to Overpass/Wikidata/Wikimedia from Place Details until V6.4 reconstruction). Preserved Apple Maps & Photon search, native details, routing, and Look Around; updated Settings and `docs/DATA_LICENSING.md`.
- **CI/CD Reconstruction & Release IPA Validation (F-011, F-023):** Updated `.github/workflows/ios.yml` to trigger on `main`, `feature/**`, and `pull_request` (with `paths-ignore` for docs-only edits), added `NovaMaps-ReleaseSmoke` (`SideStore` configuration) + `UITests/ReleaseSmokeTests.swift`, `scripts/validate-ipa.py` (11-point Release IPA validation including `PrivacyInfo.xcprivacy`, EN/CS localizations, zero Debug fixture leaks in binary, and SHA-256), `scripts/analyze-test-results.py` (flaky-retry detection & Step Summary reporting), and `scripts/write-release-manifest.py` gating `NovaMaps-SideStore-Verified` vs `NovaMaps-SideStore-Diagnostic-UNVERIFIED`.
- **Regression Tests & Documentation:** Added `Tests/PersistenceSafetyAndImportTests.swift` (19 scenarios), `Tests/POIDataSafetyTests.swift` (5 scenarios), `docs/V6_1_FOUNDATION_RELEASE_SAFETY.md`, and updated `ROADMAP.md` (V6.1 → V13), `HANDOVER.md`, `PROJECT_STATUS.md`, `KNOWN_ISSUES.md`, `TESTING.md`, `BUILD.md`, and `AGENTS.md`.

## 1.5.0 build 11 — V6 Integrated Traffic Rendering, Keyless Hybrid Search & Smart Saved Places (`feature/v6-google-places-smart-search-traffic`)

- **P0 Integrated Traffic Rendering Engine:** Added provider-independent `TrafficRenderingEngine` (`TrafficSeverity`, `TrafficSegment`, `TrafficIncident`, `RouteTrafficSnapshot`, `TrafficRenderState`, `TrafficRouteSlicer`) rendering continuous dark-blue-cased route polylines with integrated blue/orange/red/dark-red congestion segments, deterministic severity-rank overlap resolution, dynamic traveled-offset clipping during active navigation, and an honest Apple MapKit translucent-corridor fallback (zero fabricated congestion). Surrounding-road traffic (`settings.traffic`) and route-integrated traffic (`settings.integrateTrafficIntoRoute`, default ON) are controlled independently.
- **Keyless Hybrid Search & Place Enrichment (Zero API Keys / Zero Paid Services):** Added `HybridPlaceSearchProvider`, `PhotonPlaceSearchProvider` (`photon.komoot.io` with 5-min TTL cache and automatic Apple Maps fallback), `OpeningHoursParser` (live Open/Closed + weekly schedule), `PlaceEnrichmentService` with strict entity matching (`PlaceEntityMatcher` using OSM Overpass + Wikidata/Wikipedia descriptions + Wikimedia Commons attributed photos), and `OpenDataRequestTracker` with Low-Data mode. Audited and rejected Vela/Kite GPL-3.0 Google web scraping in `docs/DATA_LICENSING.md`.
- **Premium Place Details 2.0:** Live Open/Closed pill + expandable weekly hours, lazy Wikimedia Commons photo gallery + fullscreen lightbox with author & license attribution, verified Wikipedia/Wikidata description, verified OSM amenity chips, enriched phone/website, 1-tap `Open in Apple Maps` & `Open in Google Maps`, Save with custom collections & notes, and per-source attribution footer while preserving Look Around.
- **Upgraded Saved Places & Map Collections:** Backward-compatible `LocalLibrary` with custom named collections (custom colors, SF Symbol icons, Show on map toggle), per-pin notes, pin editing & moving between collections, local JSON import/export (`fileExporter`/`fileImporter`), and clustered `SavedMapMarkers` rendered directly on `MapCanvas`.
- **Smart POI Engine, Settings & V7 Readiness:** Zoom-adaptive POI marker density, smooth cluster expansion, dedicated `Traffic` and `Data providers` sections in `SettingsView`, independent traffic toggles in `FloatingLayersPanel`, `Reset to defaults`, `TrafficRenderingEngineTests`, `OpenDataSearchAndLibraryTests`, and `docs/V7_PUBLIC_TRANSPORT_READINESS.md`.

## 1.4.0 build 10 — V5.2 Route Rendering, Premium UI 2.0, Performance & Stability Overhaul (`feature/v5-2-route-rendering-premium-ui-performance`)

- **P0 Route Rendering Fix:** Fixed synchronous MapKit overlay renderer lookup failure in `RouteOverlayManager.reconcilePaths` where `lines` was updated after `map.addOverlays(...)`, causing `mapView(_:rendererFor:)` to fall back to an empty `MKOverlayRenderer` and draw invisible routes during planning and navigation.
- **Route Rendering Engine 2.0:** Added O(1) `[ObjectIdentifier: DrawnLine]` overlay registry populated before `addOverlays`, live `MKMapView.overlays` desync detection & auto-repair, deterministic z-ordering (alternatives < active < traveled), distinct emerald/teal `.cycling` style, satellite/hybrid contrast casings, invalid-geometry sanitization, and `RouteRenderDiagnostics` exposed in `NavigationDiagnosticsView` and anonymized `NavigationEventLog` exports.
- **Premium UI 2.0:** Full-bleed MapKit with dynamic `layoutMargins`, Liquid Glass design system (`novaGlassSheet`, `novaGlassPill`, `novaGlassCircle`, `novaGlassCard`, `NovaPressButtonStyle`, `NovaHaptics`), hybrid Explorer with top category strip and floating `FloatingLayersPanel` (visual Standard/Satellite/Hybrid cards + real POI/Muted toggles), rebuilt `SavedPlacesView` (Home/Work shortcuts, search/filter/sort, `MKMapSnapshotter` thumbnails, List/Map toggle), rebuilt `PlaceDetailView`, `RoutePlannerPanel` + peeking horizontal route carousel + clickable ETA map bubbles (`RouteBubbleAnnotationView`), adaptive `NavigationScreen` honoring dynamic safe area insets for classic notched iPhones and Dynamic Island with distinct driving/walking/cycling/transit visuals and expandable drawer, rebuilt `NavigationStopEditor`, `RouteWaypointEditor`, and Nova Dashboard `SettingsView`.
- **Performance Engine:** Conditional `TimelineView` in `AppearanceHost` (only when `.scheduled`), cached static `fullRoutePaths` per `routeID` in `NavigationScreen`, allocation-free candidate iteration in `RouteGeometryIndex.match`, duplicate text-query deduplication in `SearchEngine`, and `OSSignposter` hooks in `Diagnostics`.
- **Testing & V6 Readiness:** Added `RouteRenderingAndPerformanceTests` (P0 synchronous renderer regression, desync repair, z-order, invalid geometry, and `XCTClockMetric`/`XCTMemoryMetric` benchmarks), iPhone 14 (non-Dynamic Island) primary CI simulator targeting, Light/Dark UI screenshot captures, `liveMap` overlay visibility UI assertions, and `docs/V6_GOOGLE_PLACES_READINESS.md`.

## V5.1

1.3.2 (9) introduces adaptive explorer and navigation layouts, a pinned travel-mode selector, revised search and place actions, transit timelines, map style tiles and dedicated active-travel guidance.

## 1.4.0 V5 Routing, Navigation Engine & UI/UX Reconstruction (`feature/v5-ui-ux-overhaul`)

- Reconstructed routing architecture with multi-provider orchestration (`CompositeRoutingProvider`): Apple MapKit default for driving/walking with automatic Valhalla and OSRM fallback, Valhalla default for cycling across iOS 18+, and Transitous (MOTIS) for public transit (bus, tram, metro, rail, ferry).
- Added `RouteValidator` and `PolylineCodec` (precision 5/6/7) with structured maneuver kinds, roundabout exit counts, signposts, road refs, and OSRM lane guidance.
- Fixed directed map matching (removed symmetric 180° bug), added continuity hysteresis, match confidence, per-segment cumulative duration for non-linear smoothed ETA, controlled backward re-anchor, explicit `OffRouteState` machine, 4-stage adaptive voice cues (highway/urban/cycling/walking), heading-aware rerouting, `TransitNavigationTracker`, and `NavigationActivityState`.
- Upgraded map rendering with diff-based flicker-free overlays, route casing, dashed walking legs, line-colored transit routes, and one-shot local initial user camera framing.
- Redesigned UI/UX inspired by Apple Maps: dark high-contrast maneuver HUD with top lane guidance strip, roundabout exit badges, road shields, attached secondary cue, `TransitNavigationView`, always-visible transport mode pill switcher, horizontal preference pills, green `GO` button, keyboard-safe bottom sheets, compact Search Recents & Find Nearby, and Advanced Routing settings.
- Added deterministic unit tests (`RoutingArchitectureTests`, `NavigationEngineV5Tests`) and 6-city GPS replay tests (`CityReplayScenariosTests`: Olomouc, Valašské Meziříčí, Brno, Prague, Vienna, London).

## 1.3.1 build 8

- Anchor Apple maneuver instructions to either boundary of the ordered step shape, using local angle evidence and conservative route progress.
- Correct guidance icons, prevent unsupported roundabout graphics and share display and voice maneuver state.
- Format distances, speed and time for guidance and planning with consistent localized rounding.
- Normalize a redundant decimal zero on an explicit Czech roundabout exit ordinal for display and speech.
- Add voluntary local navigation diagnostics and an opt-in Apple routing smoke test.

## 1.3.0 build 6 checkpoint

- Added optional independent OpenStreetMap road coverage for guided driving and Free Drive, with bounded local caching.
- Added posted speed limits, overspeed warnings, short Free Drive limit previews and current road context.
- Added opt-in mapped camera approaches in supported Free Drive locations and estimated average speed after observed zone entry.
- Added Czech and English settings, OSM attribution and Debug-only scenario coverage.

## 1.2.2 Map search and guidance rebuild

- Confirming a search lowers the sheet, stops location following, displays the resolved places and fits the map to the result distribution. A scoped refresh retains the old batch until a new response is available.
- Added category-colored icons, structured short addresses, selected pins, an adaptive edge-connected sheet and a compact area search control.
- Redesigned place actions, the route preview, instruction and speed displays, Free Drive and Settings. Existing route and guidance engines remain the live sources.
- Added the restaurant journey with Debug fixtures, a live Apple MapKit probe, an area refresh regression and light and dark simulator captures.

## 1.2.1 Map-first interface

- Added a compact standard explorer, task-specific panel heights, map-linked search results, a clearer place card and a dedicated measurement context.
- Separated route editing from route preview. Improved driving, walking, Free Drive and settings with shared adaptive colors, clear touch targets and platform materials.
- Fixed stale measurement state entering other modes, lost place framing after panel resize, absent standalone search markers and recovery cleanup on ending Free Drive or Debug simulation.
- Added fixture-backed simulator journeys and screenshot export. Recorded future V4 camera alerts in the roadmap.

## 1.2.0 Apple Navigation Engine

- Added active driving and walking guidance using V2 Apple routes, with bounded map matching, maneuver progress, GPS quality, measured speed and waypoint arrival.
- Added guided camera, rerouting, comparable faster-route offers, in-trip waypoint editing, a basic parking flow and foreground Free Drive.
- Added system voice controls, background Core Location setup, explicit session recovery and a Debug-only GPS fixture player.
- Preserved the iOS 18 minimum and existing SideStore bundle identifier. Hardware and live service behavior remain in the physical test plan.

## 1.1.0 Apple Route Planning

- Added Apple route planning with waypoints, time controls, alternatives, maneuver previews and Apple-reported toll and highway flags.
- Added map-based point selection, route overlays, nearby fuel, food and parking, and itinerary saving, history, sharing and Apple Maps handoff.
- Preserved the iOS 18 deployment target and existing SideStore bundle identifier. Cycling route requests are enabled on iOS 26+.

## 1.0.0 Foundation

- Added the native map explorer, foreground position/heading/course following, map styles, traffic, elevation and 3D camera.
- Added local and coordinate search, autocomplete, nearby categories, place details, Look Around, point measurement, saved places and recent searches.
- Added Czech and English, system/light/dark/automatic night appearance, distance units, accessibility labels and haptics.
- Added simulator tests, iPhone test scenarios, separate SideStore/Full configurations and an arm64 IPA workflow.
- Verified eight unit tests, one UI smoke test, the unsigned Full build and the unsigned SideStore IPA in GitHub CI. Device checks remain open.
