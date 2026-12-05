# V7 Visual QA Report

## Status

No screenshot-driven visual verification has been executed in this workspace. This Windows environment has no iOS simulator or Xcode, and the Fast IPA workflow compiles and packages the app but does not export screenshots. The report therefore records the implemented visual surfaces, the review checklist and the unverified states. It does not claim a completed Premium UI/UX 3.0 review.

## Implemented surfaces

### Radar

- Orange fixed-camera, red traffic-light, purple average-section start/end and mixed-camera markers.
- Stable native MapKit annotations with clustering at lower zoom.
- Compact radar status pill that does not move the maneuver HUD.
- Compact camera warning card below the maneuver instruction.
- Average-speed HUD with observed average, limit, remaining distance, progress and partial/confidence state.
- Detail sheet with mapped limit, direction, evidence, source object and data timestamp.
- Unknown limits and directions are written as unknown.

### Radar settings

- Separate radar map layer, driving warnings, camera categories and warning audio.
- Explicit OpenStreetMap consent flow.
- Local “Preview warning tone” action, labelled as preview only.
- Diagnostics with counts, policy, source, cache and delivery outcomes.
- Attribution link to OpenStreetMap.

### Transit

- Stop markers with mode glyphs and clustering.
- Stop detail sheet with favorite action, line badge, destination, mode, platform, scheduled/predicted time, delay, cancellation and live/scheduled distinction.
- Loading, empty and unavailable departure states.
- Transit layer status pill.
- Layer toggle in both the floating layers panel and settings.

## Review checklist for the next rendered pass

### Main map

- [ ] Map remains visually dominant at compact, middle and expanded panel heights.
- [ ] Radar and transit markers do not collide with search pins, saved pins or route markers.
- [ ] Clusters are understandable and tapping a cluster reveals members.
- [ ] Radar/transit status pills do not stack into a wall of controls.
- [ ] Apple Maps attribution and OSM/Transitous attribution remain visible.

### Radar warnings

- [ ] Warning card never covers the primary maneuver instruction.
- [ ] Unrelated floating controls do not shift when a warning appears.
- [ ] Unknown limit remains visibly unknown.
- [ ] Average HUD hides cleanly when the section is left or confidence is lost.
- [ ] Light/dark/satellite contrast passes.
- [ ] Dynamic Type XXXL does not truncate the camera category or distance.

### Transit

- [ ] Line badge text remains readable at long line names.
- [ ] Delay and cancellation use text/symbol as well as colour.
- [ ] Departure rows remain scannable at accessibility text sizes.
- [ ] Scheduled versus live is obvious without implying missing realtime means on time.
- [ ] Favorite state is announced by VoiceOver.
- [ ] Platform information is not presented as guaranteed.

### Sheets and controls

- [ ] One sheet is visible at a time; radar detail, transit detail and settings do not race.
- [ ] Dismissal returns to the same map viewport and selection.
- [ ] Touch targets are at least 44 pt.
- [ ] Reduce Motion disables non-essential marker/camera animation.
- [ ] Czech and English strings are complete and natural.

## Known visual risks

- The radar status pill and transit status pill can both appear; the combined height has not been rendered.
- Radar marker clustering uses native MapKit; cluster spacing at 0.05° and 0.2° spans is untested.
- Departure line badges depend on provider colours; very light provider colours may need an automatic contrast fallback.
- The transit layer is not rendered in the active navigation screen.
- The full Premium UI/UX 3.0 redesign of search, place detail, planner, itinerary, parking, settings and diagnostics is not complete.

## Evidence available

- Source and tests only.
- Fast IPA compile/package evidence for build 46: run 47453014313.
- Full Verification executed Debug unit and UI tests: 423 passed and 41 failed in the first complete run; 8 UI tests failed. Screenshots were not requested, so no screenshot artifact exists.
- No current screenshots, no simulator captures, no physical-device captures.

## Next action

Run the app on an iPhone 14 simulator and device, capture the states listed above in light and dark appearance, then correct and repeat. Do not mark visual verification complete until those captures exist.
