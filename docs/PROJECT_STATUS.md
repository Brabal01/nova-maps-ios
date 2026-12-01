# Project status

**Milestone:** V1 Foundation. See [the README](../README.md) for feature scope.

**Verification:** On Windows, Swift syntax parsing, Czech/English resources, plist and YAML parsing, ShellCheck, workflow validation and fixture checks for simulator selection and archive packaging passed. The workflow validator's outdated runner-label check was overridden for GitHub's documented `xcode-27` runner. The nine XCTest cases, macOS compilation, IPA creation and SideStore installation are pending.

The GitHub connector recognized the account but offers no repository-creation operation. The GitHub web and CLI sessions require authentication. [BUILD.md](../BUILD.md) covers publishing and the Actions workflow. [TESTING.md](../TESTING.md) covers the iPhone checks.

First verify the Actions job and inspect any failure in the simulator or device build log. Then install its SideStore artifact and run the physical-iPhone checklist. Record the successful run URL, artifact and device results here before starting V2.

The initial viewport is centered on Czechia until a user search or location request moves it. The optional automatic night appearance uses 19:00–07:00 local time. Apple coverage controls the visibility and completeness of 3D, traffic, Look Around and place content. The map availability banner observes network path status and cannot determine the availability of individual Apple services.
