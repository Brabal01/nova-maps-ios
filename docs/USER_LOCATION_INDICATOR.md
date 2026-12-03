# Native User Location Indicator & Heading Cone (V6.3)

## Overview

Outside active navigation and Free Drive (i.e., during Browse and Route Planning), Nova Maps renders an Apple-Maps-styled user location indicator (`Sources/Map/UserLocationIndicator.swift`):

- **Blue Dot:** `#007AFF` 16 pt circular core inside a 22 pt bright white contrast ring with subtle drop shadow (`UserLocationConeAnnotationView`).
- **Real GPS Accuracy Halo:** Dynamic `CAShapeLayer` scaled from real `CLLocation.horizontalAccuracy` via `MKMetersPerMapPointAtLatitude` (`UserLocationConeMath.accuracyRadiusPoints`). Hidden when accuracy is invalid or smaller than the dot; never fabricates a fixed-size circle.
- **Translucent Heading Cone:** Radial-gradient blue wedge (~62° spread) emanating from the dot center, rotating independently on its own `UIView` transform without triggering SwiftUI rebuilds or map overlay redraws.

## Heading Filtering & Orientation Separation

- `LocationEngine` (`Sources/Location/LocationEngine.swift`) runs Core Location heading updates (`headingFilter = 2`, synced with `UIDevice.current.orientation`) ONLY while foregrounded and NOT in active navigation (avoiding duplicate `CLLocationManager` instances and preserving battery).
- `HeadingFilter` applies circular shortest-arc interpolation across 0°/360°, a 2.5° sensor-noise deadband, exponential smoothing (`0.28`), preference for valid `trueHeading` with `magneticHeading` low-confidence fallback, accuracy gating (`≤ 35°` reliable, `≤ 65°` low-confidence, otherwise rejected), and 8-second staleness expiry.
- **Compass compatibility:**
  - **North Up:** Map stays locked to North (`heading = 0`); only the heading cone rotates as the user turns the phone (works while standing completely still).
  - **Heading Up:** Map rotates smoothly to reliable heading; cone angle is computed via `NavigationMath.delta(mapHeading, deviceHeading)` so there is ZERO double rotation.
- **Stale / Lost GPS:** Blue dot dims (`alpha = 0.45`, gray core) and cone hides cleanly until fresh location arrives.
- **Mode Transitions:** Entering active navigation sets `showsUserLocation = false` (handing off cleanly to `NavigationMapPinView`); ending navigation restores `showsUserLocation = true` with zero duplicate markers.
