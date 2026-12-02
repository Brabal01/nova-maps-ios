# V4 checkpoint scope

Sections 5–54 of the V4 brief are listed below. **Implemented** refers to code at this checkpoint. The separate [project status](PROJECT_STATUS.md) records verification. **Partial** means the listed behavior is available within a reduced scope. **Deferred** means the capability is absent from the production user interface. **Blocked** means a data, permission or platform dependency prevents release under the current scope.

| Brief section | Status | Checkpoint behavior |
| --- | --- | --- |
| 5. Architecture | Partial | Independent GPS/OSM pipeline and provenance. No Apple route enrichment. |
| 6. Acquisition | Partial | Bounded local tiles, coalescing, cancellation, cooldown and backoff. No speculative route corridor. |
| 7. Cache | Implemented | Temporary bounded tile cache, age checks and reset. Camera data is static only. |
| 8. Topology | Partial | Ordered OSM geometry, node connectivity, orientation, access and via-node checks. Conditional and via-way restrictions are conservatively unresolved. |
| 9. Map matching | Implemented | Road-indexed GPS, measured course, error margin and continuity. |
| 10. Parallel roads | Partial | Deterministic road, ramp, carriageway and bridge tests. Device validation remains. |
| 11. Speed limits | Partial | Explicit numeric, directional, unit and some symbolic and lane limits. No implicit national values. |
| 12. Conditional limits | Partial | Weekdays, time, overnight and direction in supported regional time zones. Unknown conditions suppress output. |
| 13. Speed display | Implemented | Compact numeric sign beside GPS speed in driving and Free Drive. |
| 14. Overspeed | Implemented | Visual, configurable tolerance, hysteresis, cooldown and optional shared audio. |
| 15. Upcoming limit | Partial | Only in Free Drive for a single verified continuation. |
| 16. Camera sources | Partial | Supported enforcement relation types. Standalone cameras with ambiguous travel direction are omitted. |
| 17. Fixed cameras | Partial | Same-way approaches in Free Drive in eligible areas. Guided advance warnings remain deferred. |
| 18. Red-light cameras | Partial | Explicit same-way directional enforcement relations in Free Drive. No signal state. |
| 19. Average-speed zones | Partial | Verified single-way, generally single-tile zones. Free Drive approach and confirmed entry in both modes. |
| 20. Average speed | Implemented | Monotonic elapsed time and matched distance, including stops. Invalid continuity removes the result. |
| 21. Mobile cameras | Blocked | No approved current source. |
| 22. Jurisdiction | Partial | Czechia and Poland confirmed interior supported. Other and uncertain locations disabled. |
| 23. Camera relevance | Partial | Same-road and direction checks and passage suppression in Free Drive. No route-specific approach predictions. |
| 24. Camera UI | Implemented | Compact labeled notices, optional map markers and estimated average panel. |
| 25. Lane parsing | Deferred | The live sample contains lane data. No production lane parser. |
| 26. Lane recommendation | Blocked | Needs a verified outgoing way for the selected route. |
| 27. Preview lanes | Blocked | Needs a permitted route association. V2 presentation retained. |
| 28. Active lanes | Blocked | Needs a permitted route association. |
| 29. Maneuver icons | Deferred | Existing Apple step text, guidance and neutral maneuver symbols remain. |
| 30. Roundabout exits | Blocked | Reliable route-bound entry and exit unavailable. |
| 31. Roundabout presentation and speech | Blocked | Numbered exit data unavailable. Existing Apple guidance remains. |
| 32. Direction signs | Blocked | Requires confirmed route approach and departure. |
| 33. Current road name | Implemented | Localized OSM name or mapped road reference on confidently matched ways. |
| 34. Route signals | Blocked | Requires confirmed route approach and direction. |
| 35. Route stops | Blocked | Requires confirmed route approach and direction. |
| 36. Route crossings | Blocked | Requires confirmed planned road and crossing. |
| 37. Tunnels and bridges | Partial | Context from OSM tags and results suppressed during stale GPS. No structure-length display. |
| 38. Tolls | Partial | Current explicit passenger-car toll context. No prices or toll scheme inference. Existing avoidance retained. |
| 39. Along-road distance | Partial | Calculated along matched geometry for local features. No cross-provider planned distance. |
| 40. Alert coordination | Partial | Overspeed and camera deduplication and shared sound/voice yield to Apple prompts. Other road-event priorities remain pending. |
| 41. Rerouting | Partial | Existing Apple rerouting stays functional. Local OSM remains fix-based and cannot install an old route response. No route-attached events. |
| 42. Free Drive | Partial | Speed, road name, limit change, mapped enforcement and estimated average. Mobile alerts unavailable. |
| 43. Interface | Implemented | Shared V3.2 guidance surfaces, adaptive materials and no empty road placeholders. |
| 44. Hierarchy | Partial | Contextual road HUD, speed sign, marker and zone panel. Route-specific top-panel elements pending. |
| 45. Color and accessibility | Partial | System roles, text, symbols and accessibility identifiers. Device Dynamic Type and accessibility checks pending. |
| 46. Layers | Partial | Independent camera-marker preference with geography and relevance suppression. Other road layers pending. |
| 47. Settings | Partial | Actual speed, camera, edge context and data controls. Route-specific and mobile toggles absent. |
| 48. Privacy and performance | Partial | Coarse request bounds and no GPS history, bounded cache and spatial index. Physical energy profiling pending. |
| 49. Degraded operation | Implemented | Apple navigation continues while supplemental data is stale, unavailable or unreliable. |
| 50. Diagnostic simulation | Partial | Existing V3 and new Debug-only speed, signal loss and enforcement demonstrations. Further scenarios pending. |
| 51. Unit tests | Partial | New deterministic road, speed, network, jurisdiction and zone tests. Full brief matrix pending. |
| 52. Live data | Partial | Olomouc base tile verified. First Prague enforcement query timed out. Coverage varies and further live checks remain. |
| 53. UI tests and screenshots | Partial | Existing simulator scenarios and implemented V4 contexts. No screenshots for features absent from the application. |
| 54. Physical iPhone | Partial | Acceptance plan prepared. Execution requires hardware. |
