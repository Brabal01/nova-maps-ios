# V4 capability review after V4.1

All 50 sections are retained. The final column identifies why each incomplete capability stays open. See [field and release verification](PROJECT_STATUS.md).

| V4 section | Status | V4.1 result | Remaining dependency |
| --- | --- | --- | --- |
| 5. Architecture | Partial | Independent GPS/OSM pipeline and provenance. No Apple route enrichment. | Permission |
| 6. Acquisition | Partial | Bounded local tiles, coalescing, cancellation, cooldown and backoff. No speculative route corridor. | Permission and source limits |
| 7. Cache | Implemented | Temporary bounded tile cache, age checks and reset. Camera data is static only. | Implemented within scope |
| 8. Topology | Partial | Ordered OSM geometry, node connectivity, orientation, access and via-node checks. Conditional and via-way restrictions are conservatively unresolved. | Technical topology |
| 9. Map matching | Implemented | Road-indexed GPS, measured course, error margin and continuity. | Implemented within scope |
| 10. Parallel roads | Partial | Deterministic road, ramp, carriageway and bridge tests. Device validation remains. | Field verification |
| 11. Speed limits | Partial | Explicit numeric, directional, unit and some symbolic and lane limits. No implicit national values. | Data coverage |
| 12. Conditional limits | Partial | Weekdays, time, overnight and direction in supported regional time zones. Unknown conditions suppress output. | Technical syntax and coverage |
| 13. Speed display | Implemented | Compact numeric sign beside GPS speed in driving and Free Drive. | Implemented within scope |
| 14. Overspeed | Implemented | Visual, configurable tolerance, hysteresis, cooldown and optional shared audio. | Implemented within scope |
| 15. Upcoming limit | Partial | Only in Free Drive for a single verified continuation. | Permission |
| 16. Camera sources | Partial | Supported enforcement relation types. Standalone cameras with ambiguous travel direction are omitted. | Data completeness |
| 17. Fixed cameras | Partial | Same-way approaches in Free Drive in eligible areas. Guided advance warnings remain deferred. | Permission and coverage |
| 18. Red-light cameras | Partial | Explicit same-way directional enforcement relations in Free Drive. No signal state. | Permission and coverage |
| 19. Average-speed zones | Partial | Verified single-way, generally single-tile zones. Free Drive approach and confirmed entry in both modes. | Geometry and coverage |
| 20. Average speed | Implemented | Monotonic elapsed time and matched distance, including stops. Invalid continuity removes the result. | Implemented within scope |
| 21. Mobile cameras | Blocked | No approved current source. | Live data source |
| 22. Jurisdiction | Partial | Czechia and Poland confirmed interior supported. Other and uncertain locations disabled. | Jurisdiction and field verification |
| 23. Camera relevance | Partial | Same-road and direction checks and passage suppression in Free Drive. No route-specific approach predictions. | Permission and data |
| 24. Camera UI | Implemented | Compact labeled notices, optional map markers and estimated average panel. | Implemented within scope |
| 25. Lane parsing | Deferred | Independent `turn:lanes` is known from the Olomouc sample. V4.1 adds accurate maneuver placement and keeps lane parsing out until a route association is accepted. | Implementation priority |
| 26. Lane recommendation | Blocked | Needs a verified outgoing way for the selected route. | Route association |
| 27. Preview lanes | Blocked | Needs a permitted route association. V2 presentation retained. | Permission |
| 28. Active lanes | Blocked | Needs a permitted route association. | Permission |
| 29. Maneuver icons | Partial | Shared typed icons and voice from the accepted Apple step. Unknown or conflicting cases have a neutral icon. Verified turn or roundabout symbols require corroborating evidence. | Provider fields and field verification |
| 30. Roundabout exits | Partial | Explicit provider roundabout language requires geometric corroboration. A provider-supplied exit ordinal may be read. Computing the ordinal from an independent road graph requires a permitted association or independent route. | Topology and permission |
| 31. Roundabout presentation and speech | Partial | Supported roundabouts have a matching visual and provider-authored voice instruction. Uncertain geometry falls back to a neutral display. No synthesized exit or directional topology is claimed. | Provider coverage and field checks |
| 32. Direction signs | Blocked | Requires confirmed route approach and departure. | Permission and data |
| 33. Current road name | Implemented | Localized OSM name or mapped road reference on confidently matched ways. | Implemented within scope |
| 34. Route signals | Blocked | Requires confirmed route approach and direction. | Permission and route topology |
| 35. Route stops | Blocked | Requires confirmed route approach and direction. | Permission and route topology |
| 36. Route crossings | Blocked | Requires confirmed planned road and crossing. | Permission and route topology |
| 37. Tunnels and bridges | Partial | Context from OSM tags and results suppressed during stale GPS. No structure-length display. | Implementation scope |
| 38. Tolls | Partial | Current explicit passenger-car toll context. No prices or toll scheme inference. Existing avoidance retained. | Data coverage |
| 39. Along-road distance | Partial | Calculated along matched geometry for local features. No cross-provider planned distance. | Permission and geometry |
| 40. Alert coordination | Partial | Shared maneuver identity, voice deduplication, stale speech cancellation and V4 road-audio priority. Additional routed road-event audio depends on those features. | Implementation scope |
| 41. Rerouting | Partial | V4.1 hardens route replacement and cue invalidation. The independent current road pipeline stays fix-based. Route-attached events remain out of scope. | Permission |
| 42. Free Drive | Partial | Speed, road name, limit change, mapped enforcement and estimated average. Mobile alerts unavailable. | Missing mobile data source |
| 43. Interface | Implemented | V3.2 guidance surfaces retained. V4.1 adjusts symbol semantics and current/next text hierarchy. | Implemented within scope |
| 44. Hierarchy | Partial | V4.1 prioritizes the current guide step and rounds guidance fields. Lane and sign cards remain pending route association. | Permission |
| 45. Color and accessibility | Partial | System roles, text, symbols and accessibility identifiers. Device Dynamic Type and accessibility checks pending. | Field verification |
| 46. Layers | Partial | Independent camera-marker preference with geography and relevance suppression. Other road layers pending. | Implementation scope |
| 47. Settings | Partial | Actual speed, camera, edge context and data controls. Route-specific and mobile toggles absent. | Dependencies of pending features |
| 48. Privacy and performance | Partial | Coarse request bounds and no GPS history, bounded cache and spatial index. Physical energy profiling pending. | Field performance |
| 49. Degraded operation | Implemented | Apple navigation continues while supplemental data is stale, unavailable or unreliable. | Implemented within scope |
| 50. Diagnostic simulation | Partial | V4.1 adds ordinary right/left and local diagnostic recording. Some complex route fixtures and physical scenarios remain pending. | Simulator scope |
| 51. Unit tests | Partial | Adds alignment, turn geometry, roundabout, formatting, speech, consecutive-step and diagnostics regressions. Real road and deferred feature coverage remains separate. | Test scope |
| 52. Live data | Partial | V4 Olomouc OSM sample confirmed. V4.1 adds independent optional live MKDirections checks; see project status for results. | Provider availability |
| 53. UI tests and screenshots | Partial | Adds labeled right/left simulator screenshots. Unsupported route-specific objects and physical capture remain pending. | Simulator and feature coverage |
| 54. Physical iPhone | Partial | Revised device test plan covers user-reported issues, real junctions, route changes and optional diagnostics. V4.1 on-device execution remains pending. | Physical iPhone |
