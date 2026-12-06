# Nova Maps — Aurora Design System

This document defines the unified Aurora visual tokens, adaptive light/dark palette, typography, spacing, motion, haptics, accessibility rules, and iOS 18 surface fallbacks implemented in `Sources/Design/DesignSystem.swift`, `Sources/Design/NovaBrandChrome.swift`, and `Sources/Presentation/DesignSystem/SharedComponents.swift`.

## 1. Semantic Color Tokens

Light mode is anchored to owner references R01, R02, R03, R09, and R10; dark mode adapts the exact same product architecture to the deep-navy ink palette of R04, R05, R06, R07, and R08.

| Token (`NovaPalette`) | Light Mode | Dark Mode | Role |
|---|---|---|---|
| `canvas` | `#F8F7FC` | `#0A1327` | Root non-map canvas and aurora veil base |
| `panel` / `cardSolid` | `#FFFFFF` | `#14233F` | Primary draggable sheets, opaque modal sheets |
| `panelGradientEnd` | `#FFFFFF` | `#202855` | Lower ink tint of dark panel gradient |
| `card` | `#F0F2FC` | `#192C4A` | Inner cards, grouped setting rows, secondary pills |
| `cardElevated` | `#FFFFFF` | `#203654` | Elevated controls inside panels and banners |
| `textPrimary` | `#10132D` | `#F5F7FF` | Primary titles, maneuvers, list headings |
| `textSecondary` | `#505477` | `#B7C7E4` | Subtitles, metadata, secondary labels |
| `accent` | `#0648F6` | `#40DAF7` | Primary interactive highlight, active icons |
| `accentViolet` | `#5430EB` | `#9D8AF8` | Brand violet companion for gradients and badges |
| `actionFill` | `#0648F6` | `#0051D9` | Solid fallback under white primary CTA text |
| `actionForeground` | `#FFFFFF` | `#FFFFFF` | Primary CTA and maneuver banner text |
| `mintAccent` | `#007D65` | `#32F5D0` | Transit active accent, dark-mode toggles |
| `mintBright` / `mintOnFill` | `#36EE9D` / `#071B29` | `#36EE9D` / `#071B29` | Luminous dark-mode mint fills with high-contrast dark ink |
| `favoritePink` | `#E80070` | `#FF68B2` | Favorites, destination pins, arrival marker |
| `cyanEdge` | `#40DAF7` | `#40DAF7` | Luminous dark-mode border highlight on active surfaces |
| `positive` / `warning` / `critical` | `#007D65` / `systemOrange` / `systemRed` | `#32F5D0` / `systemOrange` / `systemRed` | Status accents (always paired with text or symbol) |

## 2. WCAG 2.1 Contrast Verification

`AuroraContrast` in `Sources/Design/DesignSystem.swift` computes deterministic WCAG 2.1 relative luminance and contrast ratios. Automated unit coverage in `Tests/AuroraPanelAndWazeTests.swift` (`testAuroraPaletteMeetsWCAGContrastInLightAndDarkModes`) enforces:

- `textPrimary` on `panel` and `card` (light & dark): `>= 7.0:1` (AAA)
- `textSecondary` on `panel` (light & dark): `>= 4.5:1` (AA; measured `~7.3:1` light, `~8.8:1` dark)
- `actionForeground` (`#FFFFFF`) on `actionFill` (light & dark): `>= 4.5:1` (AA; measured `~6.4:1` light, `~6.6:1` dark)
- `mintOnFill` (`#071B29`) on `mintBright` (`#36EE9D`): `>= 8.0:1` (AAA; measured `~12.3:1`)

Color never conveys meaning alone: every traffic state, radar alert, opening status, transit delay, and mode pill pairs color with a localized label or recognizable SF Symbol.

## 3. Typography & Tabular Numerals

- Uses system San Francisco styles paired with `@ScaledMetric` for brand chrome (`NovaBrandHeader`).
- Durations, distances, speeds, arrival clocks, stop countdowns, and result counts use `.monospacedDigit()`.
- Dynamic Type scales through Accessibility sizes: `TransportModePillRow` switches from a 4-pill horizontal row to a 2x2 grid; `lightCategoryTileStrip` adapts to an adaptive grid; maneuver instructions relax line limits under accessibility sizes.

## 4. Layout, Hit Targets & Surfaces

- Base scale (`NovaLayout`): tap target `44 pt`, gutter `14 pt`, spacing `12 pt`, card radius `20 pt`, panel radius `28 pt`, pill radius `999 pt`.
- Floating map rail buttons (`MapRightControlStack`) use `48 pt` circles; search capsule minimum height `52 pt`; primary CTA minimum height `54 pt`.
- **Top Aurora Veil (`NovaAuroraTopVeil`)**: static 3-layer gradient confined to the top ~20% of the viewport with `.allowsHitTesting(false)`, never invalidated by GPS ticks or map pans. Under **Reduce Transparency**, collapses to an opaque canvas gradient.
- **iOS 18 Surface Fallback**: `novaGlassSheet`, `novaGlassPill`, `novaGlassCircle`, `novaGlassCard`, and `novaSurface` render clean opaque/high-contrast Aurora fills under `accessibilityReduceTransparency` or `colorSchemeContrast == .increased` while keeping full iOS 18 compatibility without requiring iOS-26-only glass APIs.

## 5. Motion, Haptics & Component Inventory

- Standard transitions use `.snappy(duration: 0.24–0.28)` and collapse to `nil` when `accessibilityReduceMotion` is enabled.
- Continuous panel dragging executes with `Transaction(animation: nil)` (`disablesAnimations = true`) and zero per-tick haptics.
- `NovaHaptics` fires only on discrete selections, confirmations, and arrivals, gated by `MapSettings.haptics`.
- Shared primitives: `NovaPrimaryActionStyle`, `NovaMintActionStyle`, `NovaNotice`, `NovaIconButton`, `NovaPressButtonStyle`, `NovaPanelHeader`, `NovaStatusBanner`, `NovaSkeletonRow`, `AuroraQuickGuideView`, `NovaBrandHeader`, `TransportModePillRow`, `MapRightControlStack`, `NovaBottomTabBar`.
