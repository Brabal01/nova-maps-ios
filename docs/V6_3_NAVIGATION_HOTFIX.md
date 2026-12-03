# V6.3 Navigation Hotfix — Solid Route Rendering, Smooth Recenter & Compass

## 1. Solid Driving Route Rendering Fix (Milestone B1)

- **Root Cause in V6.2:** `MapSettings.appleNativeTrafficFallback` defaulted to `true`. Whenever a driving route lacked structured per-segment traffic feeds (e.g., Czechia without a TomTom key), `NavigationScreen` and `RouteFlow` selected `.selectedTrafficCorridor`, which instantiated `HollowRouteCorridorRenderer` — stroking two thin outer blue rails (`13.0 pt`) and punching out the inner `7.8 pt` center with `.clear`. On a physical iPhone 14 this appeared as two thin parallel blue lines with a dark/empty center.
- **V6.3 Fix:**
  - Active and planned driving routes now default to **solid Apple-Maps-style blue (`#007AFF`, `8.5 pt` fill inside `13.0 pt` dark blue casing)**.
  - `appleNativeTrafficFallback` now defaults to `false`, with an automatic upgrade migration (`map.traffic.appleFallback.v63Migrated`) so existing V6.2 installations that never explicitly opted in switch cleanly to solid blue, while preserving any explicit user toggle (`map.traffic.appleFallback.userConfigured`).
  - Replaced `HollowRouteCorridorRenderer` with `TranslucentTrafficCorridorRenderer`: when the user manually enables `appleNativeTrafficFallback`, the route renders a continuous semi-translucent blue fill (`#007AFF` at 64% opacity) inside the outer casing — never a hollow two-rail gap.
  - Structured per-segment traffic (`orange` / `red` / `dark red` / `closed`) continues to recolor the full `8.5 pt` inner width independently of surrounding-road traffic, and `.traveled` gray continues to cover traveled portions cleanly. Walking remains continuous solid cyan (`#0EA5E9`).

## 2. Smooth Navigation Recenter (Milestone B2)

- **Root Cause in V6.2:** Tapping Recenter flipped `camera` straight to `.following`, firing `map.setCamera(..., animated: true)` while incoming ~1 Hz GPS ticks and gradual `lastDistance` interpolation immediately interrupted the in-flight animation with competing `setCamera` calls.
- **V6.3 Fix:**
  - Unified `MapCameraState` (`following`, `freeExploration`, `recentering`, `routeOverview`, `maneuverPreview`).
  - `NavigationCameraController` runs a **single 380 ms ease-in-out animation** on recenter (`performSingleRecenter`), snapping directly to `targetDistance`, coalescing all incoming GPS updates into `pendingFollowFrame` while `.recentering`, ignoring duplicate taps (no animation queue), allowing immediate interruption by manual pan/pinch/rotate (`interruptForManualGesture`), and skipping redundant micro-updates (`< 0.8 m`, `< 1.0°`, `< 5 m` distance) during steady `.following`.

## 3. Compass & Per-Mode Map Orientation (Milestone B3)

- Added always-visible Apple-Maps-inspired circular **`CompassControlButton`** in both `MapControls` (browse) and `NavigationScreen` (active navigation).
- Per-mode persisted defaults in `MapSettings`: Browse = `North Up`, Walking = `North Up`, Driving = `Course Up`, Cycling = `Course Up`, Free Drive = `Course Up`.
- Single tap aligns to North if manually rotated (`> 6°` in North Up), otherwise toggles `North Up ↔ Heading Up` (Browse/Walking) or `Course Up ↔ North Up` (Driving/Cycling/Free Drive).
- Recenter, 2D/3D pitch toggle, and returning from Maneuver Preview never overwrite orientation.
