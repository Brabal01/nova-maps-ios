# Project status

## V2 Apple Route Planning

Version 1.1.0 build 2 is developed on `feature/v2-route-planning`. `main` carries the verified V1 Foundation release. [Draft pull request #1](https://github.com/Brabal01/nova-maps-ios/pull/1)

The route planner supports Apple MapKit driving and walking, and cycling on iOS 26+ with regional coverage. It can build up to five intermediate stops, propagate planned times, select and render Apple alternatives, preview steps, find nearby fuel, food and parking, and share or reopen local itineraries. The provider interfaces keep MapKit objects out of the route models. Lane data types and a conditional maneuver presentation are prepared for a verified provider. Active in-app navigation, a lane data feed, Google Places and Transitous remain separate milestones.

Apple supplies per-leg route choices, durations, geometries and notices. The app combines the legs and computes estimated timetable entries in the device time zone. The alternative search branches on one leg and recomputes dates before requesting affected legs. Long routes have gaps between along-route POI samples. Only distance from the geometry is shown. Apple Maps handoff can carry supported waypoints on iOS 18.4+ and recalculates the itinerary. See [API capabilities](API_CAPABILITIES.md) for all provider boundaries.

The store persists user itinerary inputs, small history and preferences. Current-position references are symbolic. For Apple places, store a documented Place ID or choose a user-selected map pin. Geometry and route outputs stay in memory while the planner is open.

## Verified builds

GitHub Actions built commit [`0a169624f5a4a154e07be0544293c5cd060f027e`](https://github.com/Brabal01/nova-maps-ios/commit/0a169624f5a4a154e07be0544293c5cd060f027e) using Xcode 27.2. Nineteen unit tests passed on iOS 27.2 Simulator. Both UI smoke scenarios passed. The V1 explorer smoke test passed on its second attempt after a transient simulator launch failure. The V2 planner smoke test passed on its first attempt. The unsigned SideStore and Full builds both succeeded. [CI run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46720836092) · [Diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46720836092/artifacts/15526959167)

The downloaded `NovaMaps-v1.1.0-SideStore.ipa` has the expected single app payload, executable permissions, arm64 iPhoneOS Mach-O, minimum iOS 18.0, bundle ID `cz.novamaps.ios`, version 1.1.0 build 2, both localizations and the privacy manifest. It has no embedded signature or profile. SHA-256 matches the CI output `93c7bb596633c6ce95de3373d6a69d053a6f4321624273f0764627c4ed76a827`. [IPA artifact](https://github.com/Brabal01/nova-maps-ios/actions/runs/46720836092/artifacts/15526264252)

Under the existing Swift 5 build settings, Xcode 27.2 reports two Sendable conversion warnings for SwiftUI bindings in the mode and schedule pickers. Those views run on the main actor. Review the warnings when migrating the target to Swift 6.

## Device verification

Physical installation and GPS, dynamic route selection, Apple live coverage, Share Sheet, native handoff and VoiceOver still need an iPhone. The V1 hardware confirmation is also pending. Use [TESTING.md](../TESTING.md) to record device results and [BUILD.md](../BUILD.md) for the install path.

The automated V1 baseline on `main` used Xcode 27.2 and passed eight unit tests, one UI smoke test and both unsigned device builds. [V1 GitHub Actions run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46713588149)
