# Nova Maps V6.5 - Radar Intelligence 2.0

## 1. Baseline audit

Production path:

`NavigationSession.receive -> NavigationRoadIntelligence.receive ->
Overpass RoadTile -> RoadGraph -> RoadNetworkMatcher -> SpeedCameraProvider ->
AverageSpeedZoneTracker -> RoadDrivingInfo -> RoadContextView / RouteMapMarker -> NavigationVoice`

Key files:

- `Sources/RoadIntelligence/NavigationRoadIntelligence.swift`
- `Sources/RoadIntelligence/SpeedCameraProvider.swift`
- `Sources/RoadIntelligence/OverpassRoadData.swift`
- `Sources/RoadIntelligence/RoadGraph.swift`
- `Sources/RoadIntelligence/RoadNetworkMatcher.swift`
- `Sources/Navigation/NavigationSettings.swift`
- `Sources/Design/RoadIntelligenceViews.swift`
- `Sources/Design/NavigationScreen.swift`

Existing behaviour at V6.4.2:

- OSM `type=enforcement` relations are fetched only for a `RoadTile` created with
  `includesEnforcement`, and only when `JurisdictionPolicy.permitsMappedEnforcement` is true.
- `JurisdictionPolicy` allows `CZ` and `PL`; everything else is disabled.
- `SpeedCameraProvider` accepts `enforcement=maxspeed` (fixed speed),
  `enforcement=traffic_signals` (red light) and `enforcement=average_speed` (average section).
- The current section model requires `from`, optional `to`, at least one `device` node, all
  anchors and devices on the **same OSM way**, no `via`, no branching, and a unique device near the
  end anchor. This excludes multi-way average-speed sections.
- `AverageSpeedZoneTracker` establishes entry by bracketing the mapped start, uses observed
  offset and monotonic elapsed time, and clears when the matched way changes or the fix gap
  exceeds 4 seconds. The way-change reset makes a continuous multi-way section impossible.
- `NavigationRoadIntelligence.cameraEvents` contains `guard !guided else { return (nil, reading, nil) }`.
  This suppresses camera approach presentation during all guided navigation. The historical
  rationale was the Apple data boundary; the guard is broader than the boundary because the
  warning uses only the GPS fix and the independently matched OSM way.
- Camera markers are appended only for the currently approaching camera (`details.camera`), not
  for the full verified section or all nearby enforcement objects.
- `RoadContextView` shows a camera label and average label in the bottom-left road context; there
  is no compact priority radar card and no section progress bar.
- Warning distance is a fixed `cameraDistance` stepper (75-300 m), default 150 m.
- Mobile enforcement has no approved live provider; OSM has no reliable live mobile reports.

## 2. Approved decisions

- **Q2:** Enable independently GPS-derived current-road enforcement warnings during Apple, OSRM
  and Valhalla guided navigation and Free Drive. Route-specific forward prediction remains limited
  to OSRM/Valhalla. Apple route geometry, steps and identifiers never enter OSM requests/matching.
- **Q3:** Implement stable multi-way average-speed sections by enforcement relation identity.
  Reject incomplete/ambiguous relations. Do not use predicted distance or instantaneous speed
  samples. Label partial measurements honestly.
- **Q4:** Add a canonical `mobileEnforcement` category, but no provider and no fake markers in
  V6.5. Generic police reports never become mobile cameras.
- **Q5:** Adaptive warning distance:
  `clamp(speed x 10 s, 150 m, 600 m) x preference`, preference Short `0.75`, Normal `1.0`,
  Long `1.3`; average-section entry `x1.2`; documented final cap. Preserve manual fixed mode.
- **Q7:** Keep CZ/PL as the initial allowlist. Improve policy architecture and diagnostics. No new
  country without a documented legal review; no user override.

## 3. Target data model

```swift
enum EnforcementCategory {
    case fixedSpeed
    case redLight
    case averageSpeed
    case mobileEnforcement
    case combinedSpeedAndRedLight
    case otherVerified
}

struct EnforcementSection {
    let id: Int64                 // OSM relation id; stable across way changes
    let category: EnforcementCategory
    let direction: RoadDirection
    let segments: [SectionSegment] // ordered, directed, contiguous
    let length: Double
    let entry: GeoPoint
    let exit: GeoPoint
    let limit: RoadSpeedLimit?
    let source: EnforcementSource
}
```

`SectionSegment` carries `wayID`, `direction`, `startOffset`, `endOffset`, `geometry` and the
cumulative section offset. A section is built only when a unique directed path exists between the
relation anchors and all member ways are present in the loaded graph. Ambiguous, branched,
disconnected, incomplete or stale relations are rejected rather than guessed.

Tracking:

- Identity is the relation id, never the way id.
- Entry is confirmed only by a reliable fix bracketing the entry point within the configured
  tolerance, with direction agreement.
- Distance is the observed along-section delta. Time is monotonic elapsed time.
- A way transition inside a valid section keeps the measurement.
- A gap longer than the validity window marks confidence low; it never fabricates distance.
- Reversal, leaving the section, identity change or completion resets/invalidates.
- Starting inside is reported as partial; no full-section average is claimed.

## 4. Warning policy

- Warning lead uses reliable GPS speed. If speed is unavailable, use a conservative fallback
  (urban 150 m, higher-road 300 m) rather than an aggressive lead.
- Warning distance is computed once per encounter identity and does not oscillate with minor
  speed changes. A small hysteresis band prevents repeated announcements.
- Direction, current-road matching and forward continuity determine relevance.
- Opposite carriageways, parallel roads, grade-separated roads, passed cameras and inaccessible
  branches are excluded.
- If direction cannot be verified, suppress the directional warning or label it as an uncertain
  nearby report. Do not guess.
- Camera warnings are informational and must encourage compliance; the app must never suggest
  accelerating after a camera.

## 5. UI plan

- **Radar card:** one compact card for the highest-priority active warning, placed below the main
  maneuver instruction. Fields: category icon, title, remaining distance, verified limit, current
  speed, source/report status. Auto-dismiss when passed or invalid.
- **Average-section HUD:** compact strip above the bottom navigation panel while a verified section
  is active. Fields: section title, limit, current speed, observed average, remaining distance and
  a progress bar. If entry was not observed, show "partial measurement" and no full average.
- **Markers:** distinct native annotations for fixed, mobile, average start/end, red-light and
  combined cameras. Stable identity; no duplicate per GPS update; readable in light/dark/satellite.
- **Priority:** immediate maneuver > radar card > average section > routine road context. The
  maneuver instruction is never covered.

## 6. Provider status

- OSM/Overpass is the current static enforcement source. It does not certify that a device is
  active. Attribution and ODbL terms apply.
- Mobile enforcement: no approved live source in V6.5. The category and provider seam exist, but
  the UI must state that data is unavailable.
- Waze: unavailable under the audited constraints. See `WAZE_INTEGRATION.md`.
- Jurisdiction: CZ and PL only in the initial implementation; no new country without a documented
  review.

## 6a. Implemented model (build 31)

- `SpeedCameraProvider` is now a graph-wide index built once per loaded tile. It is no longer
  recreated for every matched way.
- `Section` carries an ordered directed `Segment` list, cumulative section offsets, per-way
  cumulative offsets, stable relation identity, entry/exit points and a verified marker offset.
- `directedPath` is bounded (256 edges, 20 km, 20,000 queue states) and rejects multiple possible
  paths. `section` members, when present, restrict the path. Incomplete relations are rejected.
- `AverageSpeedZoneTracker` tracks by relation id and section offset. A way transition does not
  reset it. Entry is inferred only from a bracketed crossing within 40 m and 4 s. A gap over 12 s
  keeps the section visible but removes the measured average and labels the next observation
  partial. Reversal and section identity changes invalidate.
- `NavigationRoadIntelligence.cameraEvents` no longer returns `nil` for guided navigation. It uses
  only the GPS fix, the independently matched OSM way, direction and section offset. Apple route
  geometry, step text and identifiers are not involved.
- Adaptive warning lead is implemented in `NavigationSettings.RoadValues.cameraLeadDistance`:
  clamp(speed x 10 s, 150, 600) x preference, average entry x1.2, final bound 700 m. A manual fixed
  mode is retained. Existing stored `cameraDistance` values decode as fixed mode; fresh
  configurations start adaptive.
- A compact `RoadAlertCard` is placed below the maneuver instruction. It shows camera category,
  remaining distance, verified limit and current speed, or the active average section with limit,
  current speed, observed average, remaining distance, progress and partial/low-confidence status.
- Enforcement markers are native annotations with stable relation/role identity and distinct
  category glyphs. Passed markers dim. The average section has start and end markers.
- The average tracker is preserved across a background transition while guided; position updates
  and expiry still decide whether the measurement remains valid.
- Diagnostics now report country, policy decision, verified section counts, the last camera
  approach and active average section/partial/confidence.

## 7. Test plan

- Fixed camera, direction-specific camera, opposite carriageway, parallel road, red light,
  combined camera, mobile report, generic police report, passed camera, expired report, disabled
  category, restricted jurisdiction, active navigation, Free Drive, provider unavailable.
- Average sections: valid entry/exit, multiple OSM ways, tile refresh, start inside, stops, GPS
  interruption, reversal, leaving, background recovery, missing limit, invalid geometry,
  incomplete relation, duplicate identities.
- Adaptive distance: speed changes, unreliable speed fallback, hysteresis, average entry multiplier.
- UI: radar card does not cover the maneuver instruction; average HUD progress; marker identity;
  camera zoom/padding; Reduce Motion and Dynamic Type.

Executed locally: none. Fast IPA compiles only. Targeted `Full Verification` is required.
