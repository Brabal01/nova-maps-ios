# Nova Maps agent guide

- **V6.4.1 Driving Renderer Recovery, Google Places Completion & Duplicate-Free Search** lives on `feature/v6-4-1-crash-google-places-completion` (branched from `feature/v6-4-routing-search-google-places` at `d56b57d`). Read [docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md](docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md) first. Route drawing must stay on native `MKPolylineRenderer`; the removed custom driving renderers must not return without new evidence and explicit owner approval.
- **V6.4 Routing Crash Fix, Search Recovery & Native Google Places** lives on `feature/v6-4-routing-search-google-places` (branched from `feature/v6-3-3-stability-search-experience` at `511c6f3`). Read [docs/V6_4_ROUTING_SEARCH_GOOGLE.md](docs/V6_4_ROUTING_SEARCH_GOOGLE.md) first; it holds the approved Grill Me decisions, the P0 crash trace, the checkpoint log and the exact next step.
- **V6.3 Search Experience 2.0 & Navigation Experience** lives on `feature/v6-3-search-experience-google-places` (branched from `feature/v6-2-global-traffic-route-rendering` at `bf2e93c`). Review [docs/FAST_IPA_BUILD.md](docs/FAST_IPA_BUILD.md), [docs/V6_3_NAVIGATION_HOTFIX.md](docs/V6_3_NAVIGATION_HOTFIX.md), [docs/USER_LOCATION_INDICATOR.md](docs/USER_LOCATION_INDICATOR.md), [docs/PEDESTRIAN_MAP_MATCHING.md](docs/PEDESTRIAN_MAP_MATCHING.md), [docs/MANEUVER_PREVIEW.md](docs/MANEUVER_PREVIEW.md), [docs/V6_3_SEARCH_EXPERIENCE.md](docs/V6_3_SEARCH_EXPERIENCE.md), and [docs/GOOGLE_PLACES_INTEGRATION_POLICY.md](docs/GOOGLE_PLACES_INTEGRATION_POLICY.md).
- **Permanent CI/CD Rule (V6.3+):** `Fast IPA Build` (`.github/workflows/fast-ipa.yml`) is the default automatic workflow on pushes to `feature/**` and `main` (producing `NovaMaps-SideStore-Fast` labeled `UNVERIFIED — DEVICE TEST BUILD` with automated tests `NOT RUN`). `Full Verification` (`.github/workflows/full-verification.yml`) is manual `workflow_dispatch` only and is the sole workflow that may produce `NovaMaps-SideStore-Verified`. Always deliver a direct link to the resulting SideStore IPA after completing an update.
- **V6.3.1 Google Places research & Navigation Polish** lives on `feature/v6-3-1-google-places-navigation-polish`. Google Places requires an integration compatible with the project's no-key, no-Cloud and no-billing requirements. See [the decision](docs/GOOGLE_PLACES_INTEGRATION_POLICY.md) and [implementation and acceptance checks](docs/V6_3_1_GOOGLE_NAVIGATION_POLISH.md).
- V6.2 Global Traffic, Route Rendering & Navigation Experience lives on `feature/v6-2-global-traffic-route-rendering` (branched from `feature/v6-1-foundation-release-safety` at `46c66d3`). Review [docs/GLOBAL_ARCHITECTURE_POLICY.md](docs/GLOBAL_ARCHITECTURE_POLICY.md), [docs/V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md](docs/V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md), [docs/GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md](docs/GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md), [HANDOVER.md](HANDOVER.md), and [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) before changing traffic, route rendering, camera, roundabouts, lane guidance, street names, or road objects.
- V6.1 Foundation & Release Safety lives on `feature/v6-1-foundation-release-safety` (branched from `feature/v6-google-places-smart-search-traffic` at `b5e82b2`). Review [docs/V6_1_FOUNDATION_RELEASE_SAFETY.md](docs/V6_1_FOUNDATION_RELEASE_SAFETY.md), [HANDOVER.md](HANDOVER.md), [ROADMAP.md](ROADMAP.md), [docs/DATA_LICENSING.md](docs/DATA_LICENSING.md), and [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) before changing persistence, import/export, POI enrichment, or CI/CD.

## Permanent architectural rule — GLOBAL FIRST

Nova Maps is a **worldwide** navigation application, never a Czech-only product. Every current and future feature MUST be designed globally from the ground up. See [docs/GLOBAL_ARCHITECTURE_POLICY.md](docs/GLOBAL_ARCHITECTURE_POLICY.md).

- Applies to: live traffic, incidents, road closures, roundabouts, lane guidance, traffic lights, stop signs, railway crossings, speed limits, enforcement cameras, highway exits, signposts, highway fees/tolls/vignettes, street names, search, POIs, public transit, parking, and offline maps.
- Required architectural capabilities: automatic region detection, cross-border routes, multi-provider adapters by regional availability, left-hand (LHD) and right-hand (RHD) traffic, all roundabout types, regional traffic signage, metric (km/m) and imperial (mi/ft) units, regional legal restrictions, multilingual scripts/diacritics/RTL, regional road-ref formats, and explicit handling of regions without data.
- Never treat Czech databases or Czech road rules as universal defaults; national/regional sources are optional regional adapters, never prerequisites for app operation.
- Distinguish clearly between **available**, **partially available**, **stale**, and **unavailable** data. Never fabricate synthetic production data to simulate coverage.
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
