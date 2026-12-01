# Build and install

## Work with the repository from Windows

Use the existing private repository. Install [GitHub CLI](https://cli.github.com/) locally if needed and authenticate in the browser. Workflow access is required if you change files under `.github/workflows`.

```powershell
gh auth login --hostname github.com --git-protocol https --web
gh repo clone Brabal01/nova-maps-ios
```

The standard macOS runner draws from the private repository owner's GitHub Actions allowance. Keep paid overage disabled if you want to use the included allowance only. Check Actions usage and billing before triggering additional runs.

## Actions

Pushes to `main` start **iOS build**. Use **Actions > iOS build > Run workflow** and select `feature/v3-ui-ux-redesign` for V3.1. Enable **verify_full** to compile Full in the same run. The hosted `xcode-27` runner is pinned to stable Xcode 27.2. XcodeGen creates the project from `project.yml`. CI runs the simulator suite, captures XCTest screenshots, compiles arm64 device builds and uploads the validated IPA, screenshots and diagnostics.

Download **NovaMaps-SideStore** from a successful run and extract its outer ZIP. The local V3.1 filename is `NovaMaps-v1.2.1-SideStore.ipa`. Transfer it to Files on the iPhone, then use **SideStore > My Apps > +** to select it. SideStore signs it with your configured Apple account. Version 1.2.1 build 4 retains `cz.novamaps.ios`, the existing preference keys and the iOS 18 minimum. [SideStore documentation](https://docs.sidestore.io/) · [Apple account overview](https://developer.apple.com/help/account/basics/about-your-developer-account)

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
