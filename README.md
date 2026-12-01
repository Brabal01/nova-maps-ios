# Nova Maps

Nova Maps is an iPhone map explorer built in SwiftUI and Apple MapKit. It targets iOS 18 and later. The entry screen combines a live map with a three-height search panel. Tap the location control to follow your position or hold it for heading and course options.

Foundation includes standard, satellite and hybrid maps, traffic, elevation, 2D and 3D, place autocomplete, text and coordinate search, nearby categories, place details, Look Around, saved places, search history and point-to-point measurement. The interface follows the device language in English and Czech. Use a semicolon to separate coordinates with Czech decimal commas, for example `49,5938; 17,2509`.

[Build and SideStore](BUILD.md) · [Testing](TESTING.md) · [Architecture](ARCHITECTURE.md) · [Roadmap](ROADMAP.md) · [Project status](docs/PROJECT_STATUS.md)

The home-screen name comes from `CFBundleDisplayName` in `Resources/Info.plist`. The app icon is in `Resources/Assets.xcassets`. Change app/test bundle identifiers in `project.yml` before production signing if your Apple team requires them.
