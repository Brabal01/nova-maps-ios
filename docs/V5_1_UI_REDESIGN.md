# V5.1 interface review

Base: feature/v5-ui-ux-overhaul at 3e4b59d3263aa1f24b5a2c98f27a9f349f2e47cd. Implementation branch: feature/v5-1-pure-ui-redesign. Target version: 1.3.2 (9).

## Baseline

[Run 46907678557](https://github.com/Brabal01/nova-maps-ios/actions/runs/46907678557) built the device IPA. The main simulator UI suite passed 17 tests. The multi-device step stopped during the large profile. Two compact-profile images are in the screenshot artifact; the standard result bundle in diagnostics contains another 32 PNGs. Inspection showed unlabeled shortcuts at some widths, the full-width landscape dock, matching walking and driving instruction layouts and extensive unused space in some panels. Source inspection found that the explorer never consulted the state matrix when rendering its map controls.

## Screen changes

| Surface | Presentation and interaction |
| --- | --- |
| Browse and measurement | The map and its panel share the available viewport. Wide landscape uses a trailing pane. Shortcuts retain captions at narrow widths. Measurement suppresses explorer controls. |
| Search, keyboard and results | Panel height uses the keyboard-adjusted viewport including its header. The resize control shares the header. Categories scroll horizontally and results use separated two-line rows without a surrounding card. |
| Place details | Compact place title, prominent directions action, adjacent save/share actions, inline imagery when available. Secondary place information stays in the disclosure. |
| Planning and alternatives | Transport selection lives above the scroll region, including collapsed previews. Selected-route summary and start action precede comparison rows. Selection uses a leading marker and checkmark. |
| Motor guidance | Maneuver first, optional destination sign and recommended lane arrows below. Both orientation layouts reserve space for instructions and trip controls. Portrait can scroll oversized instructions. |
| Walking and cycling | Adaptive light/dark route instruction with mode, remaining maneuver distance and direction. Remaining trip metrics continue to come from the navigation session. |
| Transit planning and guidance | A line beside each pair of timed stops forms the itinerary timeline. The active leg distinguishes timetable information, live schedule and estimated position. Manual leg navigation can return from the last leg. |
| Free Drive and road notices | Shared road and camera controls use one row in the map viewport. The free-drive bar retains End, heading, road notices and options. Empty road context no longer creates an attribution-only card. |
| Layers and settings | Adaptive grid of selectable map styles, native grouped settings and compact section spacing. Existing stored settings and native sheets remain the source of truth. |

## Validation and outstanding work

Review screenshots from the candidate SHA before declaring visual acceptance. Compare at the same device, locale, font size and fixture. Verify that the keyboard leaves the last result reachable, a compact route still offers all four modes, attribution remains visible and the instruction/footer never cover the arrow. Exercise increased contrast, Reduce Motion, accessibility text sizes, VoiceOver and long Czech names. Confirm sign shapes in regions beyond the existing implementation. The UI can display only provider-backed attributes.

The four redesign UI tests cover keyboard bounds and repeated dismissal, map style and foreground restoration, the pinned mode selector with cycling/transit guidance, and structured lane/roundabout/sign output. Synthetic itineraries require Debug test arguments. No V5.1 runtime result has been recorded at the time of this source change.

No device crash report was available. Diagnostics now safely format non-finite numeric telemetry. This is a defensive correction, not a diagnosis of the reported crash. No routing, location, map matching, ETA or network code was changed.
