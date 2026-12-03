# V6.3.2 Recovery

## Baseline and handover

- Branch `feature/v6-3-2-google-traffic-road-intelligence`, based on V6.3.1 commit `e0bf3ad66327214a204ddac55232512a5ac66ab4`. Target 1.5.5 build 16, minimum iOS 18.
- The [latest V6.3.1 Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47168242550/artifacts/15756727405) was built from `baad496ae73bc2d2177c6ecbd0e37db37656235b`. The user reports device failures on V6.3.1. The specific installed artifact is unconfirmed.
- The latest checkpoint SHA is the selected branch's HEAD (`git rev-parse HEAD`). Each checkpoint records the previous SHA below so the documentation can be committed with its milestone.

## Approved decisions

1. Investigate an authorized ŘSD subscription and a small Nova Maps backend. Verify live data, coverage, quality, operating costs and rights to distribute processed data before deployment. Paid services and financial commitments require separate approval.
2. Prioritize measured traffic painted across the whole route fill in planning and navigation at every zoom. Keep MKDirections as the default. Keep the existing fallback when Apple cannot calculate a route. Traffic availability never selects a different router. If permission for Apple-route association is unconfirmed, use independently located traffic as an optional surrounding-road layer when allowed and verify an opt-in independent routing mode for route paint. Keep an explicit unavailable status for unpainted Apple routes.
3. Offer the Road Intelligence choice once at the first user-initiated driving or Free Drive start. Explain requests for approximate OSM tile bounds, allow skipping, store the decision, preserve existing preferences and keep per-object switches.
4. Use routing-provider evidence and authorized cached topology for planning. Reuse Road Intelligence in active driving when independent route context and topology verify the exit. Preserve Apple route isolation and avoid additional Overpass calls for planning. Use one canonical instruction in the planner, HUD, next step, swipe preview and speech. Leave the exit unknown when the evidence is ambiguous.
5. Verify an actionable Google Places path, including a standalone prototype where access is authorized. The owner permits adapted Kite/Vela architecture, compatible libraries and license-compliant reuse. Before incorporating GPL code that changes Nova Maps licensing or distribution, present the concrete change for approval. Preserve the no-key, no-billing, no mandatory Google SDK requirements and Apple MapKit. Keep existing Apple, Photon and Hybrid results honestly attributed. Retain the V6.4 enrichment hold.
6. Keep ongoing handover in this file and HANDOVER.md, with a temporary cross-agent handoff outside the repo. Commit completed slices locally on this branch. Push together at completion or on explicit request. Preserve Fast IPA and manual-only Full Verification.

## Implementation plan

- Road Intelligence. Trace Release from mode and consent through the GPS tile, Overpass query and cache, graph match, object filtering and MapKit annotations. Reproduce forward and backward travel and side-road filtering. Correct the data flow, surface count and failure diagnostics, then check existing speed, enforcement, road name, signpost, lane, exit and toll behavior.
- Roundabouts. Preserve explicit structured and localized-text exit ordinals. Add topology evidence at an eligible independent-route boundary. Validate direction, node and exit pairing, restrictions, duplicate branches and unknown results. Share the resolved result with the canonical visual and spoken instruction.
- Traffic. Verify actual segment sources and usage rights. Trace coordinator, matcher, snapshots, planner and active renderer. Preserve valid snapshots until a newer observation is accepted and keep unavailable, partial and stale states visible. Exercise renderer width, clipping, zoom and travel progress with route-derived paint that shares one fill and casing.
- Google Places. Verify reference code, provider terms and available authorized test access. Use an isolated prototype only with suitable permission. Record the exact permission needed if the authorized path is unavailable. Integrate first-class search and attributed details only after the actual source is verified.
- Release. Add focused production-path tests and Czech/English localization together. Prepare iPhone 14 checks in Prague, Olomouc and on Czech motorways. Update project status, known issues, roadmap, changelog, provider docs and handover. Run local checks, then push once for the Fast IPA and verify the resulting artifact and manifest.

## Checkpoint 2 — Independent route context for navigation

- Confirmed source findings. The OSM exit counter had no production caller, followed the first ring branch and did not verify turn restrictions or travel direction. The planner used the raw instruction even when the canonical maneuver had a known exit.
- Completed. A complete, direction-consistent graph ring or explicitly mapped mini-roundabout supports a verified ordinal when the independent route identifies both approach and departure. Exclusions cover prohibited/ambiguous branches, incoming-only carriageways and private/service ways. Planning reads only authorized, already-loaded topology. The navigation cue, preview, planner and following instruction use the canonical ordinal. Release diagnostics show the last roundabout and its evidence. Independent guided look-ahead can choose a verified turning branch. Apple routing continues to use its own maneuver evidence and independently observed GPS road information.
- Files. `Sources/Navigation/{NavigationManeuver,NavigationProgress,NavigationSession,NavigationEventLog,RoundaboutResolver,RouteGeometryIndex}.swift`, `Sources/Design/{ExplorerView,NavigationDiagnosticsView,NavigationScreen,RoutePlannerPanel,RoutePreviewViews}.swift`, `Sources/RoadIntelligence/{NavigationRoadIntelligence,RoadObjectsEngine}.swift`, `Sources/Routing/RouteModels.swift`, matching EN/CS localization, `Tests/{RoadIntelligenceTests,RoundaboutLaneAndRoadObjectsV62Tests}.swift`, roundabout documentation and handover.
- Tests. Added directed and wrong-departure roundabout cases and a signal-after-turn fixture. Windows Swift syntax comparison, localization parity and Git whitespace checks passed. XCTest and device checks pending.
- Previous SHA. `17ff90b03f1226bff947ed6181959d8490aa0881`.
- Next step. Preserve fresh traffic snapshots through refresh errors and explicit invalidations, and make planning/navigation renderer inputs and coverage diagnostics consistent.

## Checkpoint 1 — Road object foundation

- Confirmed source findings. The feature was off by default and discoverable only in Settings. The look-ahead scorer used the geometry's forward bearing even when the matched vehicle was traveling backward. Every change to the list of map markers removed and re-added all annotations. These findings do not establish which conditions occurred on the reported iPhone.
- Production endpoint check. Two requests replaying the V6.3.1 query for the Olomouc tile returned HTTP 502 with an Overpass capacity message. No live object counts were observed from this workstation. The new diagnostics separate GPS rejection, load failure including HTTP code, unmatched directions, loaded objects and annotations submitted to MapKit.
- Completed. First-drive consent with persistent skip and existing preference preservation. Directed, restriction-aware continuation. Directional STOP and shared-junction checks. Stable unaffected annotations. Query-versioned road tile cache, including mini-roundabout node tags for the next slice.
- Files. `Sources/Design/{ExplorerView,NavigationDiagnosticsView,SettingsView}.swift`, `Sources/Map/RouteOverlayManager.swift`, `Sources/Navigation/NavigationSettings.swift`, `Sources/RoadIntelligence/{NavigationRoadIntelligence,OverpassRoadData,RoadGraph,RoadObjectsEngine}.swift`, matching EN/CS localization, `Tests/RoadIntelligenceTests.swift`, road object documentation and handover.
- Tests. Added regressions for consent persistence, backward traversal and annotation retention. Windows tree-sitter Swift parse, localization parity and Git whitespace checks passed. XCTest and device checks pending.
- Previous SHA. `12022af639b965432a016b24ab2b12b6c1bf154e`.
- Next step. Supply independently authorized route context to the road-object look-ahead and the canonical roundabout resolver. Keep Apple route and independently sourced topology isolated until permitted usage is established. Then stabilize traffic snapshots.

## Checkpoint 0

- Completed. The branch and user-approved plan are recorded. No Swift or workflow changes yet.
- Files for this checkpoint. `docs/V6_3_2_RECOVERY.md` and `HANDOVER.md`.
- Tests. The prior baseline build and artifact were checked through the GitHub Actions API. V6.3.2 build, XCTest and hardware checks are pending.
- Known blockers. Google Places UI Kit requires billing and a key. The consumer endpoints used by Kite and Vela lack confirmed permission for this integration. The Czech DATEX II traffic-flow subscription requires a server and agreement. Live Czech feed payload, local coverage and authorization to associate external data with an Apple route are unverified. See [Google Places policy](GOOGLE_PLACES_INTEGRATION_POLICY.md), [traffic provider research](GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md) and [data licensing](DATA_LICENSING.md).
- Previous SHA. `e0bf3ad66327214a204ddac55232512a5ac66ab4`.
- Next step. Isolate the road-object failure from the Release graph and annotation path, reproduce it at a production seam, then pair the fix with the first-use choice and Release diagnostics.
