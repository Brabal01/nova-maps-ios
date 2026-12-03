# Nova Maps agent guide

- V6.1 Foundation & Release Safety lives on `feature/v6-1-foundation-release-safety` (branched from `feature/v6-google-places-smart-search-traffic` at `b5e82b2`). Review [docs/V6_1_FOUNDATION_RELEASE_SAFETY.md](docs/V6_1_FOUNDATION_RELEASE_SAFETY.md), [HANDOVER.md](HANDOVER.md), [ROADMAP.md](ROADMAP.md), [docs/DATA_LICENSING.md](docs/DATA_LICENSING.md), and [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) before changing persistence, import/export, POI enrichment, or CI/CD.
- V6 Integrated Traffic Rendering, Keyless Hybrid Search & Smart Saved Places lives on `feature/v6-google-places-smart-search-traffic` (branched from `feature/v5-2-route-rendering-premium-ui-performance` at `0ae8c5b`). Review [HANDOVER.md](HANDOVER.md), [docs/DATA_LICENSING.md](docs/DATA_LICENSING.md), [docs/V7_PUBLIC_TRANSPORT_READINESS.md](docs/V7_PUBLIC_TRANSPORT_READINESS.md), and [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) before changing search, traffic, saved places, or UI.
- V5.2 Route Rendering, Premium UI 2.0, Performance & Stability lives on `feature/v5-2-route-rendering-premium-ui-performance` (branched from `feature/v5-1-pure-ui-redesign` at `1d5be07`). Review [HANDOVER.md](HANDOVER.md), [docs/V5_1_UI_REDESIGN.md](docs/V5_1_UI_REDESIGN.md), [docs/V6_GOOGLE_PLACES_READINESS.md](docs/V6_GOOGLE_PLACES_READINESS.md), [docs/ROUTING_ARCHITECTURE.md](docs/ROUTING_ARCHITECTURE.md), and [docs/UI_STATE_MATRIX.md](docs/UI_STATE_MATRIX.md) before changing routing, navigation, rendering, or UI.

## V5.1

V5.1 interface work uses `feature/v5-1-pure-ui-redesign`. Read [the V5.1 review](docs/V5_1_UI_REDESIGN.md) before changing a map viewport or panel.

- V5 Routing, Navigation Engine & UI/UX Reconstruction lives on `feature/v5-ui-ux-overhaul` (branched from `feature/v4-1-navigation-accuracy` at `88f7e7f`). Review [HANDOVER.md](HANDOVER.md), [docs/ROUTING_ARCHITECTURE.md](docs/ROUTING_ARCHITECTURE.md), [docs/ROUTING_PROVIDER_MATRIX.md](docs/ROUTING_PROVIDER_MATRIX.md), and [docs/UI_STATE_MATRIX.md](docs/UI_STATE_MATRIX.md) before changing routing, navigation, or UI.
- Never mix geometry from one routing provider with maneuver steps from another. Keep Apple route context and independent road data isolated. Review [data licensing](docs/DATA_LICENSING.md) before extending cross-provider use.

Read [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) before making changes. Use [ARCHITECTURE.md](ARCHITECTURE.md) for module ownership and [BUILD.md](BUILD.md) for build entry points.

- Track simulator and physical device checks in the project status.
- Write source identifiers, source comments and technical documentation in English. Maintain Czech and English app localization together.
- Use public APIs and real provider results. Confirm relevant terms and entitlements before adding a service, dataset or integration.
- Keep the SideStore target viable without special entitlements. Avoid new dependencies unless they solve a concrete requirement.
- Run local checks before a remote build. Investigate the failing step or test from the GitHub Actions diagnostics before retrying.
- Update the status and changelog when verification changes. Commit coherent milestones in this repository only.
- Stack PR #4 on `feature/v3-ui-ux-redesign` while PR #3 remains open. Merge only with explicit owner approval.

## Interface rules for future milestones

- Read [design system](docs/DESIGN_SYSTEM.md) and [UI navigation flow](docs/UI_NAVIGATION_FLOW.md) before introducing UI. Reuse an existing component or context when it fits.
- Keep the map and its attribution visible. Show the controls relevant to the active context and retain the prior selection, draft, map position and query where applicable.
- Use adaptive system color roles, native controls, localized Czech and English text and clear loading, empty and error states. Pair status colors with text or a recognizable symbol.
- Provide accessible touch targets and labels, support Dynamic Type and honor Reduce Motion, contrast and transparency preferences. Use availability checks and keep the iOS 18 material fallback.
- Use visible labels for any synthetic data in Debug and compile UI-test providers out of Release. Present real provider fields and leave unsupported capabilities on the roadmap.
- Review [V3.2 visual direction](docs/V3_2_VISUAL_DIRECTION.md) when adding place, road or transit surfaces. Keep list rows and geographic markers tied to the same committed source batch. Treat autocomplete as a separate interaction.
