# Maneuver preview

Swipe horizontally across the guidance row, or use its VoiceOver adjustable action. Advancing shows the selected upcoming step, its position in the sequence and distance measured along the active route. The previous direction returns to the current step at the start of the sequence. **Back to navigation** restores the live camera. The gesture tracks the finger locally. The card transitions horizontally in about 260 ms with Reduce Motion respected. The camera retargets the latest selected maneuver without a queued sequence of camera commands.

## Timing and safety

- Driving uses 30 seconds from the last preview interaction while moving. Cycling uses 45 seconds while moving. Walking has no inactivity deadline.
- Gesture start and end reset the monotonic deadline, including an attempt at the end of the sequence. An active gesture suspends ordinary expiry. The deadline task is keyed by the current deadline and cancels when it changes.
- A safety return takes precedence when reliable, forward route progress confirms approach to the actual live maneuver. Lead distance uses speed, mode, maneuver complexity and fix accuracy. A stationary vehicle near a junction can still browse previews. Recalculation invalidates the preview immediately.
- The diagnostics log records inactivity, imminent maneuver, recalculation, invalid selection and manual return as separate reasons. These events carry no coordinates or route identifiers.

Roundabout text, live and following icons, preview, route maneuver list and spoken guidance use the resolved maneuver. A known exit is inside the ring. An unavailable exit number leaves it blank. A missing geometry angle leaves the exit arm off the ring.

See [V6.3.1 implementation and device checks](V6_3_1_GOOGLE_NAVIGATION_POLISH.md).
