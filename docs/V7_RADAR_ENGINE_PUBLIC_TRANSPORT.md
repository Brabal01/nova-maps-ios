# Nova Maps V7 — Radar Engine 3.0, Public Transport Foundation and Premium UI/UX 3.0

## V7 Final checkpoint

Version `3.0.0`, build `48`, uses the existing `feature/v7-radar-engine-public-transport` branch at `70c385a552c7d14ba3636ce34570ceeea3917b50`. The Fast workflow compiled and validated the package. Its manifest states `UNVERIFIED — DEVICE TEST BUILD` and `NOT RUN` for automated tests. The unfiltered Full Verification job is separate and runs on the same commit. [Build 48 Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524047249)

| Candidate package | Value |
|---|---|
| Download | [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524038222/artifacts/15934072050) |
| Embedded binary | `NovaMaps-v3.0.0-SideStore.ipa` (5,638,477 bytes) |
| Artifact ZIP SHA-256 | `3ff80b8e1a67e0b9a3e389a2e9602beda6c9ed2dab5f25003b7255193f6a3758` |
| IPA SHA-256 | `ef4a8f2d917597ea92e9373a4a0894851b386bf30cbf299791945a3247ff438b` |

Both hashes were checked against the download, the GitHub digest and the manifest. The packaged resources include MIT, third-party notices and the new tone. Five sampled Debug fixture identifiers are absent from the SideStore executable. [Build 48 Fast diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/47524038222/artifacts/15934396284)

### Build 47 comparison checkpoint

Version `3.0.0`, build `47`, on `feature/v7-radar-engine-public-transport`. The candidate Fast IPA was compiled and validated at `a7862cce532afe63deeed625b6ef7ec730be666d`. Its status is `UNVERIFIED — DEVICE TEST BUILD` and its manifest marks automated tests `NOT RUN`. The [candidate targeted run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47494092475) and [unfiltered candidate run](https://github.com/Brabal01/nova-maps-ios/actions/runs/47517194881) are separate Xcode jobs with their own exact tested commits.

| Candidate package | Value |
|---|---|
| Download | [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47519727316/artifacts/15932238905) |
| Embedded binary | `NovaMaps-v3.0.0-SideStore.ipa` (5,638,369 bytes) |
| Artifact ZIP SHA-256 | `b0d45841f0e20c626124099e5263840f252e911e6d324beacbbf546ed17e842b` |
| IPA SHA-256 | `2efe8abb4910073daa08eea2811a2fa7c243a65eef99b8df82a0bb73fd3c18af` |

Both hashes were checked against the downloaded files. The archive digest matches GitHub's published digest and the IPA digest matches its manifest. The app bundle contains MIT, third-party notices and the new warning tone. The GPX test file is outside the distribution bundle. A binary string check found none of the four sampled V7 fixture identifiers. The package validator passed arm64, iOS 18 minimum deployment, both localizations and the entitlement checks. [Fast build diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/47519727316/artifacts/15932019723)

- [Baseline and regression dispositions](V7_REGRESSION_RESOLUTION_REPORT.md)
- [Provider terms, approved MIT scope and live transit prototype](V7_LICENSE_AND_TRANSIT_ELIGIBILITY.md)
- [Design primitives](design/NOVA_MAPS_DESIGN_SYSTEM.md), [screen inventory](design/SCREEN_REDESIGN_SPECIFICATION.md) and [visual QA](design/V7_VISUAL_QA_REPORT.md)
- [Open independent audit findings](audit/AUDIT_RESOLUTION_MATRIX.md)

### Physical iPhone 14 acceptance

All items require independent hardware execution.

1. Install through SideStore and LiveContainer. Upgrade from build 46, confirm iOS compatibility, reopen saved data and restore preferences.
2. With no route, open map layers, grant radar-map consent, inspect eligible cameras, and verify restricted, unavailable, stale, permission and wide-zoom states.
3. Use a lawful verified driving approach in guided and foreground Free Drive. Exercise tone-only, voice-only, muted output, busy maneuver speech, interruption, expired events, opposite carriageway and legitimate re-approach. Verify a credible average-speed entry, partial midsection and GPS loss.
4. Test walker and cyclist guidance, maneuver preview pinch/pan/recenter ownership and guidance return. Confirm lane and roundabout reading order and map attribution at notch and landscape.
5. Add, skip, remove and reorder while a valid itinerary is accepted. Force a failed replacement. Check cancellation, stationary Stay, explicit Continue, parking continuation and restoration after termination.
6. Open official online transit stops, departures, lines, journey filters and trip details in a covered region. Compare scheduled/realtime values and fallbacks with the data source. Verify truthful offline, stale and outside-coverage states.
7. Walk through matching light and dark journeys in Czech and English. Exercise large text, VoiceOver, Reduce Motion, contrast, safe area and one-handed reach.

Historical build 46 record follows.

## 1. Branch and version

| Item | Value |
|---|---|
| Branch | `feature/v7-radar-engine-public-transport` |
| Base | `f4e86ee3958b293c192e24c5c4c557a1cde10dc5` (latest remote V6.9 head) |
| Preserved work | Local V6.10 audit intake/design docs cherry-picked as `e40793d` |
| Final checkpoint commit | `0a42967681d9bbeafbd27090c6e7d40d142e7965` |
| Version | `3.0.0` |
| Build | `46` |
| Minimum iOS | 18.0 |
| Target device | iPhone 14 |
| Distribution | SideStore / LiveContainer |

## 2. Checkpoint status

### Checkpoint 1 — Radar Recovery

| Requirement | Status |
|---|---|
| Root-cause investigation | Complete; see [Radar Engine 3.0](RADAR_ENGINE_3_0.md) |
| Standalone OSM camera acquisition | Implemented and verified against real Olomouc data |
| Enforcement relation acquisition | Reconstructed; off-road and way devices supported |
| Independent map layer | Implemented for browsing, planning and driving |
| Camera details | Implemented with honest unknown values and OSM source link |
| Direction-safe alerts | Implemented; unknown direction is map-only |
| Free Drive delivery | Moved outside guided progress; pending event retry |
| Busy audio | Explicit acceptance; no premature consumption |
| Average-speed continuity | Preserved across equivalent graph replacement; GPS gaps honest |
| Prefetch policy | Topology-only |
| Radar diagnostics | Implemented |
| Fast IPA | [Run 47453014313](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313) succeeded |
| Final checkpoint IPA | [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014313/artifacts/15902997315) — `UNVERIFIED — DEVICE TEST BUILD` |

Final artifact: `NovaMaps-v3.0.0-SideStore.ipa`, 5,462,370 bytes, IPA SHA-256 `875202d029febf456348c3098c2913c0a81b0c2505bc05634593661f2e49d7cf`; artifact ZIP SHA-256 `1befae3414e1a4df7ea0d528eeffc7cca872968dddb685342c55c05276e2d36c`.

The first radar-recovery artifact is [run 47427606881 / artifact 15891611905](https://github.com/Brabal01/nova-maps-ios/actions/runs/47427606881/artifacts/15891611905). The latest build 46 adds the transit foundation, attribution and the tested camera fixes.

Radar build 46 compiled on `bbda9d2`; the final checkpoint compiled on `0a42967`. Targeted verification:
- `NovaMapsTests/V7RadarEngineTests` — 13 passed.
- `NovaMapsTests/V7TransitFoundationTests` — 5 passed.
- `NovaMapsTests/SpeedCameraTests` — 10 passed ([run 47453014411](https://github.com/Brabal01/nova-maps-ios/actions/runs/47453014411)).

### Checkpoint 2 — Public Transport Foundation

| Requirement | Status |
|---|---|
| Transitous/MOTIS capability verification | Complete; see [Public Transport Architecture](PUBLIC_TRANSPORT_ARCHITECTURE.md) |
| Stop layer | Implemented |
| Stop detail | Implemented |
| Departure board | Implemented, scheduled/realtime separated |
| Favorite stops | Implemented locally |
| Journey planner | Existing provider retained and moved to `/api/v6/plan` |
| Live vehicle positions | Not supported by the authorised stable endpoints; not fabricated |
| Basic transit guidance | Existing tracker retained |
| Mode filtering / accessibility filters | Not yet implemented |
| Line geometry on map | Not fabricated where the provider does not supply it |

### Checkpoint 3 — Premium UI/UX 3.0

Not complete. Radar and transit surfaces follow the existing native design system and accessibility rules. A full screenshot-driven redesign, remaining V6.10 audit repairs and final visual QA remain open. See [V7 Visual QA Report](design/V7_VISUAL_QA_REPORT.md).

## 3. Radar source evidence

A bounded public Overpass probe on 2026-12-04 around Olomouc (`49.55,17.20,49.64,17.32`) returned:

- 8 standalone `highway=speed_camera` nodes,
- 0 enforcement relations,
- direction tags absent, `both` and `260`,
- speed limits absent and `50`.

The old implementation requested enforcement relations only, so it returned none of these cameras. The new map layer requests standalone nodes first-class and displays mapped cameras independently of a route.

Debuggable fixture coordinates are allowed only in tests. No fabricated production camera coordinates were added.

## 4. Regional and legal limits

Only Czechia and Poland are enabled by the reviewed policy. Germany, France, Switzerland, Slovakia, Austria, Italy, Hungary, the United Kingdom and unknown regions remain disabled. The policy applies to acquisition, cache use, markers, warnings, audio and average-speed display. Mapped OSM data does not certify that equipment is active.

## 5. Verification summary

- App compile/package: Fast IPA run 47453014313 succeeded for build 46 at `0a42967`; artifact 15902997315.
- Targeted automated tests: V7 radar (13), V7 transit (5) and existing speed-camera (10) suites passed. Full unit run: 430 executed, 43 failures, 1 skipped; the failures are pre-existing legacy suites outside radar/transit (recovery, insertion, traffic rendering, localization-sensitive expectations and search fixtures). The one new speed-camera failure found in that run was repaired and the 10-test camera suite then passed.
- Full UI suite: executed as part of Full Verification; 8 UI tests failed. No screenshot artifact was requested in those runs.
- Screenshots: not available; no visual verification is claimed.
- Physical iPhone 14 driving/audio/permission checklist: pending.
- Radar real-data check: completed at source/parser level for Olomouc; production map display is compiled and production-composition tested, but not device-verified.

## 6. Next steps

1. Run Full Verification for the new radio/transit tests and fix any test-target compilation errors.
2. Install the radar IPA and verify markers, tap details, unknown direction, guided alerts and Free Drive alerts on iPhone 14.
3. Complete the Premium UI/UX 3.0 redesign and screenshot review.
4. Implement remaining V6.10 functional audit repairs.
5. Produce the final V7 build and verified/unverified evidence as appropriate.
