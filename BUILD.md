# Build and install

## Publish the local Git repository from Windows

Use a new private repository named `nova-maps-ios`. Install [GitHub CLI](https://cli.github.com/) locally if needed. Run the following in the project directory. Approve the GitHub login in your browser and grant workflow access for the initial push.

```powershell
gh auth login --hostname github.com --git-protocol https --web
gh auth refresh --hostname github.com --scopes workflow
gh auth setup-git
gh repo create nova-maps-ios --private --source . --remote origin --push
```

Alternatively, create the private repository on GitHub without initializing its contents. Replace `YOUR_LOGIN` below with the owner, then push with an authenticated Git credential that may create workflow files.

```powershell
git remote add origin https://github.com/YOUR_LOGIN/nova-maps-ios.git
git push -u origin main
```

The standard macOS runner draws from the private repository owner's GitHub Actions allowance. Keep paid overage disabled if you want to use the included allowance only. Check Actions usage and billing before triggering additional runs.

## Actions

The first push to `main` starts **iOS build**. To start it again, use **Actions > iOS build > Run workflow** on `main`. The hosted `xcode-27` runner is pinned to stable Xcode 27.2. XcodeGen creates the project from `project.yml`. CI tests on an available iPhone simulator, compiles the arm64 device configuration, verifies the bundle structure and uploads the unsigned IPA and diagnostic artifacts.

Download **NovaMaps-SideStore** from a successful run. Extract its outer ZIP and transfer the contained `NovaMaps-SideStore.ipa` to Files on the iPhone. Use the import control in SideStore to select the IPA. SideStore signs the app using your configured Apple account. Confirm that your iOS version, Developer Mode and free-account limits meet the current instructions. [SideStore documentation](https://docs.sidestore.io/) · [Apple account overview](https://developer.apple.com/help/account/basics/about-your-developer-account)

| Xcode configuration | Use |
| --- | --- |
| Debug | Simulator and XCTest |
| SideStore | Optimized, no special entitlements, arm64 IPA packaging |
| Full | Separate optimized configuration for future entitlement-bearing features |

Full currently compiles Foundation with the same capabilities and signing requirements as SideStore. The optional `verify_full` input compiles it unsigned after packaging SideStore. To install a future build that uses protected capabilities, obtain the corresponding Apple approvals, certificates and provisioning profile and configure those for Full. Keep credentials and provisioning files out of this repository.

## Local macOS commands

From the repository root with a compatible Xcode and XcodeGen 2.45 or newer:

```sh
xcodegen generate
bash scripts/test-ios.sh
bash scripts/build-ipa.sh
```

See `build/logs` and `build/NovaMapsTests.xcresult` for diagnostics, and `build/artifacts` for the IPA. The package script expects an actual arm64 iPhoneOS product from Xcode. Use the iPhone simulators installed for the active toolchain.

[Runner image](https://github.com/actions/runner-images/blob/main/images/macos/xcode-27-arm64-Readme.md) · [Xcode support](https://developer.apple.com/xcode/system-requirements/) · [XcodeGen](https://github.com/yonaskolb/XcodeGen)
