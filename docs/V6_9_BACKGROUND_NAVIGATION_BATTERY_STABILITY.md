# V6.9 — Background Navigation, Battery Intelligence, Long-Trip Stability & Release Quality

- **Branch:** `feature/v6-9-background-navigation-battery-stability`
- **Branched from:** V6.8 `188b9c2269d5a68b63c8ebbad9f99b8bdea00e25` (verified local = remote, clean tree)
- **Version:** `2.1.0` — builds `43` and `44` (checkpoints), build `45` (release candidate)
- **Distribution:** SideStore / LiveContainer, arm64, minimum iOS 18. Apple MapKit basemap.
- **Status:** build 45 compiles and packages. Manual Full Verification failed at test compilation.
  Physical iPhone 14 acceptance remains pending.

## 1. Verified baseline

| Item | Value |
|---|---|
| V6.8 implementation commit | `2872a1a0fe67e27d020271aaf9d8794b8ff5d7b6` |
| V6.8 docs commit / remote HEAD | `188b9c2269d5a68b63c8ebbad9f99b8bdea00e25` |
| V6.8 build | `2.0.0` build `42` |
| Build 42 Fast IPA | [run 47350757509](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509) |
| Build 42 artifact | [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47350757509/artifacts/15849478290) |
| Artifact ZIP SHA-256 | `1298b71dfe9e29b211cb1a23d14a6ebb4879f8f1122e257d59ebec2b607eb846` |
| Automated tests | `NOT RUN` for build 42 |
| Physical iPhone 14 acceptance | `NOT RUN` |

The ZIP digest above belongs to the downloaded artifact archive. The IPA SHA-256 is recorded inside
the artifact's `release-manifest.json` and is a different value.

## 2. Source-review findings (confirmed, not assumed)

1. **Recovery stay state lost.** `NavigationSession.restore()` set `stayedAtWaypoint = false` and
   never consumed `NavigationRecovery.stoppedAtWaypoint`. An explicit Stay therefore reopened as
   ordinary navigation, and `arrivedTarget` had no anchor.
2. **Valid recovery destroyed.** `NavigationSessionStore.store()` called `clear()` when any
   waypoint lacked a reference. Encoding used `try?` and a single `UserDefaults.set`, so an
   incomplete new record could replace a good one. There was no backup slot and no integrity check.
3. **Hard conflicts never rejected.** `NavigationInsertionPlanner.bestMatrixInsertion` computed an
   `ActiveItinerarySchedule` but ranked only added duration → distance → index. A time-optimal
   insertion that violated a hard arrival window or verified opening hours could win.
4. **Insertion estimate measured the wrong position.** The action sheet requested
   `estimateInsertionDelay(before: 0)` after computing the best index, then committed without
   reusing that validation.
5. **Generic `height` promoted to vehicle clearance.** `ParkingDetails` used
   `value("maxheight", "height")`.
6. **Motorway service areas absent.** No `highway=services` / `rest_area` query existed;
   `OverpassRoadData.swift` already provides consent, pacing and attribution.
7. **No thermal, Low Power Mode or memory-pressure policy** existed anywhere under `Sources/`.
8. **Audio gaps.** Interruption begin stopped speech but the interrupted cue was lost; interruption
   end ignored validity; there was no `AVAudioSession.routeChangeNotification` handling.
9. **No Live Activity support** and no widget/app-extension target. `NavigationActivityState`
   already exists as a snapshot model.
10. **`continueAtStops` defaulted to true** and arrival advanced instantly, so the arrived/stay
    state was unreachable for most users.

## 3. Approved Grill Me decisions

### Round 1

| # | Decision |
|---|---|
| Q1 | Canonical lifecycle persisted: navigating, paused, arrived at stop, staying at stop, preparing, awaiting confirmation, completed, skipped. Reopen after termination during a stop in a stationary recovery state with Continue / remaining itinerary / End. Never auto-resume moving guidance for a stay. Legacy records migrate. |
| Q2 | Recovery retention: driving 24 h, walking 12 h, cycling excluded, transit excluded until V7 leg state exists. Expiry never deletes saved trips. |
| Q3 | Transactional recovery: never overwrite a valid record with an unresolved new one. Keep the prior record, record that a newer revision could not be fully saved, and require review. With no prior record, persist review-only metadata and mark unresolved stops `Verify this stop`; never auto-install a route from it. |
| Q4 | If every insertion position violates a hard constraint, show no best recommendation and claim no optimality. Manual insertion remains available only with an explicit override of the affected constraint; unrelated saved-trip constraints are unchanged. Essential safety rerouting is never blocked by schedule infeasibility. |
| Q5 | On-demand Overpass service areas (`highway=services`, `highway=rest_area`) using the user's own reliable current fix, never Apple route geometry. Reuse consent, pacing, cache, in-flight reuse, cancellation and attribution. Distinguish mapped existence from live availability. |
| Q6 | Free Drive remains foreground-only; backgrounding suspends location, road requests, prefetch, audio and visual work. Guided navigation keeps its own supported background lifecycle. |
| Q7 | One automatic adaptive resource policy, no new user-facing profile selector. Diagnostics may describe Balanced / Battery Saver / Maximum Accuracy as the *current* policy. Hysteresis is required. |
| Q8 | Live Activities and Dynamic Island deferred to V11. `NavigationActivityState` retained. No extension packaging changes, no silent audio or keep-alive tricks. |

### Round 2

| # | Decision |
|---|---|
| Q9 | Replay an interrupted maneuver cue only after a cancellable one-second settle, and only when route ID, maneuver ID, cue window, reliability, state and voice settings still permit it; interruption < 30 s; revalidate after the delay. Ignore obsolete queues and never replay expired radar/lane warnings. |
| Q10 | Handle audio route changes. On output loss during an utterance: cancel the utterance, clear obsolete queue and pending replay, release the session when appropriate, never restart through the speaker. Never force output. Keep `playback` + `voicePrompt` + `duckAudio`. |
| Q11 | Keep 12 s stale / 26 m driving thresholds. Dead reckoning stays display-only and capped at 5 s, then show last reliable position with uncertainty. One spoken GPS-loss notice per genuine outage after ~60 s. Predicted positions never establish progress, arrival, speed, average-speed distance, radar passage or rerouting. On recovery: existing plausibility checks, ~5 s stabilization before ordinary rerouting, no unconditional delay for urgent confirmed recovery. |
| Q12 | Offline deviation: preserve route and itinerary, stop inapplicable maneuvers, show offline-unavailable state, suppress alternatives, no polling, one gated reroute when connectivity returns. Never claim offline routing. |
| Q13 | Extend anonymized diagnostics JSON with lifecycle, authorization, policy, thermal, Low Power, memory, counters, audio interruption/route categories, recovery writes, transitions, request and cache counts. Exclude coordinates, geometry, titles, addresses, queries, spoken text, notes, saved-place names, keys, device identifiers and Bluetooth names. 256 KB cap, pre-export review, native share. |
| Q14 | Fixed documented bounds (events 300, transitions 80, reroute latencies 20, preview targets 12, traffic 16, straight-lane 32, OSRM 40, one matrix, one route request, one Overpass request, one logical recovery record with a protected previous revision). Preserve per-source freshness in addition to counts. Memory pressure releases only reconstructible presentation caches. |
| Q15 | Two installable Fast IPAs: build 43 (recovery/lifecycle foundation) and build 44 (final). Push only at these checkpoints; let the first workflow finish before the next push. Full Verification remains manual; exact inputs are provided because `gh` is unavailable locally. |
| Q16 | Remove instant automatic advancement. Arrival enters the canonical arrived state and shows Continue / Stay / remaining / End. With `continueAtStops` on, auto-continue only after sustained departure evidence (≥ 6 distinct reliable fixes, ≥ 10 s, ≥ 2.3 m/s, accuracy ≤ 20 m, > 25 m from the stop). No timer, no background/relaunch auto-continue. Explicit Stay overrides the setting and subsequent movement does not cancel it. |

## 4. Execution lifecycle architecture

One authoritative policy object (`NavigationExecutionPolicy`) describes the active state:

- lifecycle: browsing, guided driving, guided walking, guided cycling, free drive, simulation,
  paused, staying at stop, arrival, ended;
- foreground/background (scene phase), location authorization, background preference and whether
  background location is actually active;
- resource policy: balanced / saver / maximum accuracy, derived automatically from low power,
  thermal state, memory pressure, GPS quality and maneuver proximity, with hysteresis;
- essential work (location, progress, maneuvers, local voice, reroute, recovery) is owned by the
  session, never by a SwiftUI view.

Visual work (camera animation, overlays, preview snapshots, diagnostics) is gated by foreground
visibility. Free Drive releases location/road/audio work when backgrounded. Guided navigation keeps
location, progress, voice and recovery while backgrounded when the preference and authorization
permit it.

`NavigationSession.setForeground(_:)` remains the single entry point. It updates the policy, forwards
the state to location, and cancels stale presentation commands. No second location session is
created.

## 5. Recovery strategy

- Versioned envelope with integrity digest, primary slot and previous-valid backup slot.
- Writes are transactional: encode → decode-validate → digest → verify previous slot is only
  replaced by a fully valid record.
- Reading prefers the newest valid slot; a corrupt newest slot falls back to the previous valid
  record instead of destroying both.
- Legacy `navigation.recovery.v1` records decode into the canonical model and are migrated on the
  next successful write.
- Lifecycle state and visit state are separate: `lifecycle` describes what the app is doing,
  `visitStatus` per stop describes completed/skipped/arrived/staying.
- Persistence is event-driven plus at most once per 60 s during guidance; never on every GPS fix.

## 6. Verification plan

- Repair and run existing `V68*` suites plus navigation/recovery/persistence suites.
- Add deterministic `V69*` suites for lifecycle transitions, recovery migration/corruption/
  unresolved references, hard-constraint insertion, arrival/stay/departure, resource policy, audio
  queue validity, offline deviation and bounded long sessions.
- Accelerated simulation is not a battery measurement.
- Physical iPhone 14 matrix for SideStore and LiveContainer remains mandatory; no result is claimed
  without evidence.

## 7. Capability matrix (documented, partly unverified)

| Capability | SideStore-signed native app | LiveContainer guest |
|---|---|---|
| Foreground guidance | Supported | Supported |
| Screen-locked guidance with `location` + `audio` modes and When In Use | Supported by iOS while location updates continue; device verification pending | Same public APIs; LiveContainer host behavior unverified |
| Background audio prompts | Supported | Same; unverified |
| Process suspension | iOS decides; no guarantee | Same |
| Force-quit | No continuation | Same |
| Live Activities / Dynamic Island | Deferred; requires widget extension and signing | Deferred; LiveContainer cannot register a guest widget extension |
| Offline maps / offline routing | Not in this milestone | Not in this milestone |

Nothing in this table claims measured battery improvement or guaranteed process lifetime.

## 8. Checkpoint log

### Checkpoint 1 — build 43 (implementation complete, verification pending)

Implemented:

- **Recovery v2** — `NavigationRecoveryWaypoint` with optional permitted reference and
  `needsVerification`; canonical `NavigationRecoveryLifecycle`; arrived/staying stop stored
  separately from the remaining route; legacy V6.8 `stoppedAtWaypoint`/`stayedAtWaypoint` records
  migrate to `arrivedAtStop`/`stayingAtStop` using the last completed stop as the arrived identity.
- **Transactional store** — versioned envelope with SHA-256 integrity, primary + previous-valid
  slots, write validation before replacement, fallback to the previous slot, 24 h driving / 12 h
  walking retention, cycling and transit unsupported, expiry notes that never delete saved trips.
- **No destructive unresolved write** — a valid record is never replaced by a newer record whose
  remaining stops lack permitted references. With no prior record, review-only metadata is written
  and restore blocks automatic route installation.
- **Restore semantics** — arrived/staying records reopen stationary with Continue / Stay /
  remaining itinerary / End; a restored hold never advances automatically, never repeats the
  completed stop and never drops the next destination.
- **Insertion hard constraints** — `assessMatrixInsertion` rejects every position that projects a
  hard conflict before ranking; the action sheet explains affected stops; manual commits require an
  explicit override; the final calculated schedule is validated before a user edit replaces the
  active route. Safety rerouting (`.replace`) is never blocked.
- **Insertion estimates** — one matrix plus at most two real route validations (recommended and next
  stop); matrix-only numbers are labelled as directed estimates; the validated alternative is
  reused for a confirmed commit when still fresh and bound to the same itinerary; stale sheet
  tokens are rejected.
- **Arrival policy** — `continueAtStops` no longer advances instantly. Automatic continuation needs
  six distinct reliable fixes over at least ten seconds, mode-specific speed, 20 m accuracy and
  distance beyond the stop radius. Explicit Stay overrides the preference and movement alone does
  not cancel it.
- **Parking clearance** — only `maxheight` / `parking:maxheight` are vehicle limits; generic
  `height` is ignored.
- **Background foundation** — optional traffic refresh is cancelled when the map is not visible and
  restarted on return; essential location/progress/voice/recovery remain session-owned. Free Drive
  remains foreground-only.
- **Documentation** — the historical V6.6 Valhalla lane finding is marked superseded by V6.7.
- **Tests added** — `V69LifecycleRecoveryTests` (lifecycle round-trip, legacy migration, corrupt
  fallback, unresolved preservation, review-only record, retention/modes, hard-conflict matrix
  rejection, feasible insertion, parking clearance). `NavigationEngineTests` arrival expectations
  updated for the departure-evidence policy plus an explicit-Stay override test.

- **Build 43 Fast IPA (verified compile/package):** [run 47361449170](https://github.com/Brabal01/nova-maps-ios/actions/runs/47361449170)
  **succeeded** at `501bbe7`. Artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47361449170/artifacts/15854647318),
  `5,039,073` bytes, ZIP digest
  `sha256:5d76fddfcc9c4e113d66e4ca7d5dbc79f4d394f5aa9b648df599b0c01c19f970`,
  `UNVERIFIED - DEVICE TEST BUILD`, automated tests `NOT RUN`. The IPA SHA-256 is in the artifact
  manifest.

Not verified yet: XCTest, UI tests, Release Smoke, Full Verification, physical device.

### Checkpoint 2 — build 44 (implementation in progress)

- Adaptive resource policy (`NavigationResourcePolicy`): automatic Balanced / Battery Saver /
  Maximum Accuracy with hysteresis; location accuracy is never reduced near a maneuver or while
  walking; Low Power Mode, thermal state and memory pressure are observed centrally.
- Optional work suppression: traffic refresh, alternative checks, topology prefetch and parking
  discovery are gated by the policy; Free Drive remains foreground-only.
- Memory-pressure handling releases only reconstructible caches (preview targets, straight-lane
  cache, road prefetch tiles) and never route/itinerary/recovery state.
- Audio interruption resumption: one cancellable second, then strict route/maneuver/cue-window/
  reliability/state/voice validation; route-change handling cancels speech on output loss and never
  restarts through the speaker.
- GPS degradation: 5 s display-only dead reckoning already existing; one spoken notice per genuine
  outage after ~60 s; no announcement when location was intentionally stopped; five-second
  stabilization before ordinary off-route rerouting; predicted positions never establish progress,
  arrival, speed or average-speed distance.
- Offline deviation: obsolete guidance stops, offline state is explicit, no polling, one gated
  reroute on connectivity return.
- Mapped motorway service areas: user-initiated, cache-first Overpass lookup for
  `highway=services` / `highway=rest_area` within 30 km of the user's own reliable fix, direction-
  aware, with mapped-facility attribution and no live-availability claim.
- Runtime diagnostics section and privacy-safe counters for transitions, memory pressure, recovery
  writes, accepted/rejected fixes, audio events, thermal state, Low Power Mode and policy.
- Tests added: `V69ResourcePolicyTests`, `V69LongSessionTests`. Build 43 tests remain unexecuted.
- **Build 44 (intermediate packaging build):** [run 47363243398](https://github.com/Brabal01/nova-maps-ios/actions/runs/47363243398)
  **succeeded** at `79f80f7`; artifact `5,107,375` bytes, ZIP digest
  `sha256:df0a2b1d1eed2f0c07d60bce989a06d3fa3023c46febba9a17bd88da20019d4e`. Superseded by build 45
  to include the reliable-fix gate for service-area queries and preserve cached traffic rendering
  in Battery Saver.
- **Build 45 (final):** [run 47364402054](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054)
  **succeeded** at `83a87ee`; [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47364402054/artifacts/15854899102),
  `5,107,627` bytes, ZIP digest
  `sha256:8ebb2b5a5a5f80159c1e5085f00c582bc0da53637d388d97d08c80e5241c153f`, expected IPA
  `NovaMaps-v2.1.0-SideStore.ipa`, `UNVERIFIED - DEVICE TEST BUILD`, tests `NOT RUN`. The IPA
  SHA-256 is inside the artifact manifest.

## 9. Build 45 Full Verification result

[Manual run 47411880567](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567) completed with **failure** on Xcode 27.2 and the iPhone 14 simulator. The run `head_sha` and diagnostic artifact manifest `gitCommit` both equal `44ba880abdb6b6dd5711d0a9321435886c845e55`.

| Gate | Result |
| --- | --- |
| arm64 SideStore Release, packaging and IPA validation | Passed |
| Debug unit and UI | Blocked at test compilation. Zero test cases ran. |
| SideStore Release Smoke | Blocked at compilation of the shared UI test target. Zero test cases ran. |
| Result analysis | Zero recorded cases. Passed 0, failed 0, skipped 0, flaky 0. No executed-test evidence. |
| Simulator screenshots | The exporter reported zero named screenshots. The screenshot artifact was absent. |
| Distribution | `UNVERIFIED — DIAGNOSTIC BUILD`. The quality gate withheld the Verified IPA. |
| Physical iPhone 14 | Pending separately for SideStore and LiveContainer. |

Both test build logs identify `UITests/V66CategorySearchUITests.swift:27:68` in
`V66CategorySearchUITests.testRestaurantsFromMainSearchPanelCommitAndRemainAfterDelayedCallback`.
The compiler reports that `XCUIElement` has no member `count`. The identifier subscript selects
one element. Use an `XCUIElementQuery` filtered by `searchResultRow` and keep the assertion that
at least three matching buttons are present. Review the result before approving a further candidate
and rerunning the complete suite.

- [Diagnostic SideStore IPA 2.1.0 build 45](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567/artifacts/15884222243)
  - IPA SHA-256 `3c05dbcc37de61806dd47c8cf7c74df4789fd6197bd8675ea1a6412b879baa54`
  - Artifact ZIP SHA-256 `75f6aab12e1180eb7e267e006a20fffc43bfb683c1e203f2e9e701239e3f4e45`
- [Diagnostic logs, Debug result bundle and test report](https://github.com/Brabal01/nova-maps-ios/actions/runs/47411880567/artifacts/15885407334)
  - Artifact ZIP SHA-256 `88cafd15488c2f517781b05e4da4544ab347d44d4159418dd0dc5bb79522671b`

## 10. Manual Full Verification inputs

Select the explicitly approved candidate on the V6.9 feature branch. Release Smoke also runs with
a targeted filter when enabled.

- Workflow: [Full Verification](https://github.com/Brabal01/nova-maps-ios/actions/workflows/full-verification.yml)
- Branch: `feature/v6-9-background-navigation-battery-stability`
- Attempted candidate: `44ba880abdb6b6dd5711d0a9321435886c845e55`. Confirm approval for a repaired candidate before dispatch.
- `run_unit_tests`: `true`
- `run_ui_tests`: `true`
- `run_release_smoke`: `true`
- `test_filter`: empty for the complete suite
- `verify_full`: `false`
- `guidance_smoke_only`: `false`
- `smoke_apple`: `false`
- `smoke_osm`: `false`

Only the established gates may produce `NovaMaps-SideStore-Verified`. A Fast IPA remains
`UNVERIFIED - DEVICE TEST BUILD`.

## 11. Physical iPhone 14 acceptance checklist

Run the same checks once with the SideStore IPA and once with the LiveContainer-hosted app. Record
the installation method, iOS version, settings and any difference. A check is only `passed` with
evidence.

1. Start ordinary driving guidance; confirm route, lane strip and Czech voice.
2. Lock the screen for at least 10 minutes; confirm spoken turns continue where iOS allows and
   record whether the process stayed active.
3. Unlock; confirm route progress, camera, lane strip and signboards restore without restarting the
   session.
4. Switch to another app and back; confirm guidance, not a new route request.
5. Play music; confirm ducking/restoration and audible navigation speech.
6. Connect and disconnect Bluetooth audio mid-prompt; confirm speech stops on disconnect and never
   restarts through the speaker.
7. Take or simulate a call during a maneuver prompt; confirm one validated replay or silence, never
   an obsolete instruction.
8. Enter a tunnel/urban canyon; confirm 5 s display-only dead reckoning, then an honest stale state,
   one GPS-loss notice after ~60 s, and no invented speed/arrival.
9. Restore reliable GPS; confirm no immediate false reroute and correct progress within ~5 s.
10. Disable connectivity while on route; confirm route/maneuvers remain, no request storm.
11. Leave the route offline; confirm obsolete turn voice stops and the offline state is explicit.
12. Restore connectivity; confirm at most one gated reroute and no duplicate requests.
13. Approach an intermediate stop; confirm the arrival panel appears and does not auto-advance.
14. Stay at the stop; confirm navigation is paused and movement alone does not resume it.
15. Terminate and reopen; confirm the staying/arrived stop is restored, Continue is required, the
    completed stop is not repeated and the next destination is not skipped.
16. Continue; confirm a fresh reliable fix and a recalculated remaining route.
17. Enable Low Power Mode and heat the device; confirm essential guidance remains accurate and
    optional traffic/alternatives/prefetch reduce.
18. Run a long multi-hour route; confirm bounded memory, no repeated voice objects, no unbounded
    overlays and no duplicate matrices.
19. Confirm radar, average-speed section continuity, lane guidance and signboards.
20. Confirm manual maneuver-preview zoom survives a gesture, swipes stay fast and recenter works.
21. Insert a stop while moving; confirm the matrix estimate is labelled as an estimate, the final
    route is validated, and a hard-conflict candidate requires an override.
22. Confirm saved trips, saved places and settings remain intact.
23. End guidance; confirm location, audio, clock, traffic and prefetch stop.
24. Check the diagnostics screen and export; confirm no coordinates, titles, queries or device names
    are present.
25. Live Activities/Dynamic Island: confirm the feature is reported as deferred, not faked.

For any battery comparison record device, installation method, journey duration, screen-on time,
starting/ending charge, settings, background behavior and environment. No percentage improvement is
claimed without those measurements.

## 12. Remaining limitations

- Background execution remains an iOS decision. A preference, `UIBackgroundModes` and When In Use
  authorization do not guarantee an indefinitely running process.
- Force-quit ends navigation; reopening offers recovery, never silent continuation.
- Live Activities require a widget extension and are deferred; LiveContainer cannot register a
  guest widget extension. No stable-IPA packaging change was made.
- Cycling and transit recovery are unsupported in V6.9 (transit leg state belongs to V7).
- Offline map imagery and offline route calculation remain V9.
- Service-area facilities come from mapped OSM tags only; live availability and accessibility are
  never inferred.
- No battery, thermal or process-lifetime measurement exists yet; accelerated simulation is not a
  substitute.


