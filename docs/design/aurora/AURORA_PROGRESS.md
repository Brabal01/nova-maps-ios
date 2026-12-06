# Nova Maps — Aurora UI Progress Log

- **Date**: 2026-12-06
- **Branch**: `feature/aurora-ui-complete-redesign` (branched from V7 baseline `feature/v7-radar-engine-public-transport` at `7bf6c4b6b91478430727ec39de1f01d7e9c7faa2`)
- **Version / Build**: `3.0.0 (53)`
- **Compiled Code SHA**: `7ee51ab113c7d93299c48621d298d3bc75463df0`
- **Baseline V7 CI Status (Audit M0)**:
  - Build 52 Fast IPA (`7bf6c4b`): [Run 47707225511](https://github.com/Brabal01/nova-maps-ios/actions/runs/47707225511) — succeeded (`UNVERIFIED — DEVICE TEST BUILD`, artifact `16011826577`).
  - Build 52 Full Verification (`7bf6c4b`): [Run 47707226228](https://github.com/Brabal01/nova-maps-ios/actions/runs/47707226228) — `completed / failure` at `Enforce Full Verification Quality Gate` (arm64 build, Debug tests, Release smoke, and screenshot export passed; screenshot upload skipped and quality gate withheld Verified IPA).

## Completed in Build 53 (`7ee51ab`)

1. **M0 — Audit & Baseline**: Verified remote branch, CI history, all 10 local reference PNGs (`docs/design/references/owner-map-redesign/01..10`, kept untracked pending publication clearance), and confirmed exact root causes in `InteractivePanel.swift`, `ExplorerView.swift`, `NavigationScreen.swift`, `RouteOverlayManager.swift`, and `NavigationMap.swift`.
2. **M1 — Aurora Design System (`ed02f67`)**: Aligned `NovaPalette` light/dark surfaces and text roles (`#F8F7FC`/`#0A1327`, `#FFFFFF`/`#14233F`, `#F0F2FC`/`#192C4A`, `#10132D`/`#F5F7FF`, `#505477`/`#B7C7E4`), added deterministic `AuroraContrast` WCAG 2.1 ratio helper, added fixed-height `NovaSkeletonRow` and non-blocking `AuroraQuickGuideView`, bumped `project.yml` and `SettingsView.swift` to `3.0.0 (53)`, and verified 100% EN/CS localization parity (`1,459 / 1,459` keys, `0` duplicates, `0` syntax errors).
3. **M2 — P0 Continuous Bottom & Top Panel (`9fbd416`)**:
   - Replaced dual `@GestureState` commit logic in `Sources/Design/InteractivePanel.swift` with a single-owner `PanelDragSession` state machine stored in `@State`, plus `@GestureState` cancellation watchdog.
   - Added scroll-to-panel handoff origin rebasing (`scrollOffsetY <= 1`) and `.scrollDisabled(dragSession.isDraggingPanel)` to eliminate jump and simultaneous double-motion.
   - Separated non-animated `onDragCommit(preset, position)` from preset `onSelection`, fixing the `ExplorerView.resize` and `NavigationScreen.setDrawerExpanded` bug that wiped `freePosition = nil` and animated back to detents.
   - Wired top-anchored Light Search settled height into `ExplorerView.effectiveTopInset`, guarded `NavigationScreen.drawerHeight` geometry updates during drag, added `NovaSignposts.panel`, and added `"Expand panel"` / `"Collapse panel"` VoiceOver actions on `PanelHandle`.
4. **M6 & M7 — P0 Solid Blue Walking Line & Rotating Directional Arrow (`9fbd416`)**:
   - Removed `[1, 13]` dash pattern from `.walking` in `Sources/Map/RouteOverlayManager.swift` so walking routes and active transit walking legs draw a continuous solid Aurora blue polyline with rounded caps/joins and high-contrast casing.
   - Replaced `figure.walk` substitution and identity-transform freeze in `NavigationMapPinView` (`Sources/Map/NavigationMap.swift`) with the standard directional arrow (`location.north.fill`) rotating smoothly on both walking and active transit walking legs (`NavigationScreen.swift`).
   - Added `NavigationCameraController.resolvedPinBearing(...)` for stationary pedestrian compass orientation without moving position or triggering reroute.
5. **M3, M4, M5, M8 — P0 Expanded Validated Waze Destination Handoff (`9fbd416`)**:
   - Extracted shared `Sources/Routing/WazeHandoff.swift` (`https://waze.com/ul?ll=lat,lon&navigate=yes&utm_source=nova_maps_ios`, POSIX decimal dot, strict coordinate bounds, multi-stop final-destination disclosure, zero user location/history/geometry transmission).
   - Wired into Place Detail (`PlaceDetailView.swift`), Driving Route Preview (`RoutePreviewViews.swift`), Saved Place menu (`SavedPlacesView.swift`), and Active Driving drawer (`NavigationScreen.swift`, preserving active Nova Maps navigation on return).
6. **M3, M9, M10 — Skeletons & Optional Quick Guide (`ed02f67`)**:
   - Added fixed-height `NovaSkeletonRow` loading placeholders to `SearchContents.swift` and optional `AuroraQuickGuideView` entry in `SettingsView.swift`.
7. **Tests Added & Updated (`7ee51ab`)**:
   - Updated `Tests/V63NavigationAndRenderingTests.swift` and `UITests/RedesignJourneyTests.swift` for continuous solid walking lines.
   - Added `Tests/AuroraPanelAndWazeTests.swift` covering panel 17/43/71% release (`<= 2 pt`), 20-cycle zero drift, top-anchor inversion, scroll handoff rebase, degenerate bounds, solid walking polylines (standard + hybrid), rotating walking arrow + stationary compass, Waze POSIX URL + multi-stop flag, and WCAG 2.1 contrast ratios.

## CI / Artifact Record (Build 53)

- **Fast IPA Build**: [Run 47713919710](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710) — **completed / success** on `xcode-27` for `7ee51ab113c7d93299c48621d298d3bc75463df0`.
- **Artifact**: [NovaMaps-SideStore-Fast (ID 16015145169)](https://github.com/Brabal01/nova-maps-ios/actions/runs/47713919710/artifacts/16015145169) — `6,290,432` bytes, ZIP digest `sha256:81be0666cea88c49ec82b10b3b8a4f670e898d254840879bf98df94a1c85396a`.
- **Verification Label**: `UNVERIFIED — DEVICE TEST BUILD` (automated unit/UI/Release smoke tests **NOT RUN** in Fast IPA Build).
- **Full Verification**: Pending manual `workflow_dispatch` on branch `feature/aurora-ui-complete-redesign` (`run_unit_tests=true`, `run_ui_tests=true`, `run_release_smoke=true`, `test_filter=""`, `guidance_smoke_only=false`).

## Open Blockers & Next Steps

1. **Dispatch Full Verification** on `feature/aurora-ui-complete-redesign` to execute `AuroraPanelAndWazeTests`, `V63NavigationAndRenderingTests`, full Debug unit/UI suites, Release smoke tests, and screenshot exports to promote build 53 to `NovaMaps-SideStore-Verified`.
2. **Physical iPhone 14 Checklist**: Install build 53 via SideStore over an existing build (after backing up saved places), verify P0 continuous panel drag/release/scroll handoff, solid blue walking line + rotating arrow (walking & transit walking), Waze handoff in all 4 contexts, and 30-minute guidance soak / Instruments frame profiling (`AURORA_TEST_PLAN.md`).
3. **Documented External / Policy Blockers (Not Shipping Unverified)**:
   - Screen #15 Live vehicle positions: requires authorized regional GTFS-RT `VehiclePositions` provider feed.
   - In-app Waze live alerts/traffic: requires partner authorization and secure non-embedded credential delivery; official Waze destination handoff is live.
   - Screens #61–65 Live Activities & Dynamic Island: deferred to V11 per `AGENTS.md`.
   - Screens #67–70 WidgetKit extensions & CarPlay: require separate signed extensions / Apple CarPlay navigation entitlement outside the entitlement-free SideStore IPA.
