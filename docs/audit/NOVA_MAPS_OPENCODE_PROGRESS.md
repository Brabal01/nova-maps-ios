# Nova Maps — OpenCode implementation progress

Branch: `feature/v7-radar-engine-public-transport`
Reference audit SHA: `2c4986238c68cc448ab7bd1f202dbeac0933c028`
Working tree only; no commit, push, CI or IPA in this phase.

Verification environment: GitHub Actions. Use `Full Verification` for XCTest, simulator UI and
SideStore smoke on the published implementation SHA. Run local static checks while preparing
the batch. The local macOS commands recorded below describe earlier handoffs. Use the
[GitHub Actions checklist](LOCAL_RELEASE_CHECKLIST.md) for the next verification run.

## Mandatory full-app walkthrough matrix

| Area | Production entry | Current behavior / findings | Change & status | Evidence |
|---|---|---|---|---|
| Spuštění a návrat | `NovaMapsApp` → `ExplorerView` | Multi-suite UI fixture defaults leaked across full-suite runs; keyboard safe area double-counted on search focus. | Preserved multi-suite `--nova-uitest-reset`, single native keyboard inset owner. `IN_PROGRESS` | Checkpoint 1 (`NovaMapsApp.swift`, `ExplorerView.swift`) |
| Mapa a ovládání | `ExplorerView` + `MapControls` + `MapCanvas` | Rail has permanent 2D/3D, top home category strip, duplicate Layers view, 32pt Layers close hit target. | Planned in Checkpoint 2 (blue dark redesign, bottom-right My Location, single Layers panel, contextual compass). `OPEN` | Pending Checkpoint 2 |
| Hledání a místa | `ExplorerView.searchBar` → `SearchContents` → `PlaceDetailView` | Photo P1 bug: `.padding(.bottom, keyboardHeight)` inside keyboard-aware `GeometryReader` created ~114pt map gap above keyboard & clipped 5th row. | Fixed single keyboard inset owner, `PanelHeight` editing sizing, 8 synthetic recent fixtures + zero-gap UI assertions. Deep search/ranking pass in Checkpoint 3. `IN_PROGRESS` | Checkpoint 1 (`RedesignJourneyTests`, `ExplorerPresentationTests`) |
| Plánovač | `RoutePlannerPanel` + `RouteFlow` + `RoutePlanningSession` | Mode switch stale-start risk & layout unification to verify. | Planned in Checkpoint 4. `OPEN` | Pending Checkpoint 4 |
| Jízda a Free Drive | `NavigationScreen` + `NavigationSession` + `RadarLayerStore` | `V68ManeuverPreviewUITests` pinch gesture detection & `RadarLayerStore` double-debounce fixed in Checkpoint 1; mode-specific views & full radar pass in Checkpoint 4. | `MapCanvas` `regionWillChangeAnimated` gesture fallback + `RadarLayerStore` debounce dedup. `IN_PROGRESS` | Checkpoint 1 (`MapCanvas.swift`, `RadarLayerStore.swift`) |
| Chůze, kolo a MHD | `NavigationScreen` + `TransitNavigationView` + `TransitousService` | `TransitLayerStore` double-debounce fixed; shared host budget (TRANSIT-003), active-trip foreground refresh (TRANSIT-002), and dedicated Walking/Cycling/Transit views pending. | `TransitLayerStore` debounce dedup. `IN_PROGRESS` | Checkpoint 1 (`TransitousService.swift`) |
| Knihovna a nastavení | `SavedPlacesView` + `RouteLibraryView` + `SettingsView` + `LibraryImportExport` | Split Places/Routes/History, duplicate Layers in Settings, synchronous MainActor import preview (DATA-002). | Planned in Checkpoint 6. `OPEN` | Pending Checkpoint 6 |
| Celý běh a distribuce | `Fast IPA Build` / `Full Verification` / SideStore / LiveContainer | 5 UI regressions from run `47633246707` addressed in Checkpoint 1; full end-to-end journeys & build 49 release pending. | Checkpoint 1 fixes ready for CI compile & verification. `IN_PROGRESS` | Pending CI & Checkpoint 7 |

## 30-ID registry snapshot

| ID | State | Evidence / remaining acceptance |
|---|---|---|
| SEC-001 | `OVĚŘENO` | Google transport retired; Release compile and unit suite passed |
| TRANSIT-001 | `OVĚŘENO` | Fresh-fix boarding protection + unit tests passed; V7 transit UI passed |
| TRANSIT-002 | `OPEN` | Needs live/snapshot contract and simulator review |
| TRANSIT-003 | `OPEN` | Request budget ownership remains to verify |
| SEARCH-001 | `OVĚŘENO` | Medium multi-result panel + journey tests + Interface UI passed |
| SEARCH-002 | `OVĚŘENO` | Address-aware result and suggestion dedup + unit tests passed |
| UI-001 | `PARTIAL` | SheetCoordinator slice; full root/panel ownership pending |
| UI-002 | `OPEN` | Map input hierarchy pending visual QA |
| UI-003 | `OPEN` | Layers accessibility/hit-target audit pending |
| UI-004 | `OPEN` | Guidance hierarchy pending simulator |
| MAP-001 | `OPEN` | Camera authority unification pending |
| MAP-002 | `OPEN` | Solid/translucent route rendering evidence pending |
| ARCH-001 | `OPEN` | Broad view/session ownership pending |
| NAV-001 | `PARTIAL` | Cancel/late accepted-route test; failure/Stay characterization ongoing |
| NAV-002 | `OPEN` | Roundabout evidence-dependent behavior |
| NAV-003 | `OPEN` | Global road metadata availability |
| NAV-004 | `OPEN` | Tunnel/opposite-direction/walking profile verification |
| NAV-005 | `OPEN` | Cycling qualification |
| TRAFFIC-001 | `OPEN` | Structured traffic coverage/freshness |
| RADAR-001 | `OPEN` | Direction/audio/category independence device matrix |
| DATA-001 | `PARTIAL` | Export scope + recovery protection; draft/backup gaps remain |
| DATA-002 | `OPEN` | Off-main import validation |
| PERF-001 | `OPEN` | Redraw/profiling |
| PROVIDER-001 | `PARTIAL` | Provider data map; operator qualification open |
| SEC-002 | `PARTIAL` | Request-field/privacy map; disclosure review open |
| TEST-001 | `PARTIAL` | Targeted unit tests added; CI/device evidence open |
| BUILD-001 | `OPEN` | SHA/build/result manifest consolidation |
| DIST-001 | `OPEN` | Physical iPhone/SideStore acceptance |
| DOC-001 | `OPEN` | Historical/current evidence separation |
| LOC-001 | `OVĚŘENO` staticky | 1,330/1,330 keys, no duplicates/differences |

## A1 — DATA-001 / TEST-001

- Added `testRouteLibraryMigratesLegacySavedAndRecentAndKeepsLegacyBlobs` in
  `Tests/PersistenceSafetyAndImportTests.swift`.
- Confirmed the limited export scope: `LocalLibrary.exportArchiveData()` contains pins and
  collections only. Search history, recent places, route library, drafts, navigation recovery,
  settings, transit favourites and parked car stay in separate keys.
- Confirmed `LocalLibrary` and `RouteLibrary` current-format future/corruption protection.
- Recorded the initial future-schema navigation recovery blocker and the separate draft-corruption
  risk.

Status: `PŘIPRAVENO K OVĚŘENÍ` (XCTest unavailable on Windows).

## A1.1 — future navigation recovery protection

Changed:

- `Sources/Navigation/NavigationRecovery.swift`
- `Sources/Navigation/NavigationEventLog.swift`
- `Sources/Navigation/NavigationSession.swift`
- `Tests/V69LifecycleRecoveryTests.swift`

Implemented a header-first `EnvelopeHeader` probe, `StoredRecord` classification and
`.futureSchemaProtected` write result. A future primary is never decoded as today's record and
`read()` returns `.unsupported` without changing primary, previous or legacy bytes. A future backup
is preserved while a valid current primary still loads. Normal autosave may refresh a valid primary
but never rotates over a future backup. `clear()` removes current-format records while preserving a
future slot; explicit `dismissRecovery()` remains the visible-user discard path.

Added tests:

- `testFutureNavigationRecoveryEnvelopeIsPreservedOnRead`
- `testFutureNavigationRecoveryWithUnreadablePayloadIsPreservedOnRead`
- `testFuturePrimaryIsNotOverwrittenByWriteOrCleanup`
- `testFutureBackupIsPreservedWhileCurrentPrimaryLoadsAndRefreshes`
- `testUnusablePrimaryPreservesFutureBackup`

Required macOS command:

```sh
xcodegen generate
xcodebuild -project NovaMaps.xcodeproj -scheme NovaMaps -configuration Debug \
  -destination "platform=iOS Simulator,name=iPhone 14" \
  -derivedDataPath build/simulator \
  -resultBundlePath "build/NovaMaps-A1.1-$(date +%Y%m%d-%H%M%S).xcresult" \
  -only-testing:NovaMapsTests/V69LifecycleRecoveryTests \
  -only-testing:NovaMapsTests/PersistenceSafetyAndImportTests \
  test
```

Status: `OVĚŘENO` (unit-only Full Verification 47573357891 passed).

## A2 — SEC-001 Google transport retirement

Changed:

- `Sources/Settings/MapSettings.swift` — removed the experimental search-provider case; a stored
  `googlePlaces` value migrates to `automaticHybrid` and is replaced in UserDefaults.
- `Sources/Search/OpenDataPlaceProvider.swift` — removed the Google provider dependency and both
  Google suggestion/result branches; hybrid search now uses Apple + Photon only.
- `Sources/Search/PlaceSelectionCoordinator.swift` — removed the Google instant-selection branch.
- `Sources/Search/PlaceSearchProvider.swift` — retired Google suggestion resolution returns no
  results; Google remains a legacy saved-data identity only.
- `Sources/Design/SettingsView.swift` — removed the Google provider option and explanatory block.
- `Sources/Design/SearchContents.swift` — removed the Google provider status surface.
- `Sources/Design/NavigationDiagnosticsView.swift` — removed Google transport counters.
- `Sources/Design/PlaceDetailView.swift` — removed Google details, opening hours, attributes, photo
  loading and the external Google Maps link.
- `Sources/Design/ExplorerView.swift`, `Sources/Map/MapEngine.swift` — removed Google typed metadata
  from map selections.
- `Sources/Search/Google/GooglePlacesProvider.swift` — marked as a Debug parser fixture; no Release
  provider constructs it.
- `Tests/SettingsAndLibraryTests.swift` — migration and saved-identity tests.
- `Tests/V64GooglePlacesTests.swift` — retired suggestion-token reachability test.

Preserved: saved pins, collections, routes, recent places and stored Google provenance decode
unchanged. Their detail opening does not construct the retired transport; enrichment remains
OSM-only.

Status: `OVĚŘENO` (unit-only Full Verification 47573357891 passed).

Google transport files are now `#if DEBUG`; the Release target retains only the legacy
`PlaceProviderKind.googlePlaces` identity needed to decode saved pins, recents and identifiers.

## A3 — provider data and transport classification

- Added `docs/audit/PROVIDER_DATA_MAP.md` with the current endpoint, request-field and response map.
- `PhotonPlaceSearchProvider.fetchRecords` now distinguishes HTTP 429 (`.throttled`), transport
  offline (`.offline`), timeout (`.unavailable`) and other non-2xx responses (`.unavailable`).
- Added `testPhotonRateLimitAndOfflineAreTypedForFallback` with an injected `URLProtocol` stub; no
  live endpoint is contacted.
- Existing Valhalla, OSRM, Transitous, Overpass and Apple mappings were traced; no new provider or
  operator consent was introduced.

Status: `OVĚŘENO` (unit-only Full Verification 47573357891 passed).

## A4 — accepted route and explicit Stay

- Added `testCancelPendingEditKeepsAcceptedRouteAndIgnoresLateResponse` in
  `Tests/NavigationEngineTests.swift`: a pending itinerary edit is cancelled, the accepted route and
  targets stay stable, and a late provider response cannot replace them.
- Existing `testEditingKeepsStopOrderAndFailedSkipKeepsCurrentRoute` covers failure preservation and
  `testExplicitStayOverridesAutomaticContinuation` covers explicit Stay against physical movement.

Status: `OVĚŘENO` (unit-only Full Verification 47573357891 passed).

## B — presentation root, first slice

- Added `Sources/Design/SheetCoordinator.swift` as the single owner of the explorer's sheet
  destinations (settings, layers, saved places).
- `ExplorerView` binds its modal sheet to `SheetCoordinator`; settings and saved-place actions call
  `present(...)`, dismissals call `dismiss()`. `ExplorerPresentation` remains the panel/context
  owner and its legacy `sheet` property is retained for existing presentation tests.
- Added `testSheetCoordinatorOwnsOneModalDestinationAndDismissal`, including a stale-generation
  check for a late result.
- Radar marker was temporarily migrated to the coordinator, then restored to its existing
  `radarSelection` sheet after the first Full Verification UI run showed the radar detail was not
  presented. The old entry remains functional until a simulator pass proves the replacement.

Not yet migrated: transit detail, recovery, radar settings, the duplicate floating layers overlay
and the full root composition with `PresentationState`/`RootView`.

Status: `PŘIPRAVENO K OVĚŘENÍ` (UI navigation NOT RUN).

## C — presentation inventory and first migration

Current `ExplorerView` presentations:

- Common owner: `SheetCoordinator` owns settings, layers and saved places, with a generation token.
- Still independent: radar camera detail (restored after the first UI run), radar settings sheet,
  transit stop sheet, navigation recovery sheet, location-access alert, and the floating layers
  overlay.
- Return behavior: settings/layers/saved places dismiss to the current explore context; radar
  details dismiss to the map; transit details can dismiss into the route planner with the selected
  stop; recovery Continue restores navigation and Discard removes the visible recovery.

The radar camera path is the first migration under the common contract. Its existing entry remains
unchanged. `presentIfCurrent` rejects a late result after dismissal; the test covers open, close and
the stale-generation defense. Migrating transit/recovery and removing the floating layers duplicate
is deferred until the simulator pass can verify focus, safe areas and dismissal order.

Status: `PŘIPRAVENO K OVĚŘENÍ` (UI navigation NOT RUN).

## D — search result presentation

- `ExplorerView.showSearchResultsOnMap(compact:)`: automatic multi-result batches now remain at the
  medium detent; only the explicit "Show on map" action collapses to compact. This addresses the
  audit finding that a text query with multiple results programmatically shrank the list.
- Added `Tests/SearchJourneyTests.swift` covering zero, one and multiple committed results, batch
  identity retention, search context/medium detent return and Directions waypoint construction.
- SEARCH-002: `PlaceResult.areLikelySamePlace` now rejects same-name, same-category results when
  both supply different non-empty addresses, even within 35 m. Added the branch/true-duplicate test
  in `V63SearchAndGlobalMatrixTests`.
- Existing single-tap resolved-result and Photon no-network selection tests remain the baseline.

Status: `OVĚŘENO` (targeted InterfaceJourney and V7Layer runs passed; full UI run has unrelated legacy failures).

## Localization and provider contracts

- Removed conflicting duplicate keys from both `Localizable.strings` files, keeping the last
  runtime-winning value so behavior is unchanged.
- Added the 74 missing English fallback entries for keys already present in Czech and the missing
  Czech `Minimum` entry.
- Result: 1,330 unique keys in both files, 0 duplicate keys, 0 only-EN and 0 only-CS differences.
- Static parity check was run; `plutil`/runtime localization loading could not be run on Windows.

## TRANSIT-001 — fresh-fix boarding protection

- `TransitNavigationTracker.evaluate` now accepts `fixAge` and `allowScheduleAdvance`.
- `NavigationSession` passes the age of `lastFixTime` on both receive and tick, so a fresh fix at
  the boarding stop continues to block clock-only leg advancement.
- After 25 s freshness expiry the UI may show an estimated schedule position, but
  `isEstimatedPosition` is true and `missedConnection` is false.
- Two legs sharing or nearly sharing a boarding stop no longer advance from GPS alone; the current
  boarding distance must be at least 120 m before a later stop is selected.
- Manual `stepTransitLeg` preserves the selected index with `allowScheduleAdvance: false`.
- Added three tests in `Tests/NavigationEngineV5Tests.swift`: fresh tick across scheduled end,
  shared boarding stop, and unavailable-GPS estimate progression.

Status: `OVĚŘENO` (unit-only Full Verification 47573357891 passed).

## D — UI journey and hybrid suggestion branches

- Added `testVisibleResultTapOpensDetailAndReturnsToSameBatch` to `UITests/InterfaceJourneyTests.swift`.
  It checks keyboard closure, visible-row tap, detail title, Directions availability and return to
  the same result count/query.
- `HybridPlaceSearchProvider` suggestion merging now keys on normalized title + address, not title
  alone. Added a stub test with two different-address branches and one true duplicate.

Status: `OVĚŘENO` for unit/data path; full UI run still has legacy failures.

## Local release checklist

`docs/audit/LOCAL_RELEASE_CHECKLIST.md` records the pre-K static, targeted XCTest, simulator,
physical-device and release-gate checks. It does not authorize a commit, push, CI run or IPA.

## CI evidence for commit c19ecd0

- Commit `c19ecd0ff7dd1dd04f2e8d2a36ab8757193b5908` pushed to
  `feature/v7-radar-engine-public-transport`.
- Fast IPA Build [47564920401](https://github.com/Brabal01/nova-maps-ios/actions/runs/47564920401)
  **succeeded**; artifact
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47564920401/artifacts/15952000729)
  (`5,536,975` bytes), status `UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`.
- Full Verification [47564967545](https://github.com/Brabal01/nova-maps-ios/actions/runs/47564967545)
  dispatched with empty `test_filter`, unit/UI/Release smoke enabled and Full compile enabled.
  SideStore arm64 compile, Full compile and IPA validation passed; Debug unit/UI result pending.

### First Full Verification diagnosis

Run [47564967545](https://github.com/Brabal01/nova-maps-ios/actions/runs/47564967545) compiled
SideStore and Full successfully but the quality gate found 13 failures. Actions taken:

- `SearchJourneyTests` used two same-name results without addresses in the many-result case; the
  safe deduplicator correctly merged them. The fixture now uses distinct names.
- `OpenDataSearchAndLibraryTests` exposed that full formatted addresses are too strict for a true
  duplicate. Address comparison now uses a normalized street/number signature.
- Text multi-result searches intentionally moved to the medium panel, so two UI journeys still
  expected the old compact/expand path. They were updated for medium; category submissions remain
  compact by checking the search action.
- Radar detail was restored to the existing `radarSelection` sheet entry because the first UI run
  did not present the coordinator-based replacement.

Remaining UI failures in that run: `ExplorerSmokeTests` measurement reveal, V66 category compact
expectations, V7 radar/transit fixture navigation, keyboard viewport and maneuver preview. The V66
and text-search expectations are addressed above; the remaining ones need the next targeted UI run.

- Unit-only Full Verification [47573357891](https://github.com/Brabal01/nova-maps-ios/actions/runs/47573357891)
  **succeeded** at `6929d882a5758ec51dcd3cc32ce53abf2e7bad7e`: SideStore compile, Debug unit
  tests, test analysis and quality gate passed. UI and Release smoke were intentionally disabled
  for this focused run.
- Targeted `InterfaceJourneyTests` [47580094487](https://github.com/Brabal01/nova-maps-ios/actions/runs/47580094487)
  **succeeded** at `c9313a16dc49ec100feb360ce25613203905e724`, including the new visible-result,
  keyboard, detail and return-context journey.
- Targeted `V7LayerJourneyUITests` [47577652928](https://github.com/Brabal01/nova-maps-ios/actions/runs/47577652928)
  **succeeded** at `c9313a16dc49ec100feb360ce25613203905e724` for radar and transit fixture journeys.
- Targeted `V66CategorySearchUITests` [47581562372](https://github.com/Brabal01/nova-maps-ios/actions/runs/47581562372)
  failed in the runner setup with `Timed out waiting for AX loaded notification`, not an assertion.
- Current Fast IPA at `c9313a1`: [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47577645521/artifacts/15957097373)
  (`5,537,835` bytes), `UNVERIFIED — DEVICE TEST BUILD`, tests `NOT RUN`.
- The first full UI run exposed remaining pre-existing journeys: Explorer measurement reveal,
  keyboard viewport, and maneuver-preview pinch zoom. They are not yet closed.

- Targeted V7 layer journey [47577652928](https://github.com/Brabal01/nova-maps-ios/actions/runs/47577652928)
  **succeeded** at `c9313a16dc49ec100feb360ce25613203905e724` after restoring the proven
  `radarSelection` sheet entry. Both radar marker and transit fixture journeys passed.

## Final Full Verification evidence

- Full Verification [47583001605](https://github.com/Brabal01/nova-maps-ios/actions/runs/47583001605)
  at `f286e181765a380f44ac073f8d78a602cf295b9e`:
  - SideStore arm64 compile, Full compile, IPA validation: **passed**.
  - Debug unit tests: **passed**.
  - Release (SideStore) simulator smoke: **passed**.
  - Full quality gate: **failed** on seven unique UI journeys (each retried):
    Explorer measurement reveal, two `InterfaceJourneyTests` transitions, keyboard viewport,
    V68 maneuver preview pinch zoom, V7 radar marker and V7 transit fixture detail.
  - Diagnostic unverified IPA:
    [NovaMaps-SideStore-Diagnostic-UNVERIFIED](https://github.com/Brabal01/nova-maps-ios/actions/runs/47583001605/artifacts/15961731815)
    (`5,539,875` bytes).
- Targeted runs at `c9313a1` proved `InterfaceJourneyTests` and `V7LayerJourneyUITests` pass in
  isolation, so the full-run UI failures are order/resource-sensitive legacy simulator failures,
  not compile or unit regressions.

## Second Full Verification after UI stabilization

- Run [47633246707](https://github.com/Brabal01/nova-maps-ios/actions/runs/47633246707) at
  `4e5b79e87418e1e5a457af95c9ecf79e399d517b`.
- SideStore compile, Full compile, IPA validation, Debug unit tests, Release smoke and analyzer:
  passed.
- Quality gate: **failed** on five unique UI methods (each failed both iterations):
  1. `ExplorerSmokeTests.testMeasurementAndReturnToDetail`
  2. `RedesignJourneyTests.testKeyboardDoesNotCoverSearchListAndCloseRestoresDock`
  3. `V68ManeuverPreviewUITests.testManualZoomOutSurvivesGestureCompletionAndRecenterKeepsSelection`
  4. `V7LayerJourneyUITests.testRadarMarkersAreVisibleAndSelectableWithoutGuidance`
  5. `V7LayerJourneyUITests.testTransitStopDepartureAndTripUseProductionPresentation`
- The reset-state launch argument, keyboard clear wait and scene-state ignore reduced the previous
  seven failures to five. InterfaceJourneyTests now pass in the full run.
- V7 radar/transit still pass in an isolated targeted run but fail in the full suite, so their
  remaining defect is full-suite ordering/fixture lifecycle, not the compiled screen code.
- Diagnostic IPA:
  [NovaMaps-SideStore-Diagnostic-UNVERIFIED](https://github.com/Brabal01/nova-maps-ios/actions/runs/47633246707/artifacts/15984400405)
  (`5,540,168` bytes).
- Fast IPA at the same code SHA:
  [NovaMaps-SideStore-Fast](https://github.com/Brabal01/nova-maps-ios/actions/runs/47633229285/artifacts/15981196023)
  (`5,538,540` bytes), `UNVERIFIED — DEVICE TEST BUILD`, tests `NOT RUN`.

## Checks actually run in this session

- `git diff --check`: clean.
- Full working-tree diff reviewed after each slice.
- Localization parity script: EN 1,330 keys, CS 1,330 keys, 0 duplicate keys, 0 only-EN,
  0 only-CS.
- XCTest: NOT RUN (Windows host, no Xcode/simulator).
- SideStore Release build: NOT RUN.
- CI/IPA: NOT RUN.

## Next executable steps

1. Stabilize the seven full-suite UI failures in order: `ExplorerSmokeTests` measurement reveal,
   `InterfaceJourneyTests` keyboard/transition waits, `RedesignJourneyTests` keyboard inset,
   `V68ManeuverPreviewUITests` pinch zoom, then V7 radar/transit full-suite fixture ordering.
2. Re-run the complete Full Verification with all three suites enabled and empty `test_filter`.
3. Consolidate the remaining duplicate layers surface (C) only after the simulator pass confirms the
   current floating panel behavior.
4. Provider live qualification (PROVIDER-001), physical iPhone acceptance (DIST-001) and operator
   consent remain external. No new service was assumed.

