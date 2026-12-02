# Architecture

## Guided maneuver presentation

`RouteGeometryIndex` resolves provider-step anchors against route geometry. `NavigationManeuver` carries typed presentation and source confidence from `ManeuverResolver`. `NavigationTracker` retains the active cue until reliable passage and gates spoken guidance. The navigation HUD and `NavigationCuePolicy` consume the same typed result. `NavigationValueFormatter` keeps rounding at presentation boundaries. Voluntary `NavigationEventLog` records only technical state.

## Independent road intelligence

`NavigationSession` passes accepted device fixes to `NavigationRoadIntelligence` in driving mode. An actor handles cache, Overpass pacing and graph construction. Local resolvers apply map matching, speed conditions, jurisdiction policy and camera geometry. Optional road audio yields to `NavigationVoice` maneuver prompts. The OSM UI has its own linked attribution. [Data flow and scope](docs/ROAD_INTELLIGENCE.md)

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
| Navigation | Active session state, Core Location and voice adapters, deterministic progress and map matching, camera input, route replacement and opt-in recovery |

`ExplorerView` connects the engines and presents their observable state. `MapEngine` keeps frequent viewport changes out of SwiftUI observation. A UUID makes each camera command a one-shot transition. The bridge owns and replaces its annotations and measurement overlay. The app declines stale or inaccurate GPS updates for course following and keeps the last heading when course is unavailable.

`PlaceSearchProvider` separates search state from MapKit requests. Its Foundation query wrappers carry MapKit viewport and completion types. A second provider may bring its own suggestion tokens or map-independent bounds when there is a concrete implementation. The map view is isolated in `MapCanvas`, which is the integration point for future renderers. Search, place resolution and imagery use native cancellation where available and suppress late updates. Diagnostics avoid search strings, coordinates and user identifiers.

The app persists user-defined names, saved references and submitted text. Dropped or typed pins use user-selected coordinates. For Apple results, persistence uses Apple's documented opaque Place IDs, with a network lookup on reopening. Search results and fetched detail content stay in memory while in use. The app has no custom server, analytics or location tracks.

## Interface presentation

`ExplorerPresentation` owns the current explorer context, panel height, one modal and a place return context. `RouteFlow` and `NavigationSession` retain their existing app-level ownership. The map bridge uses viewport-aware fitting and cancels pending automatic fits on user manipulation. `SearchMapMarkers` updates only the changed result annotations and preserves IDs across the list and map. SwiftUI uses shared semantic color and surface components, with public Liquid Glass for floating controls on supported systems. See [flow](docs/UI_NAVIGATION_FLOW.md) and [design system](docs/DESIGN_SYSTEM.md).

V3.2 separates the draft search phase, request generation and committed result batch. The explorer issues one camera fit from a new batch and receives settled viewport events from MapKit. Manual movement cancels any in-flight camera fit and exposes an explicit search action when the viewport changes substantially. The provider and guidance engines remain separate from this presentation logic.

## Route planning

`RoutePlanningEngine` consumes a `RoutingProvider`. It requests one leg at a time and propagates estimated arrivals forward to departure requests, or estimated departures backward to arrival requests. To keep the request count bounded, one leg branches into alternatives. Up to two alternatives survive for a single leg and up to one for a multi-leg itinerary. An alternative recalculates only its affected remaining legs. Providers can supply lane data with a maneuver in a future integration.

`RoutePlanningSession` owns the draft and result generations, route selection and camera commands. A new calculation cancels the last one and waits 450 ms after editing an already calculated draft. Its current-location dependency accepts a recent, sufficiently accurate foreground fix. `RouteFlow` coordinates the planner, search and map picker inside the existing explorer panel. `RouteOverlayManager` owns its lines and markers and keeps V1 measurement and place annotations separate. Manual map gestures release automatic framing. Shared line segments and ambiguous taps preserve the active alternative.

`RouteLibrary` stores editable itineraries, dates, preferences, user-entered names and references in app-local defaults. A current-location waypoint is a symbolic reference. Unsaved MapKit places without a Place ID can be used transiently and can be saved as user-selected map pins. `AlongRouteSearchEngine` samples up to six circles, filters against the selected route geometry and deduplicates results. Its provider is separate from route calculation and from the viewport search state.

## Active navigation

`NavigationSession` owns the lifecycle on the main actor. It consumes a `NavigationRoute` from the V2 selection and keeps a distinct location subscription while the explorer and its location dot are hidden. The same tracker accepts either live input or an explicitly marked DEBUG source. The raw fix, filtered fix and map presentation position remain separate. `RouteGeometryIndex` builds an index and anchors Apple maneuver geometries before guidance begins. `NavigationTracker` limits progress to the active leg and uses repeated reliable fixes for arrival and deviation.

The session is the single owner of route mutations. A generation token, request gate, and preserved waypoint IDs protect replacement and edits against stale completions. A faster-route offer requires a fresh Apple recalculation covering the current corridor, matching stops and preferences, and explicit acceptance. The map uses scoped overlays and an animated navigation annotation. Presentation prediction remains inside the camera frame.

See [Navigation Engine](docs/NAVIGATION_ENGINE.md), [Map Matching](docs/MAP_MATCHING.md), and [Navigation Simulation](docs/NAVIGATION_SIMULATION.md).
