# Nova Maps — Aurora Test Plan

## 1. Environments & Configurations

- **CI macOS Runner**: GitHub Actions `xcode-27` (`/Applications/Xcode_27.2.app`), deployment target iOS 18.0.
- **Fast IPA Build (`.github/workflows/fast-ipa.yml`)**: Automatic on push to `feature/**`. Compiles `arm64` Release (`SideStore`), packages and validates IPA (`UNVERIFIED — DEVICE TEST BUILD`, automated tests `NOT RUN`).
- **Full Verification (`.github/workflows/full-verification.yml`)**: Manual `workflow_dispatch` with `run_unit_tests=true`, `run_ui_tests=true`, `run_release_smoke=true`, empty `test_filter`, `guidance_smoke_only=false`. Sole workflow producing `NovaMaps-SideStore-Verified`.
- **Physical Device Gate**: iPhone 14 (iOS 18+) installed via SideStore over an existing build (update preservation check) plus field driving/walking/transit verification.

## 2. Automated Test Suites

| Layer | Suite / File | Covered Contracts |
|---|---|---|
| Unit — Aurora P0 | `Tests/AuroraPanelAndWazeTests.swift` | Panel 17/43/71% settle <= 2 pt, 20-cycle zero drift, top-anchor inversion, scroll handoff rebase, degenerate bounds, solid walking line (standard + hybrid), rotating walking directional arrow + stationary compass, Waze POSIX URL + multi-stop flag, WCAG 2.1 contrast |
| Unit — Navigation & Rendering | `Tests/V63NavigationAndRenderingTests.swift` | Solid driving + continuous solid walking polyline, recenter coalescing, compass orientation, heading cone wraparound, maneuver preview auto-return |
| Unit — Search, Radar, Transit, Persistence | `Tests/SearchJourneyTests.swift`, `Tests/Build50SearchIntegrityTests.swift`, `Tests/V7RadarEngineTests.swift`, `Tests/V7TransitFoundationTests.swift`, `Tests/PersistenceSafetyAndImportTests.swift`, `Tests/V69LifecycleRecoveryTests.swift` | Hybrid search single-commit, independent radar map/audio, transit schedule & timeline, safe schema v2 backup/restore, transactional lifecycle recovery |
| UI — Reference & Journey Suite | `UITests/RedesignJourneyTests.swift`, `UITests/V66CategorySearchUITests.swift`, `UITests/V68ManeuverPreviewUITests.swift`, `UITests/V7LayerJourneyUITests.swift`, `UITests/V8EndToEndJourneyTests.swift` | R01–R10 light/dark captures, keyboard/scroll geometry, layers round-trip, driving/walking/cycling/transit journeys |
| Release Smoke | `UITests/ReleaseSmokeTests.swift` | Zero Debug fixtures, cold launch live map, coordinate search, layers, library, settings without simulation leaks |

## 3. Physical iPhone 14 Verification Checklist

1. **Install / Update Preservation**: Back up saved places first, install build 54 over build 53 via SideStore, verify Favorites, Home/Work, Collections, Route Library, Settings, and Radar consent persist intact.
2. **P0 Panel Gesture Recording**: On Home, Dark Search, Light Search (R10 top anchor), Place Detail, and Active Navigation ETA drawer: slowly drag to ~17%, ~43%, and ~71% and release (confirm zero snap-back or camera reset); scroll a long results list down, then pull past top to collapse (confirm zero jump); test keyboard open/dismiss and VoiceOver Expand/Collapse actions.
3. **P0 Walking Solid Line & Arrow**: Start a real walking route and a transit route with an initial walking leg; verify continuous solid blue line on Standard, Dark, and Hybrid styles; verify directional arrow rotates smoothly while standing and while walking around a corner.
4. **P0 Waze Handoff**: Tap `Open in Waze` from Place Detail, Driving Route Preview (single-stop and multi-stop), Saved Place menu, and Active Driving drawer; verify Waze opens with exact destination (or web fallback if uninstalled) and returning to Nova Maps preserves active guidance.
5. **Performance Baseline (Instruments)**: Measure steady-state 60 Hz panel drag (`p95 <= 20 ms`, zero hitch `> 100 ms`), verify zero extra `MKMapView` allocations during drag, and run a 30-minute active guidance soak test.
