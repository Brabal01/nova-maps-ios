# V7 Visual QA Report

## Status

Pass 1 recovered 51 named iPhone simulator PNGs from `NovaMapsTests.xcresult` in the [baseline diagnostics archive](https://github.com/Brabal01/nova-maps-ios/actions/runs/47443889943/artifacts/15900369491), tested SHA `cdbae6dd32e73d2938c5a82f626322bed761cc7e`. The workflow never reached the dedicated export step. The images came from result-bundle attachment payloads and retain their original bytes. Eighteen were inspected in three contact sheets. They are baseline frames, including labeled Debug fixtures and warning captures taken by a failed UI test. They do not prove a warning was present.

Pass 2 inspected 42 current images from the build 47 iPhone 14 suite at `54f0e3cf87a6cfda454863433881b3aa1132cf4c`, plus six matched baseline/current pairs. The workflow exported 58 distinct standard frames and two frames for each alternate device. The Free Drive capture from the failed ordinary entry test shows its consent dialog. The separately passing labeled simulation has genuine rendered fixed-camera and partial average-speed displays. [Simulator screenshot archive](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881/artifacts/15933019891)

| Baseline observation | Implemented correction | Review status |
|---|---|---|
| Saved and Free Drive labels truncate in both appearances. Map chrome uses separate floating controls. | Stacked icon/label dock with an accessibility-size layout and one enclosed map control rail. | Both appearances show the full dock labels. The Czech large-type test passed 44 pt dimensions and hit testing on four controls. |
| Map colors bleed through keyboard search, result panels, place detail and planner cards. | Solid adaptive dock, sheets and task cards with glass limited on the map. | Main sheets are visually solid. The keyboard test still detects a native scroll accessibility frame extending behind the keyboard. Radar detail and the stop board also retained glass in build 47. Build 48 uses solid modal surfaces. |
| Light driving still uses a black maneuver card. Free Drive and guidance place separate speed, road and warning elements over the map. | Adaptive maneuver sheet, labeled preview ownership, direct destination action and warnings near the speed instruments. | Light maneuver, lane, roundabout and warning states rendered as intended. Dark guidance was captured before the first reliable simulated position. Free Drive consent and maneuver preview need another pass. |
| Planner shows symbol-only mode choices and an ambiguous GO label. Transit journey detail is spread across the route preview. | Mode names where space permits, clear Start navigation, provider identity, and a transit journey timeline. | Driving and transit mode controls and Start navigation rendered with proper hierarchy. Fixture screenshots are labeled. |
| Settings and provider disclosures are spread across the first dashboard. | Dedicated navigation, audio, radar, traffic, transit, routing, search, data/privacy and diagnostics groups. | Light and dark Settings show the new section hierarchy. Dark stopped-trip recovery exposes the remaining destination and the explicit review action. |

The Debug layer journey passed through production map composition and native marker selection without guidance. Screens 61 and 62 show five radar fixture markers and a selected fixed camera. Screens 63–65 show the transit fixture stop, favorite, departure board and trip. The fixtures are labeled. Radar position, audio and live provider render on hardware remain open. Pass 3 is tied to the [build 48 rerun](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524047249).

The additional coverage showed the data-provider and traffic sections, saved places, the floating layer list, the compact search list with direct Directions, lane guidance, current and upcoming speed limits, and walking, cycling and transit guidance without a motor-speed instrument. One walking frame has a blank native basemap during tile loading. Its guidance surface still rendered. The labeled cycling and transit fixture route previews inherit fixture provider metadata. Their source labels are not evidence of production provider selection.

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
- [First candidate diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/47494904576/artifacts/15921979196) contain no screenshots because the test invocation failed before launch. The [build 47 screenshots](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881/artifacts/15933019891) include stopped-trip recovery and the Czech large-type dark dock. The ordinary Free Drive test did not reach its parked-car capture. Physical visual checks remain open.

## Next action

Run the app on an iPhone 14 simulator and device, capture the states listed above in light and dark appearance, then correct and repeat. Do not mark visual verification complete until those captures exist.
