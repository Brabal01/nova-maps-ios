# Radar Engine 3.0

## Build 47 checkpoint

Radar map activation controls map visibility independently of route guidance and alert categories. Map consent can be granted or revoked without enabling the guided Road Intelligence feature. Stable marker identities and existing directed/audio lifecycle still apply. The test target contains a labeled no-route marker and detail journey using the production map and annotation views.

The bounded Overpass repeat near Olomouc returned HTTP 502 twice. A bounded OSM object read confirmed the four sampled nodes still use the mapped speed-camera tag. Two lack direction and one lacks a mapped speed limit. These tags establish source evidence only. [OpenStreetMap object API](https://wiki.openstreetmap.org/wiki/API_v0.6)

The build 47 iPhone 14 simulator passed all 13 radar-engine and ten speed-camera tests. The route-free layer test rendered fixed-speed, traffic-light, combined and average-section markers through the app and opened a fixed camera with an unknown direction. Labeled Free Drive captures show a fixed warning and a partial average-speed state. Physical driving and audio acceptance remain open. [Screens 32, 33, 61 and 62](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881/artifacts/15933019891)

## 1. Why the previous radar layer could not work

The V6.x radar path was route- and navigation-dependent:

`NavigationSession.receive -> NavigationRoadIntelligence.receive -> Overpass RoadTile -> RoadGraph -> RoadNetworkMatcher -> SpeedCameraProvider -> details.enforcementMarkers -> NavigationScreen`

Source inspection and a live bounded OSM probe established these independent failures:

1. **Standalone camera nodes were never requested.** `OverpassClient.query` requested `relation[type=enforcement]` only through `rel(bn.roadNodes)`. A real mapped `node[highway=speed_camera]` without a complete enforcement relation was therefore absent from every production request. A bounded Olomouc probe on 2026-12-04 (`49.55,17.20,49.64,17.32`, OSM base `2026-12-04T20:58:06Z`) returned **8 standalone camera nodes and 0 enforcement relations**. The old request would have returned none of the cameras.
2. **The parser rejected documented relation forms.** A fixed camera beside the road may have a `device` node that is not a member of the road way; the old code required the device to be on the directed path. Off-road devices, way/area devices and relations without a complete path disappeared. Average sections also required a complete `from`/`to` path before any marker existed.
3. **Map markers depended on active navigation and the current way.** Markers came only from `session.road.details?.enforcementMarkers`, which exists only after a road match and only lists sections containing the matched way. Ordinary browsing and route planning had no radar layer at all. Audio/speed-limit/route state could suppress the entire layer.
4. **Free Drive never reached the audio consumer.** The road-alert delivery block was inside `if let progress, validInstructions, !simulated`. Free Drive has no guided progress, so `pendingRoadAlert` was produced but discarded. This is RADAR-001.
5. **Deduplication ran before audio acceptance.** `SpeedCameraProvider.cameraEvents` inserted the relation id into `alertedCameras` before `NavigationVoice.roadAlert` was called. `NavigationVoice` then silently returned when another utterance or tone was active. The warning was permanently consumed without being heard. This is RADAR-002.
6. **Predictive enforcement prefetch used a coarse country test on any upcoming maneuver.** A preloaded tile could include enforcement for another jurisdiction or before a current-fix policy decision. Current-fix acquisition was stricter; predictive acquisition was not. This is RADAR-003.
7. **Average-section state was cleared by graph replacement and invalid fixes.** `requestTile` called `averageSpeed.clear()` and `invalidateDetails` cleared it again. A tile refresh or short GPS rejection reset an otherwise valid section. This is part of RADAR-004.
8. **Reversed digitization and forward-only section lookup.** The directed path itself supports reversed ways, but section markers/approaches never traversed the next unambiguous way and the map only considered the current way. A camera on a predecessor/next OSM segment was missed.

## 2. Radar 3.0 architecture

| Responsibility | Type |
|---|---|
| Bounded OSM acquisition, canonical parsing, provider cache | `RadarOverpassClient`, `RadarOverpassParser`, `RadarRepository` |
| Canonical map object | `RadarEnforcementMarker` |
| Independent map layer and state machine | `RadarLayerStore` |
| Directed road evidence, sections and device approaches | `SpeedCameraProvider` |
| Driving approach and average-speed HUD | `NavigationRoadIntelligence` |
| Event lifecycle and audio delivery | `NavigationSession` and `NavigationVoice` |
| Regional eligibility | `JurisdictionPolicy` (CZ, PL) |
| Presentation | `RadarMapViews`, `RouteOverlayManager`, `NavigationScreen`, `ExplorerView` |

### Acquisition

The map layer sends one debounced, bounded viewport request:

```overpass
(
  node["highway"="speed_camera"](bbox);
  node["enforcement"~"^(maxspeed|average_speed|traffic_signals|red_light_camera)$"](bbox);
  relation["type"="enforcement"]["enforcement"~"^(maxspeed|average_speed|traffic_signals|red_light_camera)$"](bbox);
);
out body;
>;
out geom;
```

`RadarRepository` is cache-first (6 h memory, 48 h disk, 7-day source bound), has 20 s pacing, exponential failure backoff, cancellation checks and a bounded disk cache. The requested box is capped at 0.20° latitude by 0.30° longitude. Viewports larger than 0.8° by 1.2° show “Zoom in to load mapped cameras” instead of issuing a nationwide request.

The navigation graph has a separate, current-fix request:

- keeps the existing road/restriction/traffic-object query,
- adds `node[highway=speed_camera]` inside the enforcement tile,
- finds enforcement relations through road nodes, camera nodes and average `section` ways,
- explicitly retrieves relation `device`, `from` and `to` nodes and `section` way geometry.

Predictive prefetch is topology-only. Enforcement is acquired only for the current independently observed fix after consent and regional policy.

### Canonical object and deduplication

`RadarEnforcementMarker` carries a stable source identity (`node-<id>` or `rel-<id>-<role>`), kind, position, limit, direction evidence, OSM object, relation identity, source timestamp, evidence class and section length.

A standalone camera node and a relation device with the same node id are merged. An independently mapped camera node is kept separate. No proximity-only merging is performed. Direction tags (`260`, cardinal, `both`, `forward`, `backward`) are preserved literally; numeric/cardinal bearings are available for comparison, while `both` and unknown directions are never treated as carriageway proof.

Only documented enforcement forms are accepted. `highway=speed_display`, generic surveillance, toll/weight/height enforcement relations and `man_made=speed_camera` (a documented possible mistagging) are not treated as speed cameras.

### Map layer

The layer is enabled separately from driving warnings (`radarMapEnabled`). It requires explicit OpenStreetMap data consent (`road.enabled`). States are:

`disabled`, `consentRequired`, `idle`, `loading`, `available`, `empty`, `stale`, `unavailable`, `regionRestricted`, `regionUnknown`, `zoomIn`.

Markers are native MapKit annotations with stable identity, category glyphs, clustering and tap-to-detail. A marker is shown without a route, navigation progress, speed limit, audio permission or a direction-verified approach. Unknown values are displayed as unknown. The detail sheet shows the OSM object, relation, limit, raw direction, data timestamp and honest evidence text.

The map layer is independent of Apple, Valhalla and OSRM. No route geometry is sent to Overpass: only a small viewport bounding box.

### Driving approach

`SpeedCameraProvider` now contains:

- complete directed average sections,
- fixed/red-light sections,
- standalone camera devices,
- relation device nodes,
- way associations with cumulative offsets,
- direction evidence from one-way tags, explicit forward/backward tags and numeric bearings.

`approach(for:speed:graph:lead:)` checks the current way and up to three unambiguous forward continuations. Junctions are not guessed. A camera is actionable only when it is ahead on the matched travel direction and the direction evidence matches the travel bearing or the one-way road direction. Unknown direction remains map-only. Opposite carriageways are rejected by the bearing/one-way test.

### Event lifecycle

`NavigationSession` owns a pending event with `detected`, `pending`, `accepted/delivered`, `expired` and `suppressed` outcomes. `NavigationVoice.roadAlert` returns an explicit acceptance result (`toneStarted`, `speechStarted`, `busy`, `unavailable`, `disabled`). A busy synthesizer/player no longer consumes the event: it stays pending and is retried on later fixes/ticks until it is delivered or the camera is passed. Maneuver guidance within 100 m keeps priority and the radar event stays pending. Free Drive delivery is outside the guided-progress branch.

### Average-speed sections

Tracking remains keyed by relation id, not way id. The tracker survives graph replacement only when the accepted section length is demonstrably equivalent (within 5 m). Long GPS gaps keep the section visible but remove the measured average and label the next observation partial. Reversal clears. No predicted positions add distance.

## 3. Regional policy

CZ and PL remain the only enabled jurisdictions. The authoritative policy is applied to:

- map-layer acquisition,
- navigation tile acquisition,
- prefetch (topology only),
- cache use,
- markers,
- warnings and audio,
- average-speed display.

A known restricted country, an unknown country and a border-uncertain fix all suppress output. No preference overrides the policy. Radar coverage is not a claim that a device is active.

## 4. Real-data evidence

Bounded public Overpass check, 2026-12-04:

| Check | Result |
|---|---|
| Bounding box | `49.55,17.20,49.64,17.32` (Olomouc) |
| OSM base | `2026-12-04T20:58:06Z` |
| Standalone `highway=speed_camera` nodes | 8 |
| Enforcement relations | 0 |
| Direction variants observed | absent, `both`, `260` |
| Limit variants observed | absent, `50` |
| Production parser fixture | all four selected Olomouc nodes retained |

This directly proves why an enforcement-relation-only query cannot display Olomouc radar cameras. The production map layer queries standalone nodes first-class.

## 5. Tests

`Tests/V7RadarEngineTests.swift` covers:

- standalone node acquisition and retention,
- real Olomouc-shaped nodes,
- relation devices, off-road devices and node/relation deduplication,
- independent devices kept separate,
- average-section boundaries and mapped length,
- map markers without navigation,
- consent, regional policy, category filtering and empty states,
- direction-confirmed approach,
- opposite-carriageway rejection,
- unknown-direction map-only behaviour,
- one-way evidence,
- next-way approach,
- reversed way digitization,
- average continuity across equivalent graph replacement,
- production map composition without a route.

`Tests/SpeedCameraTests.swift` continues to cover the existing adaptive warning policy, multi-way section identity, tracker honesty and provider-independent alert store.

Execution evidence:

- `NovaMapsTests/V7RadarEngineTests`: 13 passed.
- `NovaMapsTests/SpeedCameraTests`: 10 passed.
- Full Verification run 47453014411 passed the targeted camera suite.
- A broader unit run executed 430 tests with 43 legacy failures outside radar/transit; those failures are recorded separately and are not claimed green.

Not executed locally on this Windows workspace: XCTest, simulator, audio hardware, screenshots and physical iPhone 14 checks.

## 6. Known limitations

- OSM mapped data is community data. It does not certify that a device is present, active or calibrated.
- Coverage and direction completeness vary. Unknown direction is map-only by design.
- A camera in a jurisdiction not reviewed by the project remains unavailable even if OSM maps it.
- Mobile enforcement has no authorised live provider and is not synthesized.
- Overpass is a shared public service. Requests are bounded, debounced and cache-first, but the public endpoint can be busy.
- The physical driving test remains mandatory before calling audio delivery verified.
