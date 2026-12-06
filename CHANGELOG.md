# Changelog

## 1.1.0 Apple Route Planning

- Added Apple route planning with waypoints, time controls, alternatives, maneuver previews and Apple-reported toll and highway flags.
- Added map-based point selection, route overlays, nearby fuel, food and parking, and itinerary saving, history, sharing and Apple Maps handoff.
- Preserved the iOS 18 deployment target and existing SideStore bundle identifier. Cycling route requests are enabled on iOS 26+.

## 1.0.0 Foundation

- Added the native map explorer, foreground position/heading/course following, map styles, traffic, elevation and 3D camera.
- Added local and coordinate search, autocomplete, nearby categories, place details, Look Around, point measurement, saved places and recent searches.
- Added Czech and English, system/light/dark/automatic night appearance, distance units, accessibility labels and haptics.
- Added simulator tests, iPhone test scenarios, separate SideStore/Full configurations and an arm64 IPA workflow.
- Verified eight unit tests, one UI smoke test, the unsigned Full build and the unsigned SideStore IPA in GitHub CI. Device checks remain open.
