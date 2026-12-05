# Nova Maps

Nova Maps is a free, noncommercial project. Its original code and documentation are available under the [MIT License](LICENSE). See [third-party notices and license scope](THIRD_PARTY_NOTICES.md), including the exclusions for earlier assets and the separate terms governing live provider data.

## V4.1 navigation accuracy

V4.1 corrects maneuver placement, selection, symbols, spoken guidance and presentation rounding. See the [audit and field test plan](docs/V4_1_NAVIGATION_ACCURACY.md) and [routing source decisions](docs/DATA_LICENSING.md).

## V4 Road Intelligence checkpoint

Optional GPS-based OpenStreetMap road information now augments driving and Free Drive. See the [supported features and limitations](docs/ROAD_INTELLIGENCE.md) and [verification status](docs/PROJECT_STATUS.md). Open Settings and Road intelligence to allow the app to request independent road tiles.

Nova Maps is an iPhone map explorer built in SwiftUI and Apple MapKit. It targets iOS 18 and later. V3.2 opens to a map with a compact bottom sheet and trailing map controls for location, layers, pitch and follow preferences.

Foundation includes standard, satellite and hybrid maps, traffic, elevation, 2D and 3D, place autocomplete, text and coordinate search, nearby categories, place details, Look Around, saved places, search history and point-to-point measurement. The interface follows the device language in English and Czech. Use a semicolon to separate coordinates with Czech decimal commas, for example `49,5938; 17,2509`.

V2 adds route planning for driving and walking, and for cycling on iOS 26+ where Apple has coverage. Open **Routes** at the bottom of the map or use **Directions** in a place card. Choose endpoints and up to five intermediate stops, compare Apple alternatives, preview maneuvers and find fuel, food or parking in sampled areas along the route.

The route library reopens saved and recent itineraries with a fresh calculation. Share the itinerary or open it in Apple Maps, which calculates its own route. See [API capabilities](docs/API_CAPABILITIES.md) for availability and handoff limits.

V3 adds in-app driving and walking guidance. Calculate a route and choose **Start navigation**. The app checks live location before guiding or offers a recalculation from your position. The main map also offers **Free Drive**. Live road, audio and locked-screen behavior have a dedicated device checklist. [Navigation engine](docs/NAVIGATION_ENGINE.md) · [Device checks](TESTING.md)

In V3.1, search results and map markers share one selection. Form editing is separate from route preview, and driving, walking and Free Drive have context-specific controls. Apple chooses which basemap places to render at the current zoom. Nearby categories and explicit search reveal available results. [UI audit](docs/UI_UX_AUDIT.md) · [Navigation flow](docs/UI_NAVIGATION_FLOW.md) · [Design system](docs/DESIGN_SYSTEM.md)

In V3.2, submitting **Restaurace** or **Restaurants** resolves an Apple place category around the map and fits its pins, with a shorter list below. Moving the map offers an explicit area refresh. Place cards, route preview, guidance, speed and Settings use the same visual hierarchy. [V3.2 visual direction](docs/V3_2_VISUAL_DIRECTION.md)

[Build and SideStore](BUILD.md) · [Testing](TESTING.md) · [Architecture](ARCHITECTURE.md) · [Roadmap](ROADMAP.md) · [Project status](docs/PROJECT_STATUS.md)

The home-screen name comes from `CFBundleDisplayName` in `Resources/Info.plist`. The app icon is in `Resources/Assets.xcassets`. Change app/test bundle identifiers in `project.yml` before production signing if your Apple team requires them.
