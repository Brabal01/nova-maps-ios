# Build and install

## V6.3+ Fast IPA Build & Manual Full Verification (`1.5.3` build `14`)

- **Permanent Default Workflow (`Fast IPA Build` — `.github/workflows/fast-ipa.yml`):** Automatically runs on `push` to `main` and `feature/**` (ignoring `**.md`, `docs/**`, `LICENSE`) and via manual `workflow_dispatch`. Does NOT trigger on `pull_request` (avoiding duplicate macOS runs) and cancels superseded branch runs automatically.
- **What Fast IPA runs:** Checkout → XcodeGen/module cache → `xcodegen generate` → `scripts/build-ipa.sh` (arm64 Release `SideStore` compile + package + strict `validate-ipa.py` including API-key-leak checks + SHA-256) → `scripts/write-release-manifest.py --mode fast` → immediate upload of **`NovaMaps-SideStore-Fast`** (`NovaMaps-v1.5.3-SideStore.ipa` + `release-manifest.json` labeled `UNVERIFIED — DEVICE TEST BUILD`, `automatedTestsStatus: "NOT RUN"`).
- **Manual Full Verification (`Full Verification` — `.github/workflows/full-verification.yml`):** Triggered exclusively via `workflow_dispatch` (never on push, PR, or tags). Supports optional `test_filter` for targeted suites or full Debug unit + UI + Release `SideStore` smoke + flaky-check + screenshots. Publishes **`NovaMaps-SideStore-Verified`** only when the complete gate passes with zero flaky retries. See [docs/FAST_IPA_BUILD.md](docs/FAST_IPA_BUILD.md).

## V6.1 Foundation & Release Safety (`1.5.1` build `12`)

- **Automatic CI triggers:** Pushes and Pull Requests to `main` and any `feature/**` branch automatically trigger **iOS build** (skipping macOS runs on docs-only edits via `paths-ignore`).
- **Release IPA validation:** `scripts/build-ipa.sh` invokes `scripts/validate-ipa.py` on `NovaMaps-v1.5.1-SideStore.ipa` (verifying single `.app`, `arm64`, iOS `18.0`, `cz.novamaps.ios`, version/build match, EN+CS localizations, `PrivacyInfo.xcprivacy`, `audio`+`location` background modes, zero Debug fixture strings in executable, zero unexpected entitlements/signatures, ZIP CRC, and SHA-256).
- **Verified vs UNVERIFIED distribution gate:** `NovaMaps-SideStore-Verified` (containing `NovaMaps-v1.5.1-SideStore.ipa` + `release-manifest.json`) is published only after IPA validation, Debug tests, Release `SideStore` smoke tests (`scripts/test-release-smoke.sh`), and the flaky-free gate all succeed. If any test gate fails, only an explicitly marked `NovaMaps-SideStore-Diagnostic-UNVERIFIED` diagnostic artifact is uploaded.

## V4.1 verification

Select `feature/v4-1-navigation-accuracy`. Use `verify_full=true` for both configurations and `smoke_apple=true` for the optional live guidance test. Set `guidance_smoke_only=true` for a standalone pass that skips device packaging and general simulator tests. The arm64 SideStore package is `NovaMaps-v1.3.1-SideStore.ipa`.

## V4 checkpoint build

Dispatch **iOS build** on `feature/v4-road-intelligence` using `verify_full=true` for the Full build. `smoke_osm` optionally runs one live Overpass sample. Download the SideStore artifact and verify the checksum in `build/logs/ipa.log`. The packager derives the delivery filename from the built version. For this build it is `NovaMaps-v1.3.0-SideStore.ipa`.

## Work with the repository from Windows

Use the existing private repository. Install [GitHub CLI](https://cli.github.com/) locally if needed and authenticate in the browser. Workflow access is required if you change files under `.github/workflows`.

```powershell
gh auth login --hostname github.com --git-protocol https --web
gh repo clone Brabal01/nova-maps-ios
```

The standard macOS runner draws from the private repository owner's GitHub Actions allowance. Keep paid overage disabled if you want to use the included allowance only. Check Actions usage and billing before triggering additional runs.

## Actions

Pushes to `main` start **iOS build**. Use **Actions > iOS build > Run workflow** and select `feature/v3-2-apple-ui` for V3.2. Enable **verify_full** to compile Full in the same run. The hosted `xcode-27` runner uses Xcode 27.2. XcodeGen creates the project from `project.yml`. CI runs the simulator suite, captures XCTest screenshots, compiles arm64 device builds and uploads the validated IPA, screenshots and diagnostics.

Download **NovaMaps-SideStore** from a successful run and extract its outer ZIP. The local V3.2 filename is `NovaMaps-v1.2.2-SideStore.ipa`. Transfer it to Files on the iPhone, then use **SideStore > My Apps > +** to select it. SideStore signs it with your configured Apple account. Version 1.2.2 build 5 retains `cz.novamaps.ios`, existing preference keys and the iOS 18 minimum. [SideStore documentation](https://docs.sidestore.io/) · [Apple account overview](https://developer.apple.com/help/account/basics/about-your-developer-account)

| Xcode configuration | Use |
| --- | --- |
| Debug | Simulator and XCTest |
| SideStore | Optimized, no special entitlements, arm64 IPA packaging |
| Full | Separate optimized configuration for future entitlement-bearing features |

Full compiles Foundation, Route Planning and Navigation with the same capabilities and signing requirements as SideStore. The optional `verify_full` input compiles it unsigned after packaging SideStore. Guided navigation uses public When In Use location and the standard `location` and `audio` background modes. Verify locked-screen guidance on a SideStore-signed iPhone. A future Full build with protected capabilities requires Apple approvals, certificates and a provisioning profile. Keep signing credentials out of this repository.

## Local macOS commands

From the repository root with a compatible Xcode and XcodeGen 2.45 or newer:

```sh
xcodegen generate
bash scripts/test-ios.sh
bash scripts/build-ipa.sh
```

See `build/logs` and `build/NovaMapsTests.xcresult` for diagnostics, and `build/artifacts` for the IPA. The package script expects an actual arm64 iPhoneOS product from Xcode. Use the iPhone simulators installed for the active toolchain.

[Runner image](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) · [Xcode support](https://developer.apple.com/xcode/system-requirements/) · [XcodeGen](https://github.com/yonaskolb/XcodeGen)
