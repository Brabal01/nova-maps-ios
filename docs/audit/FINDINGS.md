# Finding register and implementation evidence

**24 findings** · P0 1 · P1 9 · P2 12 · P3 1 · U 1. Confirmed means observable at the source, GitHub or named provider layer. A deterministic reproduction sequence can still require an iOS harness or hardware to execute. The scope of each observation is stated below.


## ROUTE-001 — OSRM public endpoint returns car-like routes for foot and bike

**Severity and confidence** · P0 · Confirmed

- **Evidence, paths and symbols** · Sources/Routing/OSRMRoutingProvider.swift:21–35,73–98; Sources/Routing/CompositeRoutingProvider.swift:75–104; Sources/Routing/ItineraryOptimizer.swift:522 onward.
- **Current behavior, cause and impact** · The adapter varies the path profile on one host. The public deployment returned identical geometry, 2,317 m and 274.6 s for driving, foot and bike between the same Prague public landmarks. Each returned Ok. A second pair across the Charles Bridge area returned identical profiles again, at 1,657.3 m and 299.7 s, with encoded geometry SHA-256 2e9c8cc9e34c9b610c2e08259ec1b60b883c30b58643d41c8516d8e3838dc2f0. That speed is about 30 km/h. The cycling and walking choices can install a route from the wrong graph.
- **Expected behavior and scope** · Walking and cycling require vetted mode-specific datasets. Apple and Valhalla paths are separate. Affected cases include explicit OSRM and fallbacks.
- **Reproduction and remaining evidence** · Request `/route/v1/{driving,foot,bike}/14.42076,50.08804;14.43128,50.08304?overview=full&steps=false` from the configured host. Force Valhalla failure in an iOS fixture and check the available mode chain. The second endpoint pair was 14.40894,50.08694;14.41625,50.08617. Deployment evidence is bounded to two samples and does not establish server version or universal behavior.
- **Change and alternatives** · Gate OSRM to driving for this deployment. Apply the same capability registry to the matcher and matrix wherever relevant. If keyless mode-specific endpoints are later approved, require fixtures with traversability differences. Update routing provider explanations.
- **Files, dependencies, risk and complexity** · CompositeRoutingProvider, OSRMRoutingProvider, ItineraryOptimizer, SettingsView, route planner tests. Medium complexity, high safety impact, low risk for supported trips and reduced fallback coverage for active modes.
- **Tests, acceptance and references** · Assert no OSRM HTTP call for walking/cycling on unsupported deployment. Verify explicit OSRM selection reports an unavailable mode or an explicit fallback. Verify no driving geometry installed for these modes. Use provider docs and ROUTING_PROVIDER_MATRIX.md.

## NAV-001 — Optional itinerary edits interrupt accepted turn guidance

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Sources/Navigation/NavigationSession.swift:283–286,1417–1418,1469–1471,1522–1529,2142–2178,2239–2266,2302 onward.
- **Current behavior, cause and impact** · For edit and park, requestRoute stops voice and enters recalculating. validInstructions excludes recalculating and arrival is disabled. Geometry may remain visible, giving the impression that guidance is still live.
- **Expected behavior and scope** · Keep accepted route and progress, maneuver cues and arrival behavior while a user edit is validated. Applicable to active guided providers and modes with edit support.
- **Reproduction and remaining evidence** · Approach a turn and use Add next stop with a delayed or failing provider. Existing route stays in memory while cues and arrival are gated. No hardware run.
- **Change and alternatives** · Give optional edits a separate pending transaction state. Revalidate route, itinerary revision, progress and current fix before atomically installing, and cancel it on accepted-route arrival or safety reroute. Preserve the existing deviation behavior for actual reroutes.
- **Files, dependencies, risk and complexity** · NavigationSession, NavigationScreen, NavigationStopEditor, NavigationPlaceActionSheet. Medium/high complexity, high lifecycle risk. Depends on a controllable routing fixture.
- **Tests, acceptance and references** · Existing route remains usable throughout slow request, error, cancel and rejection. Successful edit installs exactly once. Newer safety reroute wins. Reference V6.9 Q4 and V6.8 active editing decisions.

## TRIP-001 — Skip history changes before the requested route is accepted

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Sources/Navigation/NavigationSession.swift:674–689,866–879,1893–1906,1918–1932,2142–2178,2244–2266.
- **Current behavior, cause and impact** · skipRemainingStop appends to skippedTargets before removeRemainingStop starts a throttled, fallible request. The direct skip-next action also writes first. On cancellation/failure the waypoint may remain pending and appear as skipped in history or recovery.
- **Expected behavior and scope** · Any ordered-target change and completed/skipped bookkeeping share the same transaction. Applies to editable guided itineraries with intermediate stops across route providers.
- **Reproduction and remaining evidence** · Stop before an intermediate waypoint, make routing unavailable or delay it, tap Skip, then observe accepted targets and skipped summary/recovery. Also try a second edit during the request. Existing testEditingKeepsStopOrderAndFailedSkipKeepsCurrentRoute at Tests/NavigationEngineTests.swift:256–287 checks route identity and pending stops but omits skippedTargets.
- **Change and alternatives** · Carry pending skip ID in the edit. Append unique skipped target only when accepting the matching route and persist the accepted snapshot after both changes. Reuse shared edit owner from NAV-001.
- **Files, dependencies, risk and complexity** · NavigationSession, recovery fixtures, active editor. Medium complexity, medium migration risk for already contradictory records. Preserve old records and review ambiguity.
- **Tests, acceptance and references** · On fail/cancel/throttle, waypoint roles are unchanged. On success, pending and skipped sets are disjoint, recovery round-trips and duplicate taps cannot duplicate history. Reference V6.9 lifecycle Q1–Q4.

## RADAR-001 — Free Drive has no reachable audible road-alert consumer

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Sources/Navigation/NavigationSession.swift:283–286,1464–1466,1497–1501,1522–1550; Sources/Navigation/NavigationSettings.swift:141–149.
- **Current behavior, cause and impact** · With an accepted fix, Free Drive can produce camera, average and overspeed events. Consumer is inside if-let progress plus validInstructions, which only admits navigating/simulation. Free Drive is freeDrive, even if a progress value were made available.
- **Expected behavior and scope** · Allow eligible driving road alerts in foreground Free Drive with user sound/voice settings, current reliable fix and jurisdiction permissions. Independent of a routed provider.
- **Reproduction and remaining evidence** · Replay a reliable matched permitted fixed camera approach with tone or speech enabled in Free Drive. Observe producer, visual HUD and absence of voice dispatch.
- **Change and alternatives** · Provide a foreground Free Drive alert consumer alongside guided delivery. Use the same delivery acknowledgement and freshness rules as RADAR-002. Keep background Free Drive stopped.
- **Files, dependencies, risk and complexity** · NavigationSession, NavigationRoadIntelligence, NavigationVoice. Medium complexity and medium safety risk. Requires fake clock, road provider and voice sink.
- **Tests, acceptance and references** · Fake sink sees a permitted Free Drive alert once; muted, background, stale and disallowed cases remain silent; device checks cover spoken and tone-only. Reference RADAR_INTELLIGENCE_2_0.md.


## RADAR-002 — Guided camera warnings are consumed before audio can play

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Sources/RoadIntelligence/NavigationRoadIntelligence.swift:630–656; Sources/Navigation/NavigationSession.swift:1522–1558; Sources/Navigation/NavigationVoice.swift:135–151.
- **Current behavior, cause and impact** · Dedup records a relation for 300 seconds before dispatch. Guided session rejects when the maneuver distance is nil or ≤100 m. Current speech, tone, mute or interruption also reject playback. No delivery feedback or bounded retry. Both outputs default off.
- **Expected behavior and scope** · Keep maneuver priority and offer a short eligible warning window with reason codes. Deliver at most once while useful. Applies to guided driving across providers; Free Drive can reuse the seam.
- **Reproduction and remaining evidence** · Use an eligible fixed-camera fixture that becomes audible during a turn cue, continue past 100 m of the next maneuver while still in the warning window, and inspect dedup. Repeat with busy Bluetooth audio, mute and a quick second approach.
- **Change and alternatives** · Separate approach detection, pending attempt and accepted delivery. Revalidate before playing, expire quickly on passage or policy change, allow safe rearm after a genuinely new approach. Keep already-expired radar warnings out of interruption replay.
- **Files, dependencies, risk and complexity** · NavigationSession, NavigationRoadIntelligence, NavigationVoice, diagnostics. Medium complexity, high audio and distraction risk. Depends on fake clock and delivery acknowledgement.
- **Tests, acceptance and references** · Obsolete or duplicate events stay silent. A valid event plays once when voice becomes free within its window. Diagnostics identify defaults, mute, maneuver priority and device/audio refusal. Reference V6.9 Q9–Q10.

## RADAR-003 — Predictive enforcement prefetch fails closed only on the current-fix path

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Sources/Navigation/NavigationSession.swift:1333–1362; Sources/RoadIntelligence/NavigationRoadIntelligence.swift:212–223,457–483,592–597; Sources/RoadIntelligence/GlobalRegionEngine.swift:98–118.
- **Current behavior, cause and impact** · One upcoming maneuver with a permitted coarse country qualifies the entire prefetch batch. It then applies the same includesEnforcement flag to both selected tiles. The predictive path differs from the precise GPS interior-policy gate. On-screen delivery still uses the stricter gate.
- **Expected behavior and scope** · Enforcement query, storage and output obey the approved jurisdiction policy for each relevant area. Applies to Valhalla/OSRM independent guided topology.
- **Reproduction and remaining evidence** · Fixture with a list spanning an allowed and an uncertain or denied region. Observe an enforcement-capable tile sent to the provider when one maneuver qualifies. No real restricted location probe.
- **Change and alternatives** · Use topology-only prefetch by default. If enforcement prefetch is required later, validate individual tiles using the same fail-closed interior rules and consent cancellation. Never use Apple samples.
- **Files, dependencies, risk and complexity** · NavigationSession, NavigationRoadIntelligence, RoadRegionIndex, policy tests. Low/medium complexity, moderate risk of delayed acquisition. Confirm regulatory implications separately.
- **Tests, acceptance and references** · No enforcement query in denied/uncertain/border samples. Permitted current-fix requests still work. Apple geometry never reaches provider. Reference RADAR_LEGAL_POLICY.md.

## RADAR-004 — Parser omits valid map forms and mixed-digitization sections

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Sources/RoadIntelligence/OverpassRoadData.swift:36–59; Sources/RoadIntelligence/SpeedCameraProvider.swift:194–219,254–338; Sources/RoadIntelligence/NavigationRoadIntelligence.swift:609–639,674–686.
- **Current behavior, cause and impact** · Only selected relation forms are indexed. Node-only and combined forms cannot produce events. Section creation requires equal per-way digitization direction, although forward road travel can span forward and backward ways. Current-way lookup loses lead on a predecessor, and graph install clears average measurement.
- **Expected behavior and scope** · Support well-evidenced forms and retain conservative rejection for ambiguous roads. Applies to guided and Free Drive OSM enforcement.
- **Reproduction and remaining evidence** · Use connected two-way OSM ways whose node order reverses at the shared node; relation path is unique. Compare with same topology digitized consistently. Then swap equivalent fresh tiles mid-section. Create separate standalone and combined fixtures.
- **Change and alternatives** · Use per-segment direction lookup and stable relation/approach continuity. Add recognized source forms only with sufficient verified directional evidence. Treat ambiguous standalone nodes as unavailable for audible guidance. Consider a separate explicitly sourced marker only if policy permits.
- **Files, dependencies, risk and complexity** · OverpassRoadData, SpeedCameraProvider, RoadNetworkMatcher, NavigationRoadIntelligence, SpeedCameraTests. High complexity, highest false-positive risk in the radar work. Depends on policy gate and source schema fixtures.
- **Tests, acceptance and references** · Normal or reversed digitization gives equal chainage. Opposing and parallel roads yield no spurious warnings, tile swaps preserve a provably identical active traversal, and unsupported tags have reason codes. Reference OSM enforcement tagging and RADAR_INTELLIGENCE_2_0.md.

## ROUTE-002 — Apple ferry avoidance silently drops the user’s selection

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Design/RoutePlannerPanel.swift:184–186; Sources/Design/SettingsView.swift:92–94; Sources/Routing/AppleRoutingProvider.swift:67–76; Sources/Routing/CompositeRoutingProvider.swift:107–117.
- **Current behavior, cause and impact** · UI offers Avoid ferries. Apple request sets highway and toll preferences only. Omitted preferences metadata flags OSRM driving only. Apple avoidance appears applied, including after fallback.
- **Expected behavior and scope** · Explain unsupported preferences on the provider actually used. Do not equate any advisory preference with a guarantee. Affects Apple driving, including Automatic/fallback.
- **Reproduction and remaining evidence** · Enable Avoid ferries and select Apple. Inspect draft and active provider metadata in a fixture that crosses a ferry corridor.
- **Change and alternatives** · Apply a mode-aware capability map and annotate or gate unsupported combinations. Keep Valhalla costing options and existing OSRM exclusions disclosure. Update active and preview surfaces.
- **Files, dependencies, risk and complexity** · CompositeRoutingProvider, RouteModels, SettingsView, RoutePlannerPanel, RoutePreviewViews. Medium complexity, low migration risk. Use the same registry as ROUTE-001.
- **Tests, acceptance and references** · UI identifies Apple ferry support as unavailable with setting preserved, fallback includes actual ignored preferences, and only supported flags enter provider requests. See Apple MKDirections.Request and ROUTING_PROVIDER_MATRIX.md.


## PARK-001 — Failed parking edit can change destination handoff state

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Navigation/NavigationSession.swift:1105 onward,2239–2258,2324–2346.
- **Current behavior, cause and impact** · After route connectivity passes, the park path sets originalDestination and clears suggestions before hard-constraint validation. Failed validation can leave the accepted route intact with mutated parking state.
- **Expected behavior and scope** · Publish parking handoff state only alongside accepted replacement route. Provider-independent active driving with parking.
- **Reproduction and remaining evidence** · Choose parking on a constrained itinerary, return a valid geometry whose final schedule fails. Observe clearing of suggestions and originalDestination before routeFailed.
- **Change and alternatives** · Apply parking metadata in the shared successful edit transaction. Keep or refresh suggestions on rejection with actionable reason.
- **Files, dependencies, risk and complexity** · NavigationSession, ParkingAssistant, NavigationStopEditor. Low/medium complexity, medium route-state risk. Depends on NAV-001.
- **Tests, acceptance and references** · Reject route without changing original destination, suggestions or recovery. Accepted parking retains the original destination and exposes the correct walk leg. See V6.8 parking and V6.9 hard constraints.

## PARK-002 — Mapped services ahead are ranked by bearing and distance

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/RoadIntelligence/ServiceAreaProvider.swift:67–103,109–177; Sources/Design/ServiceAreaListView.swift:39–41,68–112,115–138.
- **Current behavior, cause and impact** · The provider returns tagged locations or centroids; the filter uses a ±85° cone and radius. Parallel roads, opposite carriageways and facilities without entrances can rank ahead of usable sites.
- **Expected behavior and scope** · Label these as nearby mapped sites and clearly identify unconfirmed access. Applies to on-demand motorway assistant across providers; independent GPS only.
- **Reproduction and remaining evidence** · Use an opposite-carriageway facility 1 km forward and actual accessible services 8 km ahead. Use a fixture without usable course and sites behind the driver.
- **Change and alternatives** · Keep discovery cheap, disclose access as unknown, and validate selected detour via normal routing before committing. Where authorized independent entrance topology exists, rank by connected carriageway and detour. Keep occupancy and operating status unknown until proved.
- **Files, dependencies, risk and complexity** · ServiceAreaProvider, ServiceAreaListView, MotorwayAssistantView, NavigationSession. Medium complexity and moderate routing risk. Depends on accurate data and optional topology; no new key requirement.
- **Tests, acceptance and references** · No unsupported ahead or access promise, nearby results remain usable without course, and opposite-carriageway candidate shows modeled detour before acceptance. Reference V6.9 Q5.

## PERF-001 — Service areas use an independent unstructured Overpass request path

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/RoadIntelligence/ServiceAreaProvider.swift:58–104; Sources/RoadIntelligence/OverpassRoadData.swift:101–164; Sources/Design/ServiceAreaListView.swift:65,115–138.
- **Current behavior, cause and impact** · Same-cell requests coalesce and memory cache is bounded. A new cell starts its own inFlight Task on a separate OverpassClient, outside road-tile cooldown and execution ownership. Cancelling the SwiftUI task does not cancel that worker. The result is assigned after await without a cancellation guard.
- **Expected behavior and scope** · One bounded shared road/service request policy with safe coalescing and predictable cancellation. Guided on-demand driving and OSM road lookup.
- **Reproduction and remaining evidence** · Start a road tile load, open/dismiss the service sheet with delayed transport, then open from a different cell. Count independent tasks and watch late result publication.
- **Change and alternatives** · Share a pacing actor or broker with bounded priorities and per-key waiters. Cancel worker when last waiter leaves. Guard publication after await. Use full error origin and retry data.
- **Files, dependencies, risk and complexity** · ServiceAreaProvider, OSMRoadDataProvider, ServiceAreaListView. Medium complexity, medium cancellation/coalescing risk. Maintain tile priority and cached reads.
- **Tests, acceptance and references** · One active road/service network request, same-key reuse, dismissal cannot publish or leave unnecessary work, actionable provider busy/retry state. Reference V6.9 Q5 and Q14.

## DATA-001 — Optimization apply skips the unfinished-draft save path

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Routing/RoutePlanningSession.swift:551–568,575–580; Sources/Routing/RouteDraftRecovery.swift:94–117.
- **Current behavior, cause and impact** · Apply installs the optimized plan and records a library recent, while the recoverable draft is updated through changed() on ordinary edits. Apply does not invoke that snapshot save path.
- **Expected behavior and scope** · Recover the currently accepted unfinished draft after an ordinary process exit. Applies to planner optimization including authorized cross-provider matrices.
- **Reproduction and remaining evidence** · Edit a recoverable draft, apply a changed optimum, terminate before another draft edit, reopen the unfinished draft and compare order and constraints. The separate recent can be current while draft recovery is old.
- **Change and alternatives** · Persist the candidate snapshot in apply using a small shared snapshot helper without starting redundant recalculation. Keep undo and recent identity. Validate the latest draft wins after subsequent undo.
- **Files, dependencies, risk and complexity** · RoutePlanningSession, RouteDraftRecovery, V68TripPlannerTests. Low complexity and low data risk. Verify pre-existing drafts migrate unchanged.
- **Tests, acceptance and references** · Restored draft equals applied state, including ordering, time windows and locks. Undo restores and persists previous draft. Reference V6.8 draft recovery.


## BG-001 — Free Drive background audio teardown becomes important when alerts are fixed

**Severity and confidence** · P2 · Strong evidence

- **Evidence, paths and symbols** · Sources/Navigation/NavigationSession.swift:475–486,545–580; Sources/Navigation/NavigationVoice.swift:135–180; Sources/Design/NavigationScreen.swift:230–240.
- **Current behavior, cause and impact** · Background transition explicitly stops Free Drive road data and controls location. This branch does not explicitly retire road audio. The existing unreachable audio path masks the lifecycle gap. Previously delivered audio could outlive the background transition after RADAR-001.
- **Expected behavior and scope** · Foreground-only Free Drive cancels location, road work and audio together. Guided session keeps supported lifecycle.
- **Reproduction and remaining evidence** · With a voice sink fixture capable of receiving a Free Drive warning, transition to background during its tone or speech. Check cancellation as part of the audio repair.
- **Change and alternatives** · Make explicit Free Drive suspension idempotent and clear queued audio on entry. Revalidate scene state before new audio. Verify on device because audio execution is platform dependent.
- **Files, dependencies, risk and complexity** · NavigationSession, NavigationVoice, scene owners. Low complexity and low risk if guided branch behavior is preserved. Pair with RADAR-001.
- **Tests, acceptance and references** · No voice/tone after Free Drive suspension, road request and location are stopped, foreground restoration needs a reliable fix. See V6.9 Q6.

## UI-001 — Driving controls and status compete with navigation cues

**Severity and confidence** · P2 · Strong evidence

- **Evidence, paths and symbols** · Sources/Design/NavigationScreen.swift:482–496,608–711,843–925,985–1125,1140–1239.
- **Current behavior, cause and impact** · Conditional maneuver cards, lane/sign context, top/side controls, metrics, larger drawer, parking and service content share limited viewport. Several labels use small fonts, single lines and scaling. Physical extent and legibility need measurement.
- **Expected behavior and scope** · One maneuver first, a stable compact bottom dock and one prioritized contextual message. Applies to guided driving and compatible layout adaptations.
- **Reproduction and remaining evidence** · Run Standard and Advanced with long Czech instructions, lanes, active enforcement, a preview, large type and landscape. Record clippings and attribution visibility.
- **Change and alternatives** · Use the proposed shared hierarchy and design roles. Put contextual content into existing dynamic slots and normal detents. Separate preview mode visually and expose a labeled Resume guidance.
- **Files, dependencies, risk and complexity** · NavigationScreen, HighwaySignboardView, LaneGuidanceStripView, RoadIntelligenceViews, DesignSystem. High complexity and moderate reflow risk. Depends on UX-001.
- **Tests, acceptance and references** · Golden screen compositions plus VoiceOver, dark, landscape, large type and touch legibility on iPhone 14. See design appendix and Apple HIG.

## UX-001 — Primary map tasks cross multiple panels and hidden action paths

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Design/ExplorerView.swift:555–628,632–661,691–709,1156–1180,1305–1326; Sources/Design/MapControls.swift:126,159–203,240–251; Sources/Design/SettingsView.swift:85–99,473–511.
- **Current behavior, cause and impact** · Search, place detail and Directions are separate decisions before route preview. Provider changes live in nested settings. Labels for orientation and recenter describe state more readily than the next action. Several styles present different chrome around the same verbs.
- **Expected behavior and scope** · Contextual directions from a selected result, route-provider chip in planner, consistent map rail and a persistent way back to results.
- **Reproduction and remaining evidence** · Trace the journeys in DESIGN_AND_CONTROLS.md and validate the tap estimates on iPhone. The settings route and actions are statically wired.
- **Change and alternatives** · Use labeled direct actions with a common component and preserve search state. Keep location permissions and provider data-sharing disclosure where required.
- **Files, dependencies, risk and complexity** · ExplorerView, SearchContents, PlaceDetailView, RoutePlannerPanel, MapControls, SettingsView. Medium/high complexity, moderate focus/camera risk.
- **Tests, acceptance and references** · One fewer deliberate tap from selected result to route preview, one provider entry from route options, persisted selection/back behavior, VoiceOver announces the next effect. See UI_NAVIGATION_FLOW.md.

## ARCH-001 — Session and view orchestrators broaden mutation and observation scope

**Severity and confidence** · P3 · Confirmed

- **Evidence, paths and symbols** · Sources/Navigation/NavigationSession.swift:122–250,1406–1577,2080–2300; Sources/Design/NavigationScreen.swift:84–251,1452–1550; Sources/Design/ExplorerView.swift:29–118.
- **Current behavior, cause and impact** · NavigationSession combines GPS, progress, lifecycle, routing, road data, logging, voice and parking. Both ExplorerView and NavigationScreen forward scene state. Multiple view and session Task lifetimes amplify reentrancy risks and view invalidation work. No profiling data.
- **Expected behavior and scope** · Keep one lifecycle owner and isolate transactions and presentation snapshots with focused tests.
- **Reproduction and remaining evidence** · Use instrumentation on identical-fix streams, a long route and fast preview edits; record redraws, task states and duplicate scene notifications.
- **Change and alternatives** · Extract edit transaction coordination first. Later isolate scene dispatch, presentation summaries and provider task ownership. Preserve main-actor UI state and native renderers. Attempt Swift strict checking incrementally.
- **Files, dependencies, risk and complexity** · NavigationSession, NavigationScreen, ExplorerView, NavigationEventLog, Map overlay coordinator. High complexity, high regression risk if done wholesale. Depends on transaction tests.
- **Tests, acceptance and references** · Observe one effective lifecycle transition per scene event. Match baseline cues, recovery and overlay identities. Use Instruments before setting performance targets. Reference ARCHITECTURE.md.


## WAZE-001 — Waze provider is deferred and the official handoff is absent

**Severity and confidence** · U · Confirmed

- **Evidence, paths and symbols** · Sources/RoadIntelligence/RoadAlert.swift:31,153 onward; Sources/Design/NavigationDiagnosticsView.swift:312 onward; docs/WAZE_INTEGRATION.md:43–77.
- **Current behavior, cause and impact** · Repository has a reserved source type and an unavailable label. No adapter, external-open control, Waze routing path, traffic ingest or mobile warning feed was found.
- **Expected behavior and scope** · If requested, a labeled Waze external handoff would open the approved app/web path. In-app data requires an authorized contract. Applies to a chosen destination, independent of Nova’s routing provider.
- **Reproduction and remaining evidence** · Repository-wide Git search shows the only production Waze references. Confirm supported behavior from official documentation, and test with and without Waze installed after implementation.
- **Change and alternatives** · Keep unavailable feed status. Add optional external link through the existing place Share/More context only if approved. Reevaluate partner access when a real agreement exists.
- **Files, dependencies, risk and complexity** · PlaceDetailView/Share actions for handoff, RoadAlert boundary for future authorized ingest. Low complexity for handoff, high and conditional for feed. Review exact destination disclosure and terms.
- **Tests, acceptance and references** · No outbound request until explicit action. Installed and missing-app flows clear. No Waze content appears in Nova absent authorized ingestion. Reference WAZE_INTEGRATION.md and Google Deep Links.

## CI-001 — Manual verification is absent from the default-branch workflow registry

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · HEAD .github/workflows/full-verification.yml:4,102–189; origin/main:.github/workflows/ios.yml; docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md:220–243.
- **Current behavior, cause and impact** · GitHub default branch is main. Its tree and workflow registry expose historical iOS build, with no Full Verification. Branch-scoped run API shows four Fast IPA runs, and named manual workflow run endpoint returns 404. V6.9 manual gate lacks a registered workflow.
- **Expected behavior and scope** · Retain manual-only gate and enable owner-approved execution for the exact audited branch commit. Distribute Fast builds with explicit status.
- **Reproduction and remaining evidence** · Inspect workflow registry and GET the Full Verification workflow runs by file. Verify GitHub’s default-branch registration requirement. No dispatch attempted.
- **Change and alternatives** · Arrange a separately approved release-workflow registration change on the default branch. Then dispatch Full Verification for the explicit feature branch/SHA and check identity on outputs. Correct 44/45 instructions. Preserve fast feature pushes.
- **Files, dependencies, risk and complexity** · Workflow files and release docs, with repository-owner authorization. Medium complexity, operational risk. No default branch update, dispatch or build requested in this audit.
- **Tests, acceptance and references** · Workflow can be manually dispatched and output binds to the right SHA. Only successful unit, UI and Release Smoke gates can yield the verified label. Physical acceptance tracked separately. Reference FAST_IPA_BUILD.md and GitHub workflow_dispatch.

## TEST-001 — Static suites cannot establish V6.9 production-path verification

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Tests/V69LifecycleRecoveryTests.swift; Tests/V69LongSessionTests.swift; Tests/SpeedCameraTests.swift; UITests/NavigationSmokeTests.swift:47–131; .github/workflows/fast-ipa.yml and full-verification.yml.
- **Current behavior, cause and impact** · Focused helper/fixture suites exist and Fast IPA ran no tests. The Free Drive UI scenario checks labels and controls and does not prove a warning was delivered. Hardware and Release Smoke are absent for build 45.
- **Expected behavior and scope** · Exercise production session seams under deterministic clocks and validate release/device acceptance separately.
- **Reproduction and remaining evidence** · Compare V6.9 branch jobs with inventory. Trace each critical scenario to an assertion at observable output or commit boundary.
- **Change and alternatives** · Add highest-risk regression tests before changes, then run all gates and store xcresults. Keep Debug fixtures out of Release artifacts.
- **Files, dependencies, risk and complexity** · V69 safety suites, SpeedCameraTests and UI paths. Medium complexity, medium fixture misuse risk. Depends on CI-001 for remote execution but test development can proceed in parallel.
- **Tests, acceptance and references** · Record executed/skipped/failing counts per exact SHA, preserve diagnostics, test audio attempts and accepted edit state, run iPhone 14 matrix. Reference TESTING.md and device plan.

## TRIP-002 — Saved opening-hour constraints use the device timezone

**Severity and confidence** · P1 · Confirmed

- **Evidence, paths and symbols** · Sources/Search/PlaceEnrichmentService.swift:236–243; Sources/Search/OpeningHoursParser.swift:28–49,137–139; Sources/Search/VerifiedPlaceHoursStore.swift:34–40; Sources/Routing/ItineraryModels.swift:99–110; Sources/Routing/ItineraryScheduler.swift:222–259; Sources/RoadIntelligence/RoadRegionIndex.swift:59–72.
- **Current behavior, cause and impact** · The detail parser receives a place calendar, but waypointHours stamps TimeZone.current. Scheduling then evaluates saved hard constraints in that zone. Each known country currently maps to one timezone, so New York is also applied to western US conditional road/place hours. Exact OSM identity proves the entity, not its timezone.
- **Expected behavior and scope** · Resolve timezone at coordinate or from verified place metadata. Use the same zone for display, stored hours and schedule evaluation. Applied to Photon/OSM itinerary enrichment and conditional OSM road context; unrelated to the routing provider.
- **Reproduction and remaining evidence** · Set device timezone to Prague. Parse a Monday 09:00 Los Angeles opening and use Require open for a visit at 17:30 UTC in winter. Compare stored snapshot and actual local time. Repeat with old saved snapshot and a DST transition.
- **Change and alternatives** · Preserve place timezone provenance during conversion, identify unresolved regional timezone and fail closed for hard constraints or conditional limits. For migrated records with ambiguous timezone provenance, keep original bytes and require review. Support multi-zone regions through a reviewed coordinate-based solution.
- **Files, dependencies, risk and complexity** · OpeningHoursParser, PlaceEnrichmentService, VerifiedPlaceHoursStore, ItineraryModels, ItineraryScheduler, RoadRegionIndex and relevant Road Intelligence caller. Medium/high complexity, risk to saved constraints and global correctness.
- **Tests, acceptance and references** · Assert display and itinerary agree when device timezone differs, test TZ changes and DST, prompt for unknown zone, and never mark unvalidated hard hours satisfied. Reference GLOBAL_ARCHITECTURE_POLICY.md and V6.8 schedule rules.


## LANE-001 — OSRM lane validity promotes unrelated arrows in compound lanes

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Routing/OSRMRoutingProvider.swift:222–248; Sources/Design/LaneGuidanceStripView.swift:76–89,109–111,126; Sources/Navigation/NavigationProgress.swift:702–709.
- **Current behavior, cause and impact** · The parser promotes each recognized arrow in a valid lane to recommended. The renderer uses per-arrow evidence color directly. On a right turn, a straight/right lane can show both arrows emphasized despite OSRM only validating the lane for the maneuver.
- **Expected behavior and scope** · Use lane-level validity for lane selection and limited independent evidence for arrow salience. Applies to native OSRM guidance and compound-lane steps.
- **Reproduction and remaining evidence** · Decode a right-turn step whose valid lane includes straight and right. Inspect direction evidence and draw/accessibility output. Native Valhalla bitmasks are unaffected.
- **Change and alternatives** · Pass canonical maneuver and modifier evidence to the native lane parser. Keep lane recommendation, promote the matching direction only where supported, otherwise show available arrows without declaring an arrow recommendation.
- **Files, dependencies, risk and complexity** · OSRMRoutingProvider, LaneGuidanceStripView, lane tests and voice wording review. Medium complexity, medium guidance risk. Depends on maneuver normalization.
- **Tests, acceptance and references** · Only the maneuver-compatible arrow is emphasized in unambiguous fixture. Both allowed arrows remain legible. Voice may still name the valid lane if sufficient evidence. Reference OSRM lane and V6.7 documents.

## NAV-002 — Valhalla straight-ramp type loses its structured icon

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Routing/ValhallaRoutingProvider.swift:316–337; Sources/Navigation/NavigationManeuver.swift:18,31–33,225.
- **Current behavior, cause and impact** · Valhalla type 17 is kRampStraight, but the converter returns straight. Native instruction text can still contain the correct ramp phrasing. The structured category can select a generic straight glyph and lose ramp cue context.
- **Expected behavior and scope** · Retain provider-recognized ramp semantics without implying a turn direction absent from provider evidence. Applies to Valhalla active and preview navigation.
- **Reproduction and remaining evidence** · Inject a Valhalla type 17 fixture with a through fork and compare normalized kind, icon and voice.
- **Change and alternatives** · Represent straight ramp as a ramp subtype or define a neutral ramp symbol. Retain the supplied instruction and keep signed motorway exit data separate.
- **Files, dependencies, risk and complexity** · ValhallaRoutingProvider, NavigationManeuver, navigation/preview renderers and V66/V67 fixtures. Low/medium complexity, low migration risk.
- **Tests, acceptance and references** · Fixture shows ramp and preserves localized provider instructions. Type 8 remains continue, 18/19 retain branch direction, 20/21 stay exits. Reference Valhalla directions.proto at abbd278.

## TRAFFIC-001 — Independent traffic sources share one expiry

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Map/GlobalTrafficProviders.swift:667–689,703–731; Sources/Design/NavigationScreen.swift:215–223,1452–1491; Sources/Design/RouteFlow.swift:25–44.
- **Current behavior, cause and impact** · Fresh results from multiple adapters share the minimum valid-until time. At expiry of one source, a still-valid other source becomes stale as part of the same snapshot. A failed refresh can compound loss of visible bands.
- **Expected behavior and scope** · Expire and render per independently sourced observation while maintaining attribution and unified coverage. Affects mixed independent Valhalla/OSRM routes with more than one matching provider.
- **Reproduction and remaining evidence** · Feed delayed German warning and opt-in flow with different expiry times, advance clock to earliest, reject next refresh and inspect remaining available data.
- **Change and alternatives** · Carry source/time through paints and incidents and compute effective snapshot from fresh observations. Keep existing conservative fallback for unknown data. Review overlapping data and ETA provenance before changing delay aggregation.
- **Files, dependencies, risk and complexity** · GlobalTrafficProviders, TrafficRenderingEngine, RouteFlow, NavigationScreen. Medium complexity, medium stale-data and performance risk. Requires fake clock and mixed provider fixtures.
- **Tests, acceptance and references** · Expired source removed, fresh sources remain, attribution matches sources rendered, Apple route never goes to an external adapter. Reference V6.9 build 45 retained snapshot decisions.

## PRIV-001 — Service-area lookup sends a precise fix under approximate-area copy

**Severity and confidence** · P2 · Confirmed

- **Evidence, paths and symbols** · Sources/Design/RoadIntelligenceViews.swift:255–258; Sources/Design/ServiceAreaListView.swift:65,115–132; Sources/RoadIntelligence/ServiceAreaProvider.swift:93–104; Sources/RoadIntelligence/OverpassRoadData.swift:62–75.
- **Current behavior, cause and impact** · Road Intelligence disclosure says Nova sends a small area that may reveal approximate location. The separate on-demand service-area sheet opens a task using the full raw latitude and longitude in the Overpass query. A reliable fix, consent and user-initiated entry are present. Scope mismatch in the copy is confirmed; no unauthorized disclosure or terms violation is established.
- **Expected behavior and scope** · Make the outbound precision and provider visible before sending, or quantize the search center while preserving useful results. Guided driving service lookup only, independent of routing provider.
- **Reproduction and remaining evidence** · Enable Road Intelligence, open service areas with a synthetic fix and intercept the outgoing request. Compare the claim with its exact coordinate payload. Do not send personal GPS points in tests.
- **Change and alternatives** · Use a bounded quantized center and post-filter on device where practical. Otherwise explain precise position sharing at the on-demand action and update consent/preferences wording. Keep this explicit and low-friction.
- **Files, dependencies, risk and complexity** · ServiceAreaListView, ServiceAreaProvider, RoadIntelligenceViews, consent tests and disclosure localization. Low/medium effort, moderate privacy risk. Coordinate with PARK-002 and PERF-001.
- **Tests, acceptance and references** · Outgoing query precision matches user-facing disclosure; no request with Road Intelligence disabled, stale fix, dismissed request before start or simulated production state. No precise coordinate in diagnostic export. Reference DATA_LICENSING.md and V6.9 Q5.

