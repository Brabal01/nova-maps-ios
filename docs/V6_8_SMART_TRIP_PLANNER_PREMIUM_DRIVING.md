# V6.8 - Maneuver Preview Recovery, Smart Trip Planner & Premium Driving

Status: **Checkpoints 0-4 implemented. Build 42 compiled/packaged as `UNVERIFIED - DEVICE TEST BUILD`. Automated XCTest/UI tests and physical iPhone 14 acceptance remain unexecuted.**

## 1. Verified baseline

- Repository: `https://github.com/Brabal01/nova-maps-ios`
- Baseline branch: `feature/v6-7-advanced-lane-guidance`
- Baseline commit: `8496eae72362dad940e157da852413824bfe200d`
  (`docs(v6.7): record build 37 artifact digest and final handoff`)
- Working tree at baseline: clean. Local and remote V6.7 HEAD matched before branching.
- Development branch: `feature/v6-8-smart-trip-planner-premium-driving`, created from `8496eae`.
- Application version: `1.9.0`, build `37` (`project.yml`: `MARKETING_VERSION 1.9.0`,
  `CURRENT_PROJECT_VERSION 37`).
- Target version: `2.0.0`. First planned build: `38`. Final planned build: `39`.
- Distribution: SideStore / LiveContainer, arm64, minimum iOS 18, Apple MapKit basemap.
- Latest V6.7 compiled commit: `5ce08f1`. Latest V6.7 Fast IPA:
  [run 47323615169](https://github.com/Brabal01/nova-maps-ios/actions/runs/47323615169),
  `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.
- No local Xcode on the Windows host. Compilation and XCTest execution must go through GitHub
  Actions. Do not treat compilation as runtime acceptance.

## 2. Physical-device feedback (highest priority)

The owner reports two related defects in Maneuver Preview after release of build 37:

1. **Manual camera control is lost.** After swiping to a future maneuver, pinch-zoom, pan and
   rotation are reported as "buggy"; the map appears to fight the gesture and returns to the
   automatically selected preview framing after release.
2. **Preview transitions are sometimes slow.** The instruction and the map can take noticeably
   long to reflect a new selection, especially when swiping quickly.

Build 37 is otherwise reported as excellent and must be preserved.

## 3. Confirmed source-level root causes (not yet runtime-verified)

The following is confirmed by reading the exact production path at `8496eae`. Runtime verification
on a device remains pending because no local Xcode/simulator is available.

### RC-1 - Gesture end unconditionally returns the camera to automatic preview

`Sources/Design/NavigationScreen.swift`:

```swift
private func gesture(_ active: Bool) {
    guard camera != .routeOverview else { return }
    recentre?.cancel()
    if maneuverPreview.isPreviewing {
        maneuverPreview.setInteracting(active)
        camera = active ? .freeExploration : .maneuverPreview
        return
    }
    ...
}
```

On `UIGestureRecognizer` end, `MapCanvas.handleNavigationGesture` calls
`onNavigationGesture(false)`. That sets `camera = .maneuverPreview` immediately. The next
`NavigationCameraController.update(on:frame:)` sees `cameraState == .maneuverPreview` and
`lastPreviewManeuverID == nil` (cleared by `interruptForManualGesture()`), so it re-applies
`applyManeuverPreview(...)`. The user's manual zoom/pan/rotation is therefore overwritten.

This explains both the "fight" during release and the return to the default preview scale.

### RC-2 - Preview selection owns camera mode

`ManeuverPreviewState` stores only the selected maneuver and interaction flag. Camera ownership is
encoded separately in `NavigationScreen.camera` and in `NavigationCameraController.state`. There is
no `maneuverPreviewManual` state, so selecting a maneuver and manually exploring the map cannot be
represented independently.

### RC-3 - Preview geometry is recomputed repeatedly during ordinary renders

`NavigationScreen.upcomingManeuvers` rebuilds the complete upcoming maneuver list on every body
evaluation, including `session.presentedManeuver` for every maneuver. `previewCameraTarget` then
recomputes approach/exit geometry and bearing for the selected maneuver. `activePreviewStep` is
evaluated by the top panel, the route marker builder and the instruction panel. The same work is
therefore repeated several times per GPS/UI frame, and the full sequence is rebuilt even though the
validated route has not changed.

### RC-4 - Camera transitions use one fixed animation

`NavigationCameraController.applyManeuverPreview` always uses a `0.36 s` `UIView.animate` camera
change. There is no nearby/far distinction, no explicit transition duration budget and no
generation identity on the preview request. Fast repeated swipes rely only on
`lastPreviewManeuverID` and `.beginFromCurrentState`.

These are hypotheses confirmed from code structure; threshold values and perceived latency must be
validated on the physical iPhone 14.

## 4. Existing architecture inventory

### Camera

- `MapCameraAuthority` (`browse`...`maneuverPreview`) and `MapCameraCoordinator` exist and rotate a
  generation token on every authority change. `NavigationScreen` does not currently use this
  coordinator for its preview camera; the navigation camera is a separate
  `NavigationCameraController` owned by `MapCanvas.Coordinator`.
- `MapCameraState`: `following`, `freeExploration`, `recentering`, `routeOverview`,
  `maneuverPreview`.
- `NavigationCameraFrame.cameraState` carries the mode into the controller.
- `MapCanvas.handleNavigationGesture` already tracks a `Set<ObjectIdentifier>` of active recognizers
  and only reports gesture completion when the last recognizer ends. This is correct and should be
  preserved.
- `ManeuverPreviewCameraTarget` carries maneuver identity, focus point, approach bearing and
  framing points.

### Maneuver preview

- `ManeuverPreviewController` is a pure `Equatable, Sendable` value type with swipe stepping,
  approach confirmation, auto-return policy and camera-target calculation.
- `ManeuverPreviewAutoReturnPolicy` already implements adaptive, speed/complexity-based imminent
  maneuver return, route invalidation, maneuver passage and 30 s driving inactivity.
- `ManeuverSwipe` reports interaction begin/end and commits a step only when the swipe is valid.
- `RouteOverlayManager` owns the preview marker; route overlays are not rebuilt by selection.

### Itinerary and route planning

- `RouteWaypoint` already has a stable `UUID`, optional `RouteReference`, coordinate, title, custom
  name and parking flag.
- `RouteDraft` currently stores `start`, `destination`, `[stops]`, `mode`, `preferences`,
  `schedule`; `maxStops = 5`; `moveStop` only reorders intermediates. `swapEndpoints()` exists.
- `RoutePlanningSession` owns draft, generation, calculation task, resolved waypoints, camera and
  state. It already has `moveStop`, `addAlongRoute`, `swapEndpoints`, `setSchedule`,
  `setPreferences` and `replaceDraft`.
- `RoutePlanningEngine` calculates pairwise legs sequentially, requests alternatives only on the
  longest/pivot leg, supports depart/arrive schedules and validates every leg through
  `RouteValidator`.
- `RouteLibrary` persists `RouteRecord` / `RouteItinerary` in a versioned, backed-up store
  (schema v2), with legacy v1 migration, quarantine and write protection. `RouteItinerary` stores
  waypoint references and custom names only.
- `RoutePlannerPanel`, `RouteWaypointEditor` and `RouteFlow` form the existing map-first planner.
  Intermediate stops already have long-press drag-and-drop and up/down accessibility actions.

### Active navigation

- `NavigationSession` already has `remainingTargets`, `addStop(before:)`, `skipWaypoint`,
  `replanFromHere`, `continueFromWaypoint`, `chooseParking`, `restore`, `dismissRecovery`, corridor
  search and recovery persistence.
- `NavigationStopEditor` already provides along-route search, favorites, parking results and an
  insertion index.
- `NavigationRecovery` persists remaining waypoints, mode and preferences for restoration.
- `NavigationSession.canModify` restricts editing while driving above ~1.2 m/s unless paused or
  stopped at a waypoint.
- Atomic replacement, stale-response protection and route generations already exist in the
  navigation session.

### Existing gaps relevant to V6.8

- No all-waypoint reorder (origin/destination cannot move).
- No visit duration, time window, locked position or notes in the itinerary model.
- No optimizer, matrix client, optimization comparison or saved-trip metadata beyond name/dates.
- No trip preview/summary.
- No three presentation modes.
- No parked-car record.
- No motorway assistant surface.
- Opening hours exist only as display parsing for place details (`ParsedOpeningHours`), not as a
  schedule constraint engine.

## 5. Provider capability probes (executed 2026-12-04)

The configured public Valhalla deployment is `https://valhalla1.openstreetmap.de/route`. Live
authorized probes were executed from this host.

| Capability | Result | Evidence |
| --- | --- | --- |
| Valhalla `/route` | Available | Existing production path, V6.7 |
| Valhalla `/sources_to_targets` | **Available** | HTTP 200, 8x8 matrix returned |
| Directed asymmetry | **Observed** | 0->1 = 500 s, 1->0 = 250 s for the same pair |
| Valhalla `/optimized_route` | **Available** | HTTP 200, trip with 3 locations |
| Valhalla `date_time` | Accepted | HTTP 200, `has_time_restrictions: false` |
| Valhalla time-dependent traffic | **Not provided** | Response has no traffic prediction; static estimate |
| OSRM `/table` | Available | HTTP 200, asymmetric durations |
| OSRM `/trip` | Responds, requires closer validation | HTTP 200; permutation fields need correct decoding before use |

Confirmed limitations:

- The public Valhalla deployment is a routing service, not a live-traffic predictor. Future
  departure estimates are static unless a provider explicitly returns time-dependent data.
- Matrix/optimized-route availability and limits are deployment-dependent; no universal limit is
  claimed. Upstream Valhalla documents a default matrix limit (50 locations) but this specific
  deployment's limit was not exhaustively probed.
- Apple `MKDirections` has no public matrix/optimization endpoint. Using Valhalla/OSRM matrix data
  alongside an Apple final route is a mixed-provider operation and must be explicit.

## 6. Planned checkpoints

1. **Checkpoint 0 - Maneuver Preview Recovery.** Camera ownership separation, manual zoom/pan/
   rotate persistence, preview recenter, snapshot/index cache, bounded camera-target precompute,
   latest-selection cancellation, transition strategy, regression tests.
2. **Checkpoint 1 - Smart Trip Planner Foundation.** Canonical itinerary extension, all-waypoint
   drag reorder, locks, visit durations, time windows, departure planning, optimization with
   comparison, saved/favorite/duplicate/round trips, undo, migration, tests. Build 38 Fast IPA.
3. **Checkpoint 2 - Active Navigation Experience.** Remaining-itinerary overview, map place
   selection, next/best insertion, destination replacement, search along route, detours,
   intermediate arrival, draft recovery.
4. **Checkpoint 3 - Premium Driving.** Parking assistant 2.0, parked car, Free Drive 3.0, motorway
   assistant, Smart Alternatives 2.0, trip preview/summary.
5. **Checkpoint 4 - Nova Maps 2.0.** UI consistency, display modes, panel/camera polish,
   performance, safety, regression verification, final documentation. Build 39 Fast IPA.

## 7. Grill Me decisions

Round 1 is approved. These decisions are closed and must not be re-opened without new evidence.

1. **Preview zoom retention.** After a manual preview adjustment, swiping to another maneuver
   preserves the user's zoom factor, recenters on the new junction, resets orientation to the
   approach direction (respecting North Up / Heading Up / Course Up preference), and preserves the
   existing 2D/3D pitch preference. Zoom is adjusted only when the junction would otherwise be
   unreadable. Manual camera ownership survives GPS, SwiftUI, traffic, lane and signboard updates,
   and gesture completion. It ends on a new maneuver selection, explicit preview recenter, return
   to navigation, genuine safety auto-return, route replacement or invalid preview.
2. **Preview actions.** Two distinct contextual actions: `Vycentrovat pokyn` (center selected
   maneuver, stay in preview) and `Zpět k navigaci` (return to live guidance). Both live in the
   existing preview interface without increasing HUD height. The compass keeps its orientation
   role. The floating location arrow explicitly means return to live navigation while previewing.
3. **Itinerary size.** Ten positions: origin, up to eight intermediate stops, destination. Maximum
   10x10 directed matrix. Exact Held-Karp-style search only for fixed endpoints and ordinary static
   travel times. Time windows, opening hours, waiting times, unlocked endpoints and time-dependent
   costs require a constraint-aware or bounded search. Exact and heuristic results are labelled
   distinctly. Provider matrix limits are enforced and explained. The model must remain extensible.
4. **Optimization with Apple/Automatic.** Explicit, optional, revocable consent to use a Valhalla
   matrix for a candidate order. Only permitted waypoint coordinates are transmitted. Apple route
   geometry, maneuver text, route identifiers and restricted Apple-derived content are never sent.
   The final ordered route is calculated and validated with the selected routing provider. Matrix
   savings are never presented as confirmed Apple route savings. Declining consent does not block
   ordinary planning.
5. **Time windows.** Soft preferences by default, with an explicit per-stop hard toggle. Support
   arrive before, arrive after, arrive within an interval and preferred arrival. Soft conflicts
   warn. Hard conflicts prevent applying an infeasible order and identify the stop, constraint,
   estimated arrival and reason. Required stops are never silently dropped. Driving time, visit
   duration and waiting time are included.
6. **Opening hours.** Only already-authorized reliable hours for itinerary stops are used. No
   enrichment request is launched for every stop during optimization. `Prefer places that are open
   on arrival` is an optional soft preference. A per-stop hard requirement is allowed only when
   reliable hours exist. Unknown is neither open nor closed and creates no implicit constraint. An
   unverifiable hard requirement is explained and the itinerary is not marked feasible. Local time
   zones, overnight hours, multiple daily intervals, planned visit duration and verified exceptions
   are handled; unsupported holiday schedules remain unknown. Whole-visit validation is used when
   required.
7. **Arrive-by.** Computed from static estimated leg durations, planned visits, waiting time, hard
   time windows and the final deadline. Clearly labelled as an estimate without verified future
   congestion prediction. `date_time` acceptance and `has_time_restrictions` are not proof of
   traffic prediction. Local time zones, cross-border trips, DST and ambiguous/nonexistent local
   times are handled. No alarms or background actions without explicit request.
8. **Display modes.** One presentation mode: Minimal, Standard (default), Advanced. The mode defines
   a maximum information density; existing individual toggles remain authoritative within it and
   are never silently re-enabled. Safety warnings stay accessible in every mode. All modes share
   one navigation state and presentation architecture; there are not three screens or engines.
9. **Planner surface.** Extend the existing `RoutePlannerPanel` and `RouteWaypointEditor`. One
   authoritative ordered itinerary list with origin, intermediates and destination. Drag reorder
   of every waypoint during planning, stable identities, numbered map markers, locks, visit
   durations, time windows, additional stop actions, optimization preview, undo and expandable
   details. Single-destination planning stays simple. No route recalculation during drag; one
   recalculation after the accepted reorder. The previous valid route stays available until its
   replacement succeeds.
10. **Editing during navigation.** Compact quick actions (add as next stop, insert at best position,
    replace destination) are allowed during active navigation with confirmation, preserving the
    visible route, live guidance, completed stops and remaining required stops. Full drag reorder
    and detailed scheduling require the existing stopped/paused state. `canModify` is not removed
    globally; a separate quick-action capability is added. Nonessential interaction is minimized
    during imminent critical maneuvers. The reliable physical location is the routing origin. On
    failure or cancellation the active route and itinerary are preserved.
11. **Search along route.** Preserve and improve authorized corridor search for Valhalla/OSRM.
    Scopes: ahead along route, nearby, near next stop, near destination. Apple routes support
    nearby, next stop, destination and permitted native detour calculations only. Apple route
    geometry, sampled points and restricted metadata are never transmitted. Nearby search is never
    labelled as verified along-route search. Actual additional driving-time estimates are used for a
    bounded shortlist; accessibility and direction of travel are considered; opposite-carriageway
    service areas are not assumed accessible.
12. **History and sharing.** Trip history is opt-in and off by default, stored locally, with
    individual and bulk deletion. A temporary end-of-trip summary may be shown without permanent
    storage. No continuous precise location traces by default. Sharing includes public names,
    addresses, order and planned schedule; private labels, notes, unnecessary precise locations and
    restricted provider data are excluded by default. A sharing preview precedes the native share
    sheet, optional private details require explicit inclusion, and no mandatory third-party upload
    exists.

## 8. Checkpoint 0 implementation notes

Status: implemented locally; compile and runtime verification pending.

Checkpoint 0 local commit: `40af102` (implementation and tests). Documentation checkpoint follows.

### Camera ownership

- Added `MapCameraState.maneuverPreviewManual`. The selected maneuver, preview marker and
  instruction remain active while the camera belongs to the user.
- `NavigationScreen.gesture(_:)` now enters `.maneuverPreviewManual` on the first map gesture and
  deliberately leaves it unchanged when the last gesture ends. It no longer restores
  `.maneuverPreview` on gesture completion.
- `MapCanvas` now uses the pure `NavigationGestureOwnership` tracker. Manual ownership begins on the
  first recognizer and ends only when every simultaneous pan/pinch/rotation recognizer has finished
  or been cancelled.
- `NavigationCameraController` early-returns for `.maneuverPreviewManual` before any camera write.
  GPS, traffic, lane, signboard and ordinary SwiftUI updates cannot move the camera in that state.
- A delayed automatic frame from the gesture's starting generation is rejected by
  `manualPreviewGeneration`. A newer selection, pitch/orientation change or explicit recenter
  increments the preview generation and is accepted.
- Monotonic `maneuverPreviewGeneration` rejects stale preview requests. The latest selection wins.

### Preview scale retention

- `ManeuverPreviewScaleState` captures the user's zoom factor relative to the automatic preview
  distance and applies it to subsequent junction targets. The factor is clamped to 0.40x-2.50x and
  to a readable radius around the junction.
- A new maneuver selection recenters on the junction, resets orientation to the approach direction
  (respecting North Up), preserves the 2D/3D pitch preference and preserves the user's zoom factor.
- `Vycentrovat pokyn` (`previewRecenter`) restores the automatic preview framing for the same
  selected maneuver. It does not exit preview.
- `Zpět k navigaci` (`backToNavigationButton`) and the floating location arrow return to live
  guidance. The floating arrow's accessibility label changes to `Back to navigation` while
  previewing.
- The compass keeps its orientation role and does not act as a preview recenter. During automatic
  preview it reapplies the requested orientation; during manual preview it leaves the camera alone.
- The 2D/3D control reapplies the preview camera with the preserved zoom when previewing.

### Transition strategy

- `ManeuverPreviewTransition.resolve` uses a 0.26 s eased transition for nearby maneuvers and an
  immediate reposition beyond 2,500 m. Reduce Motion always repositions immediately.
- Transitions use `.beginFromCurrentState` and never queue stale animations.

### Snapshot index and latency

- Added `ManeuverPreviewIndex`: the resolved upcoming sequence is rebuilt only when the route,
  active leg/current maneuver, coarse offset (when no current maneuver exists) or road topology
  stamp changes. Ordinary GPS and SwiftUI body evaluations reuse it.
- Camera targets are computed from existing route geometry and held in a bounded 12-entry cache.
  The first four upcoming targets are precomputed; a swipe warms the selected maneuver and the next
  entries.
- The instruction card reads the selected snapshot by stable maneuver ID in O(1).
- Diagnostics bars now expose index rebuilds, target-cache hits/misses and the last rebuild time in
  the existing live diagnostics overlay.
- No routing provider, network request or route-overlay rebuild is involved in preview browsing.
  A regression test verifies that a preview-marker change preserves overlay identities.

### Tests added

- `Tests/V68ManeuverPreviewRecoveryTests.swift`: simultaneous and cancelled recognizers, manual
  ownership across unrelated frames, stale generation rejection, newer-generation selection,
  zoom-factor retention and clamping, walking bounds, transition policy, camera distance math,
  ten forward selections plus backward exit, route/passage invalidation, index rebuild identity,
  late lane/signboard enrichment, roundabout target framing, bounded target cache, overlay identity.
- `UITests/V68ManeuverPreviewUITests.swift`: production-path simulation journey that swipes to a
  future maneuver, pinches out, releases, asserts the span remains manual and stable, pans, asserts
  the instruction is unchanged, recenters without exiting preview, then selects the next maneuver
  and asserts an immediate update and return to automatic framing.
- Added the `--ui-test-preview-68` debug simulation fixture with four resolved maneuvers.

### Executed tests

- None. No local Xcode or Swift toolchain is available on the Windows host.

### Remaining verification

- Compile through `Fast IPA Build`.
- Run `NovaMapsTests/V68ManeuverPreviewRecoveryTests` and
  `NovaMapsUITests/V68ManeuverPreviewUITests` through manual `Full Verification`.
- Physical iPhone 14 journeys 1-15 from the acceptance checklist.

### Next implementation step

Checkpoint 1: canonical itinerary extension, all-waypoint reorder, locks, visit durations, time
windows, departure planning, optimization with comparison, saved trips and migration. The first
installable V6.8 Fast IPA remains build 38.

## 8a. Checkpoint 1 implementation notes

Status: implemented locally; compile and runtime verification pending. Version is `2.0.0` build
`38` candidate.

**Build 38 Fast IPA (verified compile/package):** [run 47336300516](https://github.com/Brabal01/nova-maps-ios/actions/runs/47336300516)
**succeeded** at `4d06fa2` (1m 36s). Artifact:
[NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47336300516/artifacts/15841004096),
`4,489,754` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. The artifact is
expected to contain `NovaMaps-v2.0.0-SideStore.ipa` and its manifest. Compilation is not runtime
acceptance.

### Canonical itinerary

- `RouteDraft` now supports 10 positions (origin + up to eight intermediate stops + destination),
  `moveWaypoint(id:to:)` for every position, `reorder(ids:)`, `reverseItinerary()`,
  `setAsOrigin`, `setAsDestination`, lock-aware moves, stable UUIDs and explicit endpoint-fixing
  flags. Moving the origin or destination reassigns roles from the resulting order.
- `RouteWaypoint` and `RouteItinerary.Waypoint` carry optional planned visit duration, time window,
  lock, notes, opening-hours preference, verified weekly hours and a public title. All new persisted
  fields are optional, so V6.7 route records decode unchanged without a destructive migration.
- `RouteRecord` adds optional favorite and notes fields. `RouteLibrary` supports favorite, private
  notes, duplicate-with-distinct-identity and share-safe public titles.

### Scheduling

- `ItineraryScheduler` computes forward and arrive-by schedules from provider leg durations,
  planned visits, waiting time and time windows. It handles overnight opening hours, whole-visit
  checks, unknown hours, local time zones and absolute DST transitions.
- `RoutePlanningEngine` applies visit durations to provider request timing and rewrites leg dates
  from the validated schedule. `RoutePlan.itinerarySchedule` exposes the result.
- Hard conflicts prevent applying an optimized order; soft conflicts remain warnings.
- Verified opening hours are captured from exact-identity OSM enrichment through
  `VerifiedPlaceHoursStore` and copied into saved trips. No per-stop enrichment request is launched
  by optimization, and unknown hours are never treated as open or closed.

### Optimization

- `TravelTimeMatrix` is directed and supports missing entries. `ValhallaMatrixProvider` uses
  `sources_to_targets` with costing options for avoid preferences; `OSRMMatrixProvider` uses the
  OSRM table endpoint and rejects active avoid preferences it cannot honor.
- `ItineraryOptimizer` uses Held-Karp exact search for fixed endpoints with ordinary static travel
  times, constraint-aware exhaustive search for hard windows/opening hours within the 8-free-stop
  bound, and bounded swap/reversal local search for unlocked endpoints or larger free sets. Exact,
  constraint-aware and heuristic methods are labelled distinctly.
- Apple routes require explicit, revocable consent before a Valhalla matrix is used. The candidate
  order is validated with the user's selected routing provider before any comparison is shown.
  Matrix savings are labelled as static estimates.
- The comparison sheet shows original and suggested order, full-route driving time and distance,
  visit/waiting time, final arrival, per-stop arrival times and conflicts. Apply, keep original and
  cancel are explicit.
- One matrix request and one full-route validation are used per optimization. Edits cancel the
  previous optimization task and stale results cannot overwrite a newer draft.

### Planner UI

- The existing map-first planner now has one authoritative ordered itinerary list. Every position
  is draggable, including origin and destination, with numbered map roles, lock state, planned visit,
  arrival window, conflict indicator, scheduled arrival, row actions, endpoint fixing, reverse and
  undo.
- `RouteWaypointDetailsView` edits visit duration, arrival window, hard/soft constraint, lock,
  opening-hours preference and private notes in one Save.
- The optimization control and comparison sheet live inside the existing planner. Single-
  destination planning remains unchanged.
- The previous accepted route remains on the map while a replacement is calculated; it is never
  offered as a new navigation start.

### Saved trips and sharing

- Saved trips support favorite, private notes, duplicate, rename, delete and share.
- Sharing uses a preview with an explicit private-details toggle. Default output contains public
  titles, order and planned schedule; notes, private labels, precise coordinates, route geometry and
  restricted provider metadata are excluded.

### Tests added

- `Tests/V68TripPlannerTests.swift`: origin/destination reordering, locks, reverse, 10-position cap,
  visit/waiting scheduling, soft/hard windows, overnight opening hours, unknown hours, arrive-by,
  DST, directed asymmetric optimization, locked-stop positions, no-improvement, missing matrix
  entries, hard-window feasibility, unlocked-endpoint heuristic, consent persistence, Valhalla body
  and decoding, OSRM URL/decoding, metadata round-trip and legacy decode, library favorite/notes/
  duplicate, and engine visit-duration integration.

### Executed tests

- None. No local Xcode or Swift toolchain is available on the Windows host.

### Remaining verification

- Compile through `Fast IPA Build` at build 38.
- Run `NovaMapsTests/V68TripPlannerTests`, `NovaMapsTests/V68ManeuverPreviewRecoveryTests`,
  `NovaMapsUITests/V68ManeuverPreviewUITests` and relevant existing planner suites through manual
  `Full Verification`.
- Physical iPhone 14 checklist items 1-26 and 45-49.

### Next implementation step

Checkpoint 2: remaining-itinerary overview during navigation, direct map-place selection, add as
next stop, best-position insertion, destination replacement, route-context search, detour ranking,
intermediate arrival/stay/continue, and draft recovery.

## 8b. Checkpoint 2 implementation notes

Status: implemented locally; build 39 compile verification pending.

### Remaining itinerary management

- `NavigationSession.completedTargets` and `skippedTargets` preserve completed and skipped history
  in memory. `remainingTargets` continues to be the authoritative future sequence.
- Remaining intermediate stops can be moved earlier/later, skipped or removed when the conservative
  `canModify` state is available. The reliable physical location remains the routing origin.
- The stop editor now shows completed, skipped and remaining stops with planned visit durations,
  and exposes reorder/skip actions. It can be opened while driving for inspection; detailed editing
  remains gated by the stopped/paused state.
- The drawer tile is now `Stops & itinerary` and opens the overview even while moving.

### Intermediate arrival and stay

- `stayAtWaypoint()` pauses location/voice/road services while preserving the itinerary and the
  arrived context. `continueAfterStay()` resumes and advances to the next leg without a manual
  replan. `continueFromWaypoint()` remains the immediate continuation path.
- The arrival card shows the arrived stop, planned visit, next destination, next-leg estimate and
  explicit `Continue driving`, `Stay at stop` and `Edit remaining stops` actions.
- Skipped stops are recorded separately from completed visits.

### Map place selection and quick insertion

- Tapping a native MapKit basemap POI during navigation now resolves `MKMapFeatureAnnotation`
  through `MKMapItemRequest`. A placeholder is shown immediately; richer metadata fills in without
  interrupting guidance.
- The compact action sheet offers `Add as next stop`, `Insert at best position`, `Set as new
  destination` and cancel. Destination replacement requires explicit confirmation and preserves
  remaining required stops where a valid route exists.
- Best insertion is direction-aware: the tapped place is located against the current route
  geometry and inserted before the next remaining stop. It is not ranked by straight-line distance
  to stops alone.
- Additional remaining driving time is estimated with the selected routing provider and all
  remaining stops; the sheet shows `Added time unavailable` rather than inventing a value.
- Quick insertion uses a separate `canQuickEdit` capability and does not globally remove
  `NavigationSession.canModify`. The active route remains visible and live guidance continues until
  the replacement route is validated.

### Tests and verification

- Added `V68InsertionPlannerTests` for direction-aware best insertion. Completed/skipped history
  and stay/continue state are implemented in the session; runtime verification is pending.
- Build 39 Fast IPA is the compile/package verification candidate. No XCTest or physical journey
  has been executed on this Windows host.

### Next implementation step

Checkpoint 3: parking assistant refinements, parked-car location, Free Drive 3.0, motorway
assistant, Smart Alternatives 2.0, trip preview and trip summary. Then Checkpoint 4 display modes,
UI polish, final build and documentation.

## 8c. Checkpoint 3/4 implementation notes

Status: implemented locally; build 40 compile verification pending.

### Parking, walking and parked car

- The existing parking assistant uses Apple/authorised place results and never claims live parking
  availability. Choosing parking can replace the destination with a distinct parking waypoint while
  preserving the original destination separately; the arrival screen can then plan a walk to the
  original destination.
- Added a local-only `ParkedCarStore` with optional notes and floor/section. The parked-car sheet
  supports save, update to current position, edit details, remove and walking navigation back to the
  car. It performs no background detection or tracking.

### Trip summary and optional history

- `NavigationSession` now accumulates observed route distance from reliable progress offsets and
  records a `TripSummary` at arrival or explicit end. It distinguishes completed and skipped stops
  and compares planned distance/arrival with observed values.
- Average speed is shown only when a reliable observed distance exists. Fuel, emissions and vehicle
  telemetry are never invented.
- Trip history is opt-in/off by default, local-only, capped at 50 records, and deletable
  individually or in bulk. A temporary summary can be viewed without saving it.
- The navigation drawer and arrival panel expose the summary; the navigation settings expose the
  opt-in toggle.

### Display modes

- Added Minimal, Standard (default) and Advanced presentation modes. The mode sets a ceiling; the
  existing individual toggles remain authoritative. Minimal removes the street pill, signboard and
  lane strip while retaining the primary maneuver, distance, ETA and enabled safety warnings.
  Standard and Advanced retain the full V6.7 contextual surfaces. Safety alerts stay available in
  every mode.
- The mode is stored as an optional setting so existing stored navigation settings decode unchanged.

### Honest limitations

- Free Drive already exposes verified speed, limits, cameras, average-speed sections, road objects
  and signboards from V6.5-V6.7. A new verified motorway-service-area dataset was not added, so the
  app does not invent service areas, prices, opening hours or live charging availability.
- Smart Alternatives retains the existing comparator/offer behavior and now shows the offered
  route's final arrival and its difference. It does not claim benefits for stops it cannot verify.
- Trip preview reuses the existing map-first route preview and Maneuver Preview 4.0 architecture.

### Build 39 Fast IPA (verified compile/package)

[run 47338495783](https://github.com/Brabal01/nova-maps-ios/actions/runs/47338495783) **succeeded**
at `f4ef6bb`. Artifact:
[NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47338495783/artifacts/15842966489),
`4,580,063` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`.

### Build 40 Fast IPA (verified compile/package, final candidate)

[run 47341079250](https://github.com/Brabal01/nova-maps-ios/actions/runs/47341079250) **succeeded**
at `e525993`. Artifact:
[NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47341079250/artifacts/15845261051),
`4,665,209` bytes, `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. Expected IPA
filename: `NovaMaps-v2.0.0-SideStore.ipa`. The SHA-256 digest is inside the artifact manifest; it was
not extracted on this Windows host. Compilation is not runtime acceptance.

### Next implementation step

Run targeted Full Verification and the physical iPhone 14 checklist. No further feature work is
required for the V6.8 acceptance checklist that can be completed without device evidence.

## 8d. Checkpoints 2-4 continuation (build 42)

Status: **implemented and compiled/packaged; runtime acceptance not executed.**

### Grill Me Round 2 decisions

1. Apple best-position insertion without matrix consent uses a permitted local route-position
   suggestion, validated by one real Apple route and labelled as not time-optimal.
2. Parking uses Apple POIs plus exact-identity Photon/OSM details; no fuzzy matching and no
   fabricated occupancy, prices or opening hours.
3. Motorway assistant uses verified signboards, exits, limits, restrictions and tolls, with
   user-initiated Apple+Photon service discovery. A dedicated Overpass service-area query is not
   added in this build.
4. One user-initiated matrix request per optimization/insertion action and at most three route
   validations; no background matrix polling.
5. Recovery restores the remaining itinerary, completed/skipped identities, provider, preferences,
   schedule and visit metadata. It never auto-resumes guidance.

### Active navigation and remaining itinerary

- `ActiveItinerarySchedule` projects arrival, waiting, planned visit, final arrival and
  soft/hard conflicts for every remaining stop from the accepted route and current reliable fix.
- Completed stops are stored separately from the remaining target array. They survive route
  replacement, insertion, skip, destination replacement and remaining-trip optimization, and are
  included in the end-of-trip summary.
- `NavigationRecovery` now persists completed and skipped waypoint identities, trip start,
  observed distance and stay metadata with backward-compatible optional fields. A one-waypoint
  remaining destination is recoverable (the previous reader rejected it).
- `NavigationStopEditor` shows the projected schedule, per-stop conflicts, final arrival, reorder,
  skip/remove, visit/constraint editing and a remaining-trip optimization comparison.
- `NavigationStopDetailsView` edits visit duration, arrival window, hard toggle, lock, opening-hours
  requirement and notes without recalculating route geometry.

### Map-place insertion and optimization

- `NavigationInsertionPlanner.bestMatrixInsertion` evaluates every eligible position from one
  directed matrix and never places the candidate after the destination. Missing entries reject the
  candidate rather than inventing a detour.
- `NavigationSession.bestInsertion` uses Valhalla/OSRM matrix data for Valhalla/OSRM/automatic
  routes and for Apple routes only with existing explicit consent. Without consent it falls back to
  a route-position suggestion validated by one actual route.
- `NavigationPlaceActionSheet` shows distance, next/best added-time estimates, verified opening
  status when available, and a single confirmation before committing. Dropped pins use the same
  sheet.
- `previewRemainingOptimization` performs one matrix request, one optimizer pass and one full-route
  validation. `applyRemainingOptimization` installs the validated route only when the current fix
  still connects; otherwise it safely requests a fresh replacement.

### Premium driving

- Parking suggestions combine Apple POIs and Photon/OSM results without fuzzy matching. Exact OSM
  tags provide fee, charge, maximum height, capacity, access, parking type and opening hours when
  mapped. The UI labels approximate walking distance and mapped capacity honestly.
- Choosing parking preserves the original destination and offers walking navigation after arrival.
  The parked-car marker is rendered during navigation, and the parked-car sheet supports save,
  update, notes, floor/section, remove and walking return.
- Free Drive exposes a direct Navigate transition into the ordinary planner without discarding
  camera orientation or warning settings.
- Advanced mode adds a compact motorway assistant using verified current/upcoming limits, tolls,
  restrictions and exit signposts. Service search is user-initiated and only available when
  detailed editing is safe.
- Trip summaries add planned visit time and planned-versus-observed arrival comparison. History
  remains opt-in, local-only and deletable.

### Recovery and drafts

- `NavigationRecoveryView` presents the saved mode, completed stops, remaining itinerary and
  skipped stops before Continue or Discard. Continue obtains a fresh reliable fix and recalculates.
- `RouteDraftSnapshot`/`RouteDraftRecoveryStore` preserve an unfinished planner draft separately
  from saved trips and active navigation. The planner offers Restore draft or Discard; starting
  navigation clears the draft.

### Verification

- Build 42 Fast IPA: [run 47350757509](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509)
  **succeeded** at `2872a1a` (compiled/packaged only).
- Artifact: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509/artifacts/15849478290),
  `4,906,149` bytes, ZIP digest
  `sha256:1298b71dfe9e29b211cb1a23d14a6ebb4879f8f1122e257d59ebec2b607eb846`.
- Expected IPA: `NovaMaps-v2.0.0-SideStore.ipa`; the IPA SHA-256 is recorded in the artifact
  manifest and run summary.
- Automated tests, Release Smoke, Full Verification and physical iPhone 14 acceptance remain
  unexecuted on this Windows host.

### Remaining limitations

- No dedicated Overpass `highway=services`/`rest_area` query; motorway service discovery uses the
  existing Apple+Photon search and is user-initiated.
- No live parking occupancy, prices or charging availability is claimed.
- Smart Alternatives still uses the existing comparator; per-leg alternative comparison is not
  expanded beyond the current offer surface.
- No guaranteed background execution under SideStore or LiveContainer.
- Physical camera, arrival, parking and recovery behavior must still be verified on the iPhone 14.

### Next step

Run the targeted Full Verification filters and the physical iPhone 14 checklist. Do not mark any
item passed without evidence. Recommended next milestone: V6.9 Background Navigation, Battery &
Stability.

## 8e. Final verification inputs

- Workflow: [Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/workflows/full-verification.yml)
  (`workflow_dispatch` only).
- Branch: `feature/v6-8-smart-trip-planner-premium-driving`.
- Implementation commit built by Fast IPA: `2872a1a` (`2.0.0` build `42`).
- Full run inputs: `run_unit_tests=true`, `run_ui_tests=true`, `run_release_smoke=true`,
  `test_filter` empty, `verify_full=false`, `guidance_smoke_only=false`, `smoke_apple=false`,
  `smoke_osm=false`.
- Targeted unit filters (run individually if desired):
  `NovaMapsTests/V68ManeuverPreviewRecoveryTests`, `NovaMapsTests/V68TripPlannerTests`,
  `NovaMapsTests/V68InsertionPlannerTests`, `NovaMapsTests/V68ActiveItineraryTests`.
- Targeted UI filter: `NovaMapsUITests/V68ManeuverPreviewUITests`.
- Release Smoke is independent of `test_filter` and must remain enabled for a Verified artifact.
- The workflow uploads `NovaMaps-SideStore-Verified` only when the Debug unit/UI suite, Release
  Smoke and flaky-retry gate all pass. Otherwise it uploads
  `NovaMaps-SideStore-Diagnostic-UNVERIFIED`.
- No PAT is required or requested. If workflow-dispatch permission is unavailable, the owner must
  dispatch the run manually from the Actions UI with the inputs above.

## 9. Change log

- 2026-12-04: Baseline verified, branch created, source investigation and live provider probes
  recorded. Grill Me opened.
- 2026-12-04: Grill Me Round 1 approved. Twelve decisions recorded. Checkpoint 0 started.
