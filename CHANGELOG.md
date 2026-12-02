# Changelog

## 2.0.0 build 9 — Nova Maps 2.0 Complete Visual & UX Overhaul (`feature/v5-ui-ux-overhaul`)

- Complete ground-up UI/UX reconstruction blending iOS 26 Liquid Glass, Google Maps usability, and Nova Maps visual identity while keeping MapKit and zero-entitlement SideStore/LiveContainer compatibility.
- Full-bleed edge-to-edge MapKit canvas with dynamic `layoutMargins` keeping Apple Maps attribution cleanly visible, plus real `showPOIs` and `mutedMap` layer settings.
- Hybrid Explorer home screen: floating Liquid Glass top category strip, sleek right-side glass map controls, inline floating `FloatingLayersPanel` with visual Standard/Satellite/Hybrid preview cards, and floating Liquid Glass bottom search dock with modern quick-action tiles.
- Rebuilt `SavedPlacesSheet` (`SavedPlacesView.swift`) with Home/Work shortcut cards, live search, filter pills, sorting, async `MKMapSnapshotter` map thumbnails, direct Directions buttons, and List/Map view toggle.
- Rebuilt `PlaceDetailView` with hero category/distance badges, Apple Maps–style action bar, full-bleed Look Around card with floating overlay pill, and grouped information card with copy feedback.
- Rebuilt Route Planner & Preview with connected waypoint rail, synchronized horizontal Liquid Glass route carousel, interactive clickable ETA callout bubbles directly on MapKit polylines (`RouteBubbleAnnotationView`), blue active vs. gray alternative strokes, and persistent green gradient `GO` button.
- Rebuilt Adaptive Navigation Screen honoring dynamic safe area insets (classic notch and Dynamic Island alike): compact dark top HUD with dynamic lane guidance & `"Then …"` strip, pure circular European speed limit sign + glass speedometer at bottom-left, floating circular Liquid Glass controls on right, current street name pill, and 1-row telemetry bar expanding into an action drawer with accidental-tap-protected `End navigation`.
- Rebuilt `SettingsView` as a modern Nova Dashboard with hero header, visual 4-mode Appearance cards, live value badges, and visual `LayersView`.
- Reconstructed routing architecture with multi-provider orchestration (`CompositeRoutingProvider`): Apple MapKit default for driving/walking with automatic Valhalla and OSRM fallback, Valhalla default for cycling across iOS 18+, and Transitous (MOTIS) for public transit (bus, tram, metro, rail, ferry).
- Added `RouteValidator` and `PolylineCodec` (precision 5/6/7) with structured maneuver kinds, roundabout exit counts, signposts, road refs, and OSRM lane guidance.
- Fixed directed map matching (removed symmetric 180° bug), added continuity hysteresis, match confidence, per-segment cumulative duration for non-linear smoothed ETA, controlled backward re-anchor, explicit `OffRouteState` machine, 4-stage adaptive voice cues (highway/urban/cycling/walking), heading-aware rerouting, `TransitNavigationTracker`, and `NavigationActivityState`.
- Added deterministic unit tests (`RoutingArchitectureTests`, `NavigationEngineV5Tests`) and 6-city GPS replay tests (`CityReplayScenariosTests`: Olomouc, Valašské Meziříčí, Brno, Prague, Vienna, London).

## 1.3.1 build 8

- Anchor Apple maneuver instructions to either boundary of the ordered step shape, using local angle evidence and conservative route progress.
- Correct guidance icons, prevent unsupported roundabout graphics and share display and voice maneuver state.
- Format distances, speed and time for guidance and planning with consistent localized rounding.
- Normalize a redundant decimal zero on an explicit Czech roundabout exit ordinal for display and speech.
- Add voluntary local navigation diagnostics and an opt-in Apple routing smoke test.

## 1.3.0 build 6 checkpoint

- Added optional independent OpenStreetMap road coverage for guided driving and Free Drive, with bounded local caching.
- Added posted speed limits, overspeed warnings, short Free Drive limit previews and current road context.
- Added opt-in mapped camera approaches in supported Free Drive locations and estimated average speed after observed zone entry.
- Added Czech and English settings, OSM attribution and Debug-only scenario coverage.

## 1.2.2 Map search and guidance rebuild

- Confirming a search lowers the sheet, stops location following, displays the resolved places and fits the map to the result distribution. A scoped refresh retains the old batch until a new response is available.
- Added category-colored icons, structured short addresses, selected pins, an adaptive edge-connected sheet and a compact area search control.
- Redesigned place actions, the route preview, instruction and speed displays, Free Drive and Settings. Existing route and guidance engines remain the live sources.
- Added the restaurant journey with Debug fixtures, a live Apple MapKit probe, an area refresh regression and light and dark simulator captures.

## 1.2.1 Map-first interface

- Added a compact standard explorer, task-specific panel heights, map-linked search results, a clearer place card and a dedicated measurement context.
- Separated route editing from route preview. Improved driving, walking, Free Drive and settings with shared adaptive colors, clear touch targets and platform materials.
- Fixed stale measurement state entering other modes, lost place framing after panel resize, absent standalone search markers and recovery cleanup on ending Free Drive or Debug simulation.
- Added fixture-backed simulator journeys and screenshot export. Recorded future V4 camera alerts in the roadmap.

## 1.2.0 Apple Navigation Engine

- Added active driving and walking guidance using V2 Apple routes, with bounded map matching, maneuver progress, GPS quality, measured speed and waypoint arrival.
- Added guided camera, rerouting, comparable faster-route offers, in-trip waypoint editing, a basic parking flow and foreground Free Drive.
- Added system voice controls, background Core Location setup, explicit session recovery and a Debug-only GPS fixture player.
- Preserved the iOS 18 minimum and existing SideStore bundle identifier. Hardware and live service behavior remain in the physical test plan.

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
