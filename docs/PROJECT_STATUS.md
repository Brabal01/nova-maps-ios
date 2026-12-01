# Project status

## V2 Apple Route Planning

Version 1.1.0 build 2 is developed on `feature/v2-route-planning`. `main` carries the verified V1 Foundation release. CI verification of the V2 branch is in progress.

The route planner supports Apple MapKit driving and walking, and cycling on iOS 26+ with regional coverage. It can build up to five intermediate stops, propagate planned times, select and render Apple alternatives, preview steps, find nearby fuel, food and parking, and share or reopen local itineraries. The provider interfaces keep MapKit objects out of the route models. Lane data types and a conditional maneuver presentation are prepared for a verified provider. Active in-app navigation, a lane data feed, Google Places and Transitous remain separate milestones.

Apple supplies per-leg route choices, durations, geometries and notices. The app combines the legs and computes estimated timetable entries in the device time zone. The alternative search branches on one leg and recomputes dates before requesting affected legs. Long routes have gaps between along-route POI samples. Only distance from the geometry is shown. Apple Maps handoff can carry supported waypoints on iOS 18.4+ and recalculates the itinerary. See [API capabilities](API_CAPABILITIES.md) for all provider boundaries.

The store persists user itinerary inputs, small history and preferences. Current-position references are symbolic. For Apple places, store a documented Place ID or choose a user-selected map pin. Geometry and route outputs stay in memory while the planner is open.

## Device verification

Physical installation and GPS, dynamic route selection, Apple live coverage, Share Sheet, native handoff and VoiceOver still need an iPhone. The V1 hardware confirmation is also pending. Use [TESTING.md](../TESTING.md) to record device results and [BUILD.md](../BUILD.md) for the install path.

The automated V1 baseline on `main` used Xcode 27.2 and passed eight unit tests, one UI smoke test and both unsigned device builds. [V1 GitHub Actions run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46713588149)
