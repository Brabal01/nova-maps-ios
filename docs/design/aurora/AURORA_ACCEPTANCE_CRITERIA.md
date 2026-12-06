# Nova Maps — Aurora Acceptance Criteria

## 1. P0 Release Gates

### Gate 1 — Continuous Bottom & Top Panel (M2, Screens 01/11/22/31/33/35)
- Dragging from any starting height to 17%, 43%, or 71% of the valid detent span and releasing settles within `<= 2.0 pt` of the last displayed edge (verified to `<= 0.01 pt` in `AuroraPanelAndWazeTests.testPanelReleaseHoldsArbitraryHeightsWithinTwoPoints`).
- 20 consecutive drag-and-release cycles without context change exhibit zero cumulative drift (`testTwentyConsecutivePanelCyclesHaveZeroCumulativeDrift`).
- Top-anchored Light Search card (R10) inverts drag direction cleanly and reports its settled height for live map top inset (`testTopAnchoredPanelInvertsDragDirectionCleanly`).
- Dragging inside a scrolled `ScrollView` prioritizes list scroll while `scrollOffsetY > 1 pt`, rebases origin at `scrollOffsetY <= 1 pt` with zero jump, disables simultaneous scroll during panel drag, and cancels cleanly if `scrollID` changes mid-drag (`testScrollHandoffRebasesOriginWithoutJumpAndRespectsScrolledList`).
- Re-grabbing immediately after release continues from the settled height with zero camera identity reset.
- VoiceOver exposes `accessibilityAdjustableAction` plus `"Expand panel"` and `"Collapse panel"`.

### Gate 2 — Solid Blue Walking Route & Standard Directional Arrow (M6/M7, Screens 13/22/23)
- Active `.walking` routes — both standalone walking guidance and active walking legs inside Public Transit — render a continuous solid blue polyline (`lineDashPattern == nil`, rounded caps & joins) with contrasting casing across standard, dark, satellite, and hybrid basemaps (`V63NavigationAndRenderingTests.testSelectedRouteUsesSolidBlueFillAndContinuousWalkingLine`, `AuroraPanelAndWazeTests.testWalkingRouteIsSolidContinuousAcrossStandardAndHybridStyles`).
- Active walking navigation position renders the standard directional arrow (`location.north.fill`) and rotates with travel heading or stationary pedestrian compass without freezing to `.identity` (`testWalkingNavigationPinUsesDirectionalArrowAndRotatesWithHeading`).
- Map camera heading is subtracted exactly once (`NavigationMath.delta(map.camera.heading, pin.bearing)`).
- Walking HUD preserves R09 hierarchy without driving lane strips or driving speed limits.

### Gate 3 — Validated Waze Destination Handoff & Honest Data Policy (M3/M4/M5/M8, Screens 06/35/53)
- `WazeHandoff.navigationURL(for:)` constructs `https://waze.com/ul?ll=<lat>,<lon>&navigate=yes&utm_source=nova_maps_ios` with POSIX `.` decimal separators regardless of device locale, rejects invalid/non-finite coordinates, and never transmits user location, search history, or Nova Maps route geometry (`testWazeHandoffURLValidationPosixFormattingAndMultiStopNotice`).
- Accessible from Place Detail, Driving Route Preview, Saved Place actions, and Active Driving drawer.
- Multi-stop itineraries explicitly state that only the final destination is handed off and Waze calculates its own route; returning from Waze leaves active Nova Maps guidance intact.
- Zero unauthorized Waze scraping or GPL-3.0 Kite code exists in the repository.

### Gate 4 — Aurora Design System, Localization & Release Safety (M1/M9/M10/M12)
- WCAG 2.1 contrast verified automatically (`testAuroraPaletteMeetsWCAGContrastInLightAndDarkModes`): `>= 7:1` primary text, `>= 4.5:1` secondary text and CTA foregrounds.
- 100% EN/CS localization parity (`Resources/en.lproj/Localizable.strings` and `Resources/cs.lproj/Localizable.strings`: 1,459 matching keys, 0 duplicates, 0 syntax errors).
- SideStore Release IPA compiles for `arm64`, passes `scripts/validate-ipa.py`, contains zero Debug fixtures/simulation triggers, and requires no special Apple entitlements.
