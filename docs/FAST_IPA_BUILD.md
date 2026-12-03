# Nova Maps — Fast IPA Build & Full Verification CI Strategy (V6.3+)

## Permanent Distribution Policy

Starting with **V6.3 (`1.5.3`, build `14`)**, Nova Maps separates rapid physical-device IPA builds from full automated simulator verification:

1. **`Fast IPA Build`** (`.github/workflows/fast-ipa.yml`) — **Default on development pushes**:
   - Triggers on `push` to `main` and `feature/**` (ignoring `**.md`, `docs/**`, `LICENSE`), plus manual `workflow_dispatch`.
   - Zero `pull_request` trigger (prevents duplicate macOS runner execution).
   - Concurrency cancels superseded runs on the same branch (`fast-ipa-${{ github.ref }}`).
   - Runs ONLY: checkout → cache restore (Homebrew / Swift module cache) → `xcodegen generate` → `scripts/build-ipa.sh` (`SideStore` arm64 Release compile + package + strict `validate-ipa.py` including API-key-leak scan) → `scripts/write-release-manifest.py --mode fast` → immediate upload of **`NovaMaps-SideStore-Fast`** (`NovaMaps-v1.5.3-SideStore.ipa` + `release-manifest.json`).
   - Manifest honestly reports `automatedTestsStatus: "NOT RUN"` and `verificationStatus: "UNVERIFIED — DEVICE TEST BUILD"`. **Fast IPA is NEVER labeled `VERIFIED`.**
2. **`Full Verification`** (`.github/workflows/full-verification.yml`) — **Manual on-demand (`workflow_dispatch` only)**:
   - Never triggers automatically on push, PR, or tags.
   - Supports full suite or targeted `-only-testing` filter (`test_filter` input).
   - Runs Debug unit tests, Debug UI tests, Release `SideStore` smoke tests, flaky retry analysis, screenshot export, and strict IPA validation.
   - Uploads **`NovaMaps-SideStore-Verified`** ONLY when all required suites pass with zero flaky retries.

## Legacy Workflow Deactivation

The legacy `.github/workflows/ios.yml` (which ran the full 65-minute simulator suite on every push and PR) was replaced by `fast-ipa.yml` and `full-verification.yml` so no duplicate macOS builds run in parallel.
