# Nova Maps — Aurora Implementation Plan (M0–M12)

## Milestone Execution Summary

| Milestone | Scope | Primary Files | Status (Build 53) |
|---|---|---|---|
| **M0** | Audit & baseline (`7bf6c4b`, build 52, CI runs `47707225511` / `47707226228`, 10 references verified) | `project.yml`, workflows, `docs/design/aurora/` | Completed |
| **M1** | Aurora Design System tokens, WCAG contrast helper, skeletons, EN/CS parity | `DesignSystem.swift`, `NovaBrandChrome.swift`, `SharedComponents.swift`, `Localizable.strings` | Completed (unit contrast test added) |
| **M2** | P0 Continuous bottom/top panel rewrite (`PanelDragSession`, scroll rebase, non-animated `onDragCommit`, top-anchor inset, VoiceOver actions) | `InteractivePanel.swift`, `ExplorerView.swift`, `NavigationScreen.swift`, `MapControls.swift`, `NovaSignposts.swift` | Completed (unit tests added; physical iPhone 14 video pending) |
| **M3** | Search & Place Detail (loading skeletons, Waze handoff integration, preserved single-commit & batch identity) | `SearchContents.swift`, `PlaceDetailView.swift` | Completed |
| **M4** | Route planning & alternatives (R02 vertical cards, driving Waze handoff with multi-stop disclosure) | `RoutePreviewViews.swift`, `RoutePlannerPanel.swift` | Completed |
| **M5** | Driving guidance, traffic & Waze (`WazeHandoff` shared validated builder in detail, preview, saved places, active driving drawer; radar map independence preserved) | `WazeHandoff.swift`, `NavigationScreen.swift`, `RoutePreviewViews.swift`, `SavedPlacesView.swift`, `PlaceDetailView.swift` | Completed (in-app Waze data provider honestly blocked pending partner auth) |
| **M6** | P0 Walking solid blue line & rotating directional arrow (`location.north.fill`) + stationary pedestrian compass bearing | `RouteOverlayManager.swift`, `NavigationMap.swift`, `NavigationScreen.swift`, `V63NavigationAndRenderingTests.swift` | Completed (unit tests updated & expanded) |
| **M7** | Public transit walking legs inherit solid blue line + directional arrow; schedule/timeline/boards retained | `NavigationScreen.swift`, `TransitNavigationView.swift` | Completed for base; #15 live vehicles blocked pending authorized GTFS-RT `VehiclePositions` feed |
| **M8** | Library, custom collections, map view, import/export, backup/restore + saved pin Waze handoff | `SavedPlacesView.swift`, `LibraryExperience.swift`, `LocalLibrary.swift` | Completed |
| **M9** | Settings (R07 grouped layout, build 53 metadata, Quick guide entry, live handlers) | `SettingsView.swift`, `project.yml` | Completed |
| **M10** | Non-blocking Quick guide, stable search loading skeletons, preserved offline/GPS/reroute/recovery flows | `SharedComponents.swift`, `SearchContents.swift`, `SettingsView.swift` | Completed |
| **M11** | System Integration ADR & capability matrix (V11 Live Activities/Dynamic Island, WidgetKit, CarPlay entitlements) | Below + `AURORA_SCREEN_CATALOG.md` | Documented & honestly gated; main SideStore IPA remains entitlement-free |
| **M12** | CI arm64 Release build, IPA validation, Full Verification & physical iPhone 14 checklist | `.github/workflows/fast-ipa.yml`, `AURORA_PROGRESS.md`, `HANDOVER.md`, `CHANGELOG.md`, `docs/PROJECT_STATUS.md` | In progress (CI running on `feature/aurora-ui-complete-redesign`) |

## M11 — System Integrations ADR & Capability Matrix

| Capability | Requirements | Current Target (`project.yml`) | Policy & Rollout Decision |
|---|---|---|---|
| **Background Driving/Walking Navigation** (#66 core) | `UIBackgroundModes: location, audio` (already present) | Included in `NovaMaps` SideStore IPA | Active and supported without extra entitlements. Free Drive stays foreground-only; no silent audio keep-alive. |
| **Live Activities & Dynamic Island** (#61–65) | Separate WidgetKit Extension target, `NSSupportsLiveActivities`, ActivityKit signing, iPhone 14 Pro+ for Dynamic Island | Not present in `project.yml` | **Deferred to V11** per `AGENTS.md`. Never fabricate Debug preview claims or break SideStore sideloading. |
| **Home Screen Widgets** (#67–68) | Separate WidgetKit Extension target, App Group container (`group.cz.novamaps.ios`), matching team provisioning | Not present in `project.yml` | **Blocked for entitlement-free SideStore IPA**. Requires separate signed distribution profile / opt-in target verified on SideStore/LiveContainer before enabling. |
| **CarPlay Navigation & Dashboard** (#69–70) | Apple-approved `com.apple.developer.carplay-navigation` entitlement, CarPlay scene delegate, signed profile | Not present in `project.yml` | **Blocked** pending Apple CarPlay navigation entitlement approval and simulator/vehicle verification. |

## Versioning Decision

- Baseline V7 branch (`feature/v7-radar-engine-public-transport` at `7bf6c4b`) remains untouched at `3.0.0 (52)`.
- Aurora UI branch (`feature/aurora-ui-complete-redesign`) advances `CURRENT_PROJECT_VERSION` to `53` (`3.0.0 (53)`) in `project.yml` and `SettingsView.swift`.
