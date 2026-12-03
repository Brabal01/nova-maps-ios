# API capabilities

## V6.3 Search Experience 2.0, Navigation Hotfix & Fast IPA

- **Route rendering:** Active driving routes default to solid Apple-Maps-style `#007AFF` fill with outer casing; opt-in `Apple Native Traffic fallback` (OFF by default) uses continuous `TranslucentTrafficCorridorRenderer`. Structured traffic segments recolor full inner route width independently of surrounding roads.
- **Location & Compass:** Core Location `CLHeading` (`trueHeading` preferred, `magneticHeading` low-confidence fallback) powers `UserLocationConeAnnotationView` (blue dot, real horizontal-accuracy halo, radial-gradient heading cone) outside navigation, strictly decoupled from `North Up` / `Heading Up` / `Course Up` camera orientation.
- **Hybrid Search 2.0:** Combines Apple `MKLocalSearch` + `MKLocalSearchCompleter` with Komoot Photon (`osm_tag=key:value` category filters) via `HybridPlaceSearchProvider` and 1-tap `PlaceSelectionCoordinator`. Google Places UI Kit (`GooglePlacesSwift`) is scoped for **V6.3.1** (zero Google network calls in V6.3).

## V6.2 global traffic, lanes, roundabouts, and road objects

- **Global traffic (`GlobalTrafficCoordinator`):** Combines optional keyless regional open data (`AutobahnOpenTrafficProvider` for German motorways) and opt-in user-key TomTom Traffic Flow (stored in Keychain, OFF by default) with strict spatial/directional matching (`TrafficSegmentMatcher`). When no structured provider covers the route, falls back cleanly to `HollowRouteCorridorRenderer` revealing Apple MapKit's native traffic layer.
- **Independent OSM road intelligence (`RoadTile`):** Single GPS-based Overpass query supplies road names/refs, speed limits, directional `turn:lanes` (including straight-through multi-lane guidance), roundabout topology, and active-driving/Free-Drive road objects (`traffic_signals`, `stop`, `level_crossing` — existence only, never live signal phase). Apple route geometry is never sent externally.

## V4 independent road source

OpenStreetMap via public Overpass supplies road ways, speed tags and selected restrictions and mapped enforcement relations. An independent GPS-based graph provides the current road context. Apple route steps continue to supply the original navigation instructions. The deployment has no approved cross-provider route association or live mobile-camera provider. [Source coverage and usage](ROAD_DATA_PROVIDERS.md) · [Terms](DATA_LICENSING.md)

## Foundation

| Feature | API and boundary |
| --- | --- |
| Standard, satellite, hybrid, traffic and elevation | `MKMapView`, preferred map configurations, `showsTraffic` and camera pitch. Coverage depends on Apple. The published traffic API renders an overlay |
| Current location and heading | Core Location permission, `MKMapView` user location and native heading tracking. Course tracking uses usable GPS fixes and speed in the foreground |
| Text, addresses, cities, businesses and autocomplete | `MKLocalSearch` and `MKLocalSearchCompleter`. Results and coverage are live MapKit outputs. Explicit search results appear on the map in their own clustered annotation layer |
| Basemap businesses and places | Standard and Hybrid use MapKit's inclusive POI filter. Apple selects labels by style, coverage and zoom. Visible native POIs can open a place detail while exploring or selecting a waypoint. Imagery has different capabilities |
| Nearby categories | `MKLocalPointsOfInterestRequest` with public category filters. A very wide viewport is narrowed to the vicinity of the map center |
| Details | `MKMapItem` and `MKMapItemDetailViewController`. The app reads available name, address, URL and phone. The native card may surface additional fields such as hours or imagery when Apple provides them. The app extracts no raw hours or photos |
| Saved places | User-selected coordinates or documented opaque Apple Place IDs. Rehydrate Apple places with `MKMapItemRequest` |
| Look Around | Public scene request, SwiftUI inline preview and native larger viewer. Missing coverage and request failure have separate states |
| Measurements | Core Location straight-line distance with a geodesic MapKit overlay |
| Settings and local history | App-only `UserDefaults` with CA92.1 declared in the privacy manifest |

The app requests location in the foreground and relies on Apple for all online data. Apple attribution stays in the map view. The app displays Apple provider results in the context of an Apple map. It keeps provider detail payloads in memory during use. Review the current Maps Service terms, especially the attachment covering display, attribution, storage and third-party overlays, before mixing sources. A future adapter must preserve the licensing and provenance of its own data.

[MapKit](https://developer.apple.com/documentation/mapkit/mkmapview) · [Search and place detail sample](https://developer.apple.com/documentation/mapkit/interacting-with-nearby-points-of-interest) · [Place IDs](https://developer.apple.com/documentation/mapkit/identifying-unique-locations-with-place-ids) · [Apple agreements](https://developer.apple.com/support/terms/) · [Privacy manifest reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype)

## Route planning

| Capability | Source and behavior |
| --- | --- |
| Driving and walking | Native iOS `MKDirections.Request` and `MKRoute`, available on the minimum iOS 18. Apple supplies names, polylines, distances, estimated travel times, localized steps and notices |
| Cycling | Apple introduced native MapKit routing support in iOS 26. The app enables this mode on iOS 26+. Apple lists Czechia and Austria among its current cycling regions. Actual coverage can vary by route |
| Alternatives and stops | Apple returns alternatives for a point-to-point request when available. Nova Maps combines separately requested sections for up to five stops and branches on the longest straight-line section |
| Departure and arrival | Native request date fields available before iOS 18. Nova Maps propagates absolute dates and calculates estimated waypoint timestamps from the returned durations. Display uses the device time zone. The app makes no claim about live or future traffic data beyond those estimates |
| Highways and tolls | `highwayPreference`, `tollPreference`, `hasHighways` and `hasTolls` are iOS 16+ APIs. Apple returns route-wide Booleans for driving. The app distinguishes reported flags from unavailable facts. There is no verified segment-level geometry or price |
| Maneuvers | `MKRoute.Step` exposes written instructions, notices, distance and geometry. Nova Maps preserves available instructions and can center the map at an available step coordinate |
| Nearby places | `MKLocalPointsOfInterestRequest` samples up to six circles along the selected route. Results within 1.2 km of route geometry are filtered and deduplicated. A very long route has gaps between samples. The distance shown is straight-line distance from the route |
| Handoff | Unified `maps.apple.com/directions` URLs support driving/walking waypoints and avoidance on iOS 18.4+. iOS 18.0–18.3 uses the legacy endpoint for start and finish. Cycling links use endpoints. Apple Maps recalculates and may choose different geometry or times |
| Persistence and sharing | Store user-selected pins or Apple Place IDs, itinerary settings and user labels. Provider geometry, maneuvers and times remain transient. Current GPS data stays out of stored itineraries and is included in shared text and links only after explicit selection |

[MKDirections request](https://developer.apple.com/documentation/mapkit/mkdirections/request) · [MKRoute](https://developer.apple.com/documentation/mapkit/mkroute) · [Cycling APIs](https://developer.apple.com/videos/play/wwdc2025/204/) · [Cycling coverage](https://www.apple.com/ios/feature-availability/#maps-cycling) · [Unified Maps URLs](https://developer.apple.com/documentation/mapkit/unified-map-urls) · [Legacy Maps links](https://developer.apple.com/library/archive/featuredarticles/iPhoneURLScheme_Reference/MapLinks/MapLinks.html)

## Active navigation

| Capability | Source and behavior |
| --- | --- |
| Step guidance | Public `MKRoute.Step` provides geometry, text, distance and notices. Nova Maps owns progress, matching, camera, rerouting and speech. Public step data does not supply structured turn types, the current road identity, lanes, legal direction or speed limits |
| Ongoing location | Core Location provides timestamp, accuracy, speed, course, and heading where available. Precise location is required for guided startup. When In Use location can continue during an already-running navigation session with the location background mode and system indicator. The OS manages process suspension and termination |
| Voice and media | AVSpeechSynthesizer speaks original Apple text and app-localized cues using installed voices. Czech voice availability and the selected audio route depend on the device. AVAudioSession can duck or mix other audio while speaking. Physical validation covers playback, calls, and Bluetooth |
| Faster-route suggestions | MKDirections provides comparable alternatives when available. The traffic overlay only renders map data. Nova Maps cannot read incident or segment-speed telemetry from that overlay |
| Parking | MKLocalPointsOfInterestRequest can return parking POIs. The app displays their distance from the destination. Live capacity, fees and opening hours have no verified feed here |

[MKRoute.Step](https://developer.apple.com/documentation/mapkit/mkroute/step) · [Core Location background deliveries](https://developer.apple.com/documentation/corelocation/cllocationmanager/allowsbackgroundlocationupdates) · [AVAudioSession ducking](https://developer.apple.com/documentation/avfaudio/avaudiosession/categoryoptions-swift.struct/duckothers)

## Future milestones

Speed-camera alerts for driving and Free Drive are planned for V4. The integration will require verified coverage, applicable road and direction information, and documented country rules.

| Capability | Boundary |
| --- | --- |
| Raw Apple traffic incidents and speeds | Programmatic incident reporting needs a separate permitted source. The MapKit traffic API supplies a visual overlay |
| Speed limits, lanes, signs, exit numbers, signals and crossings | Need licensed attributes tied to directed route segments and matched positions. The V2 lane presentation consumes lane directions, recommendations, applicability and source metadata when supplied. OSM `turn:lanes`, access, direction and connectivity primitives require validation and ODbL review. V2 supplies no lane feed |
| Transit departures and journey planning | Evaluate Transitous/MOTIS, local operator GTFS and GTFS-Realtime terms, availability and attribution per region. Real-time positions, platforms, exits, consist data and transfer confidence require explicit source fields or separately identified models |
| Native Apple Maps internal datasets or offline regions | Import of proprietary offline regions, private maneuver databases and Apple Maps internal APIs is outside public MapKit access |
| Live Activities | V3 includes configured background guidance. Live Activities remain a later milestone and require a widget extension with its own bundle identifier and provisioning |
| CarPlay and default navigation | CarPlay navigation requires Apple-granted entitlements. Default navigation needs the default navigation entitlement and OS and regional support. Apple's documentation lists iOS 18.4+ in the EU and iOS 26.2+ in Japan. Validate SideStore separately |
| Other place providers | Evaluate Google Places and iOS Places UI Kit with an Apple/Google switch. EEA Places rules generally require Places UI Kit for showing Google venue content with maps. Preserve attribution, verify allowed storage and obtain cost approval before integration |

[MKDirections](https://developer.apple.com/documentation/mapkit/mkdirections) · [OpenStreetMap copyright and license](https://www.openstreetmap.org/copyright) · [Transitous MOTIS API](https://transitous.org/api/) · [CarPlay](https://developer.apple.com/carplay/) · [Default navigation](https://developer.apple.com/documentation/mapkit/preparing-your-app-to-be-the-default-navigation-app) · [ActivityKit](https://developer.apple.com/documentation/activitykit)

[OSM lane directions and connectivity](https://wiki.openstreetmap.org/wiki/Key:turn:lanes) · [Google Places EEA rules](https://developers.google.com/maps/comms/eea/places) · [Places SDK for iOS policies](https://developers.google.com/maps/documentation/places/ios-sdk/policies)
