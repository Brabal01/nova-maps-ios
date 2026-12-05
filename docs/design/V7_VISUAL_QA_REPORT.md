# V7 Visual QA Report

## Status

Pass 1 recovered 51 named iPhone simulator PNGs from `NovaMapsTests.xcresult` in the [baseline diagnostics archive](https://github.com/Brabal01/nova-maps-ios/actions/runs/47443889943/artifacts/15900369491), tested SHA `cdbae6dd32e73d2938c5a82f626322bed761cc7e`. The workflow never reached the dedicated export step. The images came from result-bundle attachment payloads and retain their original bytes. Eighteen were inspected in three contact sheets. They are baseline frames, including labeled Debug fixtures and warning captures taken by a failed UI test. They do not prove a warning was present.

| Baseline observation | Implemented correction | Review status |
|---|---|---|
| Saved and Free Drive labels truncate in both appearances. Map chrome uses separate floating controls. | Stacked icon/label dock with an accessibility-size layout and one enclosed map control rail. | Pass 2 pending. |
| Map colors bleed through keyboard search, result panels, place detail and planner cards. | Solid adaptive dock, sheets and task cards with glass limited on the map. | Pass 2 pending. |
| Light driving still uses a black maneuver card. Free Drive and guidance place separate speed, road and warning elements over the map. | Adaptive maneuver sheet, labeled preview ownership, direct destination action and warnings near the speed instruments. | Pass 2 pending. |
| Planner shows symbol-only mode choices and an ambiguous GO label. Transit journey detail is spread across the route preview. | Mode names where space permits, clear Start navigation, provider identity, and a transit journey timeline. | Pass 2 pending. |
| Settings and provider disclosures are spread across the first dashboard. | Dedicated navigation, audio, radar, traffic, transit, routing, search, data/privacy and diagnostics groups. | Pass 2 pending. |

The Debug layer journey exercises the production map and marker selection without guidance. It adds named radar map and detail, transit map, departure board, and trip-detail captures. An implementation checkpoint and a test fixture are distinct from simulator screenshot results. Pass 3 cross-screen review, accessibility execution and hardware acceptance remain pending.

## Source-level contrast check

The configured solid colors yield 7.37:1 for white primary-action text on deep teal, 6.86:1 for light-mode teal accents on white, and 10.63:1 for dark-mode mint accents on charcoal. These values refer to the unpressed tokens and their solid surfaces. Rendered contrast over map material, provider-supplied badge colors, VoiceOver operation and display accommodation still need runtime checks. [Contrast calculation](https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html)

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

- [Build 46 Fast IPA](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313) supplies compile and package evidence.
- The primary-device baseline had 423 passed, 32 unit failures and nine UI failures. Pass 1 uses the 51 named captures recovered from that result bundle.
- [First candidate diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/47494904576/artifacts/15921979196) contain no screenshots because the test invocation failed before launch. The [unfiltered rerun](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881) includes new capture points for parked car, stopped-trip recovery, and a Czech large-type dark dock. Physical visual checks remain open.

## Next action

Run the app on an iPhone 14 simulator and device, capture the states listed above in light and dark appearance, then correct and repeat. Do not mark visual verification complete until those captures exist.
