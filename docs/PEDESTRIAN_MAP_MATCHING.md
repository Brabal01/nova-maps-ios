# Pedestrian Map Matching 2.0 & GPS Validity Separation (V6.3)

## Root Cause of False "GPS Unavailable" While Walking

In V6.2:
1. `NavigationProfile(mode: .walking).eventAccuracy` was `18 m`, and `NavigationSession.receive` transitioned `state` to `.gpsUnavailable` whenever a rejected fix had `accuracy > eventAccuracy` — even though GPS was actively delivering fresh fixes every second!
2. `RouteGeometryIndex.match` used a tight `12 m` walking corridor (`baseCorridor * 0.80`), so walking on an unmapped sidewalk or opposite side of a wide street caused `reliable = false` and `"Checking your position"`.
3. `NavigationTracker` snapped the visual walking marker onto the vehicle road centerline (`match.point`) rather than preserving the pedestrian's true filtered sidewalk position.

## V6.3 Architecture

- **Strict GPS Validity vs. Route Matching Separation:**
  - `GPSValidityState` (`.valid`, `.reducedAccuracy`, `.stale`, `.unavailable`) is tracked independently of `RouteMatchState` (`.onRoute`, `.withinPedestrianCorridor`, `.temporaryDeviation`, `.matchingUncertain`, `.confirmedOffRoute`, `.rerouting`, `.locationUnavailable`).
  - `NavigationSession.receive` NEVER enters `.gpsUnavailable` solely because horizontal accuracy is 19–55 m or route matching is momentarily uncertain; `.gpsUnavailable` is reserved for permission denial, unusable fixes (`accuracy < 0` or `> 1.5 × maxAccuracy`), or genuine GPS silence exceeding `staleAfter`.
- **Pedestrian Trajectory Bearing (`PedestrianMotionEstimator`):**
  - Derives actual walking direction from rolling GPS position history (displacement `≥ 5.0 m`), completely decoupled from phone compass orientation. Holding the phone sideways or backwards never triggers opposite-direction rerouting.
- **Adaptive Pedestrian Corridor (`PedestrianCorridorModel`):**
  - Expands smoothly (`18–32 m`) when walking parallel to the planned route (`headingDelta ≤ 55°`) with steady forward progression, tolerating unmapped sidewalks, opposite sides of wide roads, plazas, and obstacle detours without false rerouting.
  - Tightens sharply (`11–17 m`) when diverging (`headingDelta > 65°`) or moving away from the route so genuine wrong turns, missed maneuvers, and opposite-direction travel still trigger fast rerouting.
- **True Position Preservation:** Walking mode presents the user's true filtered GPS position (`fix.point`) on the sidewalk while computing route progress, maneuver distances, ETA, and arrival from the reliable route projection.
- **Driving Non-Regression:** Driving profile thresholds (`maxAccuracy: 45`, `eventAccuracy: 26`, `baseCorridor: 24`) remain unchanged.
- **Verification:** Covered by 17 deterministic replay scenarios in `Tests/V63PedestrianMapMatchingTests.swift`.
