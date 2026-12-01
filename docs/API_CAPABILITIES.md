# API capabilities

## Foundation

| Feature | API and boundary |
| --- | --- |
| Standard, satellite, hybrid, traffic and elevation | `MKMapView`, preferred map configurations, `showsTraffic` and camera pitch. Coverage depends on Apple. The published traffic API renders an overlay |
| Current location and heading | Core Location permission, `MKMapView` user location and native heading tracking. Course tracking uses usable GPS fixes and speed in the foreground |
| Text, addresses, cities, businesses and autocomplete | `MKLocalSearch` and `MKLocalSearchCompleter`. Results and coverage are live MapKit outputs |
| Nearby categories | `MKLocalPointsOfInterestRequest` with public category filters. A very wide viewport is narrowed to the vicinity of the map center |
| Details | `MKMapItem` and `MKMapItemDetailViewController`. The app reads available name, address, URL and phone. The native card may surface additional fields such as hours or imagery when Apple provides them. The app extracts no raw hours or photos |
| Saved places | User-selected coordinates or documented opaque Apple Place IDs. Rehydrate Apple places with `MKMapItemRequest` |
| Look Around | Public scene request and viewer. Missing coverage and request failure have separate states |
| Measurements | Core Location straight-line distance with a geodesic MapKit overlay |
| Settings and local history | App-only `UserDefaults` with CA92.1 declared in the privacy manifest |

The app requests location in the foreground and relies on Apple for all online data. Apple attribution stays in the map view. The app displays Apple provider results in the context of an Apple map. It keeps provider detail payloads in memory during use. Review the current Maps Service terms, especially the attachment covering display, attribution, storage and third-party overlays, before mixing sources. A future adapter must preserve the licensing and provenance of its own data.

[MapKit](https://developer.apple.com/documentation/mapkit/mkmapview) · [Search and place detail sample](https://developer.apple.com/documentation/mapkit/interacting-with-nearby-points-of-interest) · [Place IDs](https://developer.apple.com/documentation/mapkit/identifying-unique-locations-with-place-ids) · [Apple agreements](https://developer.apple.com/support/terms/) · [Privacy manifest reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)

## Future milestones

| Capability | Boundary |
| --- | --- |
| Route calculation | Public `MKDirections` is the candidate for driving and walking. Check API/platform availability for every transport mode and route option. Via points and route comparisons may require app-level orchestration |
| Raw Apple traffic incidents and speeds | Programmatic incident reporting needs a separate permitted source. The MapKit traffic API supplies a visual overlay |
| Speed limits, lanes, signs, exit numbers, signals and crossings | Need licensed attributes tied to directed route segments and matched positions. Unavailable data should be labeled unavailable. Evaluate OSM/ODbL obligations, routing engine contracts and local coverage |
| Transit departures and journey planning | Evaluate Transitous/MOTIS, local operator GTFS and GTFS-Realtime terms, availability and attribution per region. Real-time positions, platforms, exits, consist data and transfer confidence require explicit source fields or separately identified models |
| Native Apple Maps internal datasets or offline regions | Import of proprietary offline regions, private maneuver databases and Apple Maps internal APIs is outside public MapKit access |
| Background navigation and Live Activities | Validate platform limits, background modes and app lifecycle on a signed app. A widget extension requires its own bundle identifier and provisioning |
| CarPlay and default navigation | CarPlay navigation requires Apple-granted entitlements. Default navigation needs the default navigation entitlement and OS and regional support. Apple's documentation lists iOS 18.4+ in the EU and iOS 26.2+ in Japan. Validate SideStore separately |
| Other place providers | Check integration, map-display, storage and attribution terms and obtain approval of any cost before adding one |

[MKDirections](https://developer.apple.com/documentation/mapkit/mkdirections) · [OpenStreetMap copyright and license](https://www.openstreetmap.org/copyright) · [Transitous MOTIS API](https://transitous.org/api/) · [CarPlay](https://developer.apple.com/carplay/) · [Default navigation](https://developer.apple.com/documentation/mapkit/preparing-your-app-to-be-the-default-navigation-app) · [ActivityKit](https://developer.apple.com/documentation/activitykit)
