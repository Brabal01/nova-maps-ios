# Architecture

Nova Maps uses one iPhone application target and two test targets. Source folders separate responsibilities within the app target.

| Folder | Responsibility |
| --- | --- |
| AppCore | SwiftUI entry point, appearance timing, geographic values, connection status and diagnostic channels |
| Design | Map controls, adaptive panel, search, place views, settings and accessibility |
| Map | MapKit view bridge, viewport and camera commands, selected pin, measurement, place lookup and isolated route overlays |
| Location | When-in-use permission. The native map consumes foreground location updates and reports fixes |
| Search | Autocomplete, query generations and a cancellable service boundary for place search |
| Persistence | Local saved references and history for submitted text |
| Settings | Map display, haptics, appearance schedule and distance units |
| Routing | Provider-independent itinerary, leg and maneuver data, MapKit requests, planning state, route library, corridor search and sharing |

`ExplorerView` connects the engines and presents their observable state. `MapEngine` keeps frequent viewport changes out of SwiftUI observation. A UUID makes each camera command a one-shot transition. The bridge owns and replaces its annotations and measurement overlay. The app declines stale or inaccurate GPS updates for course following and keeps the last heading when course is unavailable.

`PlaceSearchProvider` separates search state from MapKit requests. Its Foundation query wrappers carry MapKit viewport and completion types. A second provider may bring its own suggestion tokens or map-independent bounds when there is a concrete implementation. The map view is isolated in `MapCanvas`, which is the integration point for future renderers. Search, place resolution and imagery use native cancellation where available and suppress late updates. Diagnostics avoid search strings, coordinates and user identifiers.

The app persists user-defined names, saved references and submitted text. Dropped or typed pins use user-selected coordinates. For Apple results, persistence uses Apple's documented opaque Place IDs, with a network lookup on reopening. Search results and fetched detail content stay in memory while in use. The app has no custom server, analytics or location tracks.

## Route planning

`RoutePlanningEngine` consumes a `RoutingProvider`. It requests one leg at a time and propagates estimated arrivals forward to departure requests, or estimated departures backward to arrival requests. To keep the request count bounded, one leg branches into alternatives. Up to two alternatives survive for a single leg and up to one for a multi-leg itinerary. An alternative recalculates only its affected remaining legs. Providers can supply lane data with a maneuver in a future integration.

`RoutePlanningSession` owns the draft and result generations, route selection and camera commands. A new calculation cancels the last one and waits 450 ms after editing an already calculated draft. Its current-location dependency accepts a recent, sufficiently accurate foreground fix. `RouteFlow` coordinates the planner, search and map picker inside the existing explorer panel. `RouteOverlayManager` owns its lines and markers and keeps V1 measurement and place annotations separate. Manual map gestures release automatic framing. Shared line segments and ambiguous taps preserve the active alternative.

`RouteLibrary` stores editable itineraries, dates, preferences, user-entered names and references in app-local defaults. A current-location waypoint is a symbolic reference. Unsaved MapKit places without a Place ID can be used transiently and can be saved as user-selected map pins. `AlongRouteSearchEngine` samples up to six circles, filters against the selected route geometry and deduplicates results. Its provider is separate from route calculation and from the viewport search state.
