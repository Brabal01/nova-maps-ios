# Nova Maps agent guide

Read [docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md) before making changes. Use [ARCHITECTURE.md](ARCHITECTURE.md) for module ownership and [BUILD.md](BUILD.md) for build entry points.

- The active milestone is V1 Foundation. Keep V2 work out until Foundation has passed CI and been checked on a physical iPhone.
- Write source identifiers, source comments and technical documentation in English. Maintain Czech and English app localization together.
- Use public APIs and real provider results. Confirm relevant terms and entitlements before adding a service, dataset or integration.
- Keep the SideStore target viable without special entitlements. Avoid new dependencies unless they solve a concrete requirement.
- Run local checks before a remote build. Investigate the failing step or test from the GitHub Actions diagnostics before retrying.
- Update the status and changelog when verification changes. Commit coherent milestones in this repository only.
