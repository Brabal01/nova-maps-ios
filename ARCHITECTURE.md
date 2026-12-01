# Architecture

Nova Maps uses one iPhone application target and two test targets. Source folders separate responsibilities within the app target.

| Folder | Responsibility |
| --- | --- |
| AppCore | SwiftUI entry point, appearance timing, geographic values, connection status and diagnostic channels |
| Design | Map controls, adaptive panel, search, place views, settings and accessibility |
| Map | MapKit view bridge, viewport and camera commands, selected pin, measurement and place lookup |
| Location | When-in-use permission. The native map consumes foreground location updates and reports fixes |
| Search | Autocomplete, query generations and a cancellable service boundary for place search |
| Persistence | Local saved references and history for submitted text |
| Settings | Map display, haptics, appearance schedule and distance units |

`ExplorerView` connects the engines and presents their observable state. `MapEngine` keeps frequent viewport changes out of SwiftUI observation. A UUID makes each camera command a one-shot transition. The bridge owns and replaces its annotations and measurement overlay. The app declines stale or inaccurate GPS updates for course following and keeps the last heading when course is unavailable.

`PlaceSearchProvider` separates search state from MapKit requests. Its Foundation query wrappers carry MapKit viewport and completion types. A second provider may bring its own suggestion tokens or map-independent bounds when there is a concrete implementation. The map view is isolated in `MapCanvas`, which is the integration point for future renderers. Search, place resolution and imagery use native cancellation where available and suppress late updates. Diagnostics avoid search strings, coordinates and user identifiers.

The app persists user-defined names, saved references and submitted text. Dropped or typed pins use user-selected coordinates. For Apple results, persistence uses Apple's documented opaque Place IDs, with a network lookup on reopening. Search results and fetched detail content stay in memory while in use. The app has no custom server, analytics or location tracks.
