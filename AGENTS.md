# Nova Maps agent guide

Read [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) before making changes. Use [ARCHITECTURE.md](ARCHITECTURE.md) for module ownership and [BUILD.md](BUILD.md) for build entry points.

- The active milestone is V3.1 UI and UX on `feature/v3-ui-ux-redesign`. It builds on the V3 branch. Track simulator and physical device checks in the project status.
- Write source identifiers, source comments and technical documentation in English. Maintain Czech and English app localization together.
- Use public APIs and real provider results. Confirm relevant terms and entitlements before adding a service, dataset or integration.
- Keep the SideStore target viable without special entitlements. Avoid new dependencies unless they solve a concrete requirement.
- Run local checks before a remote build. Investigate the failing step or test from the GitHub Actions diagnostics before retrying.
- Update the status and changelog when verification changes. Commit coherent milestones in this repository only.
- Stack the V3.1 pull request on `feature/v3-navigation` while V3 is open. PR #2 continues to target the branch from PR #1. Merge only with explicit owner approval.

## Interface rules for future milestones

- Read [design system](docs/DESIGN_SYSTEM.md) and [UI navigation flow](docs/UI_NAVIGATION_FLOW.md) before introducing UI. Reuse an existing component or context when it fits.
- Keep the map and its attribution visible. Show the controls relevant to the active context and retain the prior selection, draft, map position and query where applicable.
- Use adaptive system color roles, native controls, localized Czech and English text and clear loading, empty and error states. Pair status colors with text or a recognizable symbol.
- Provide accessible touch targets and labels, support Dynamic Type and honor Reduce Motion, contrast and transparency preferences. Use availability checks and keep the iOS 18 material fallback.
- Use visible labels for any synthetic data in Debug and compile UI-test providers out of Release. Present real provider fields and leave unsupported capabilities on the roadmap.
