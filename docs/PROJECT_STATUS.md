# Project status

V1 Foundation passed GitHub CI and produced a verified unsigned SideStore IPA. Installation and device smoke testing remain pending. See [the README](../README.md) for implemented features.

GitHub Actions built branch `main` at [`137a6a7`](https://github.com/Brabal01/nova-maps-ios/commit/137a6a78f215c43cc0938308e34f9a47adda2387).

The [verified GitHub Actions run](https://github.com/Brabal01/nova-maps-ios/actions/runs/46713588149) used Xcode 27.2. Eight unit tests and one UI smoke test passed on an iOS 27.2 iPhone simulator. The optimized SideStore device build and the unsigned Full device build both compiled. Full has no additional V1 capabilities and the CI build was unsigned.

The SideStore archive contains an unsigned arm64 iPhoneOS executable with a minimum deployment version of iOS 18.0, both app localizations and the privacy manifest. The downloaded IPA matched the CI SHA-256 digest `0834f88d669d560c2b816a811e090ce0ae342c64ae9f4f3b7554a5fe68e19971`. [NovaMaps-SideStore artifact](https://github.com/Brabal01/nova-maps-ios/actions/runs/46713588149/artifacts/15523991248)

## Device verification

Install the IPA through SideStore and complete the physical-iPhone checks in [TESTING.md](../TESTING.md). Use [BUILD.md](../BUILD.md) for installation and future builds. Record device results here before starting V2.

The initial viewport is centered on Czechia until a user search or location request moves it. The optional automatic night appearance uses 19:00–07:00 local time. Apple coverage controls the visibility and completeness of the 3D, traffic, Look Around and place content. The map availability banner observes network path status and cannot determine the availability of individual Apple services.
