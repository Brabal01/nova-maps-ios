# Nova Maps — Aurora UI Specification

## 1. Navigation & Context Ownership

`ExplorerView` coordinates explorer contexts through `ExplorerPresentation` (`browse`, `search`, `place`, `measurement`), modal destinations through `SheetCoordinator` (at most one active modal sheet with monotonic generation gating), route planning through `RouteFlow` / `RoutePlanningSession`, and active guidance through `NavigationSession` / `NavigationScreen`.

Non-map roots (`SettingsView`, `LibraryExperience`) host `NovaBottomTabBar` (`Map`, `Search`, `Saved places`, `Settings`). Active route preview and active guidance deliberately omit a permanent second tab bar so the live map and primary maneuver/ETA surfaces keep full vertical clarity.

## 2. P0 Continuous Panel Interaction Contract

Implemented in `Sources/Design/InteractivePanel.swift` (`PanelDragSession`, `PanelDrag`, `InteractivePanel`) and integrated into `ExplorerView.swift` and `NavigationScreen.swift`:

1. **Single Authoritative State Machine**: `PanelDragSession` tracks `.idle`, `.resolving`, `.draggingPanel`, `.scrolling`, and `.cancelled` in `@State` (never relying on `@GestureState` inside `.onEnded`, which resets prior to gesture end and previously dropped releases). A dedicated `@GestureState private var isGestureActive` detects system-level gesture cancellation without interfering with normal commits.
2. **Arbitrary Resting Height**: On release, `InteractivePanel` commits the exact last rendered height via `onDragCommit(preset, position)` inside a non-animated `Transaction(animation: nil)`. Neither `ExplorerView.commitPanelDrag` nor `NavigationScreen.commitDrawerDrag` resets `freePanelPosition` / `freeDrawerPosition` or triggers velocity/nearest-detent snapping.
3. **Scroll-to-Panel Handoff Without Jump**: Scroll position is tracked continuously as `scrollOffsetY: CGFloat` (`contentOffset.y + contentInsets.top`). While scrolled down (`> 1 pt`), drags stay in `.scrolling`. When the list reaches top and drags in the collapse direction, `PanelDragSession` transitions to `.draggingPanel`, rebases `originY` to the exact handoff `locationY` (zero consumed-scroll jump), and disables scroll movement (`scrollDisabled(dragSession.isDraggingPanel)`) until release so double-motion cannot occur.
4. **Top & Bottom Anchors**: Bottom sheets (`.bottom`: Home, Dark Search, Place Detail, Route Preview, Navigation ETA drawer) expand upward; Light Search Results (`.top`, Reference R10) expands downward and reports its settled height to `ExplorerView.topLightSearchPanelHeight` for live map top-inset framing.
5. **Camera Isolation**: Map insets update only on settled height; continuous drag commits with `freePanelPosition != nil` do not trigger unsolicited route overview or selection reframes.
6. **Accessibility**: `PanelHandle` provides `accessibilityAdjustableAction` plus named `"Expand panel"` and `"Collapse panel"` VoiceOver actions.

## 3. Reference Alignment & Explicit Deviations

All 10 owner references (`docs/design/references/owner-map-redesign/01..10`, kept local and untracked pending publication clearance) were audited at full resolution:

| Ref | Target Surface | Production Alignment & Justified Deviations |
|---|---|---|
| R01 | Light Home | Matches aurora veil, brand header, white search capsule, right map rail, 4-mode pill row, favorites carousel, recent places, search-area CTA. Demo weather pill and unverified mic icon are omitted until authorized providers/entitlements exist. |
| R02 | Light Route Preview | Matches back + origin/destination card with swap, primary solid blue route, dashed lavender alternatives with ETA bubbles, vertical route cards, and full-width `Start` CTA. |
| R03 / R08 | Driving Guidance (Light / Dark) | Matches gradient maneuver banner, verified lane strip, `Then` pill, right-side speed limit & speed readout, solid route corridor, directional arrow, and bottom ETA card. |
| R04 | Transit Guidance (Dark & Light) | Matches teal/mint boarding/riding banner, mode context bar, status bar with `Route details`, colored transit legs, and compact stop timeline. Live vehicle markers remain explicitly blocked until an authorized `VehiclePositions` feed is approved. |
| R05 / R10 | Search Results (Dark / Light) | One shared `SearchEngine` batch driving two adaptive layouts: bottom navy sheet with capsules in dark mode (R05) and top-anchored white results card with tall category tiles over live map in light mode (R10). |
| R06 | Place Detail | Matches preserved search/category chrome, gallery when provenance-backed photos exist, address + share, verified opening hours, adaptive primary CTA (`NovaMintActionStyle`), save, Look Around, and `Overview / Photos / More` tabs. Unverified reviews/ratings are never fabricated. |
| R07 | Settings | Matches brand + back + large title, grouped Navigation, Traffic, Map (3 visual tiles), Units (`km`/`mi` + System), Appearance, Providers, Diagnostics, Quick guide, and bottom tab bar. |
| R09 | Walking Guidance | **Intentional functional override per owner requirement**: preserves R09 HUD hierarchy (walking icon in banner, `Then` pill, no lane strip, no driving speed limit) while rendering a **continuous solid blue polyline** (no dashes) and the **standard directional navigation arrow** (`location.north.fill`) rotating smoothly with travel/compass heading. The same solid line and directional arrow apply to active walking legs inside Public Transit. |

## 4. Waze Handoff vs. Nova Maps Traffic & Radar Boundary

- **Waze Destination Handoff (`Sources/Routing/WazeHandoff.swift`)**: Official HTTPS Universal Link (`https://waze.com/ul?ll=lat,lon&navigate=yes&utm_source=nova_maps_ios`) validated with POSIX dot-decimal formatting and coordinate range checks. Available in Place Detail, Driving Route Preview, Saved Place actions, and the Active Driving drawer. Multi-stop routes explicitly disclose that only the final destination is handed off and Waze computes its own route; active Nova Maps guidance stays running on return.
- **No Unauthorized Waze Data**: Undocumented Waze feeds and GPL-3.0 Kite scraping paths are excluded. In-app Waze partner traffic/alerts remain blocked until documented partner authorization and secure credential distribution exist.
- **Nova Maps Traffic & Radar**: Independent radar map consent and visibility remain decoupled from warning categories and audio alerts (`RadarLayerStore`). Unknown camera direction remains map-only; busy audio stays pending rather than being consumed.
