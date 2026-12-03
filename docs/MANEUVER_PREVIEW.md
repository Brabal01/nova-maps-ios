# Swipeable Navigation Instructions & Maneuver Preview (V6.3)

## Overview

`Sources/Navigation/ManeuverPreview.swift` (`ManeuverPreviewController` + `ManeuverPreviewAutoReturnPolicy`) and `NavigationScreen.swift` enable horizontal swipe browsing of upcoming maneuvers directly on the top navigation HUD across driving, walking, and cycling navigation.

## User Interaction

- **Swipe Left:** Steps forward to the next upcoming maneuver along the active route.
- **Swipe Right:** Steps back toward the live maneuver; swiping back to index 0 exits preview and resumes live camera following.
- **VoiceOver:** Full `.accessibilityAdjustableAction` support on the top HUD.
- **Visual Distinction:** Preview mode displays a clear `"Preview"` / `"Náhled"` badge, step index (`2 / 8`), accent border, along-route distance (`max(0, maneuver.offset - progress.offset)` — never straight-line), turn/roundabout icon (with exit number inside ring), road shield, signpost, available lane guidance, and a compact `"Back to navigation"` / `"Zpět k navigaci"` button.
- **Map Framing:** `NavigationCameraController` enters `.maneuverPreview` and animates smoothly (360 ms) to frame the maneuver junction (`approach → junction → departure`) with a compact `.maneuverPreview` marker, respecting North Up when active.

## State Safety & Smart Auto-Return

- Preview uses stable `(routeID, maneuver.id)` identifiers (never raw array indices).
- Live GPS, route progress, ETA, voice guidance, and rerouting continue completely uninterrupted underneath.
- **Smart Auto-Return (`ManeuverPreviewAutoReturnPolicy`):**
  - **Route Recalculation:** Immediately invalidates preview and restores live guidance.
  - **Driving:** Auto-returns after `15 s` inactivity while moving (`speed ≥ 1.5 m/s`; no timeout when stationary), OR when the real upcoming maneuver is `≤ 150 m` (with complexity bonus for roundabouts/exits) or `≤ 10 s` away.
  - **Walking:** No inactivity timeout; auto-returns at `~40 m` before the real upcoming maneuver.
  - **Cycling:** Adaptive distance (`75 m`) / time (`10 s`) threshold + `15 s` inactivity timeout while moving.
- Manual return via `"Back to navigation"`, Recenter button, or swiping back to index 0 transitions cleanly through `.recentering → .following` while preserving compass orientation and 2D/3D pitch.
