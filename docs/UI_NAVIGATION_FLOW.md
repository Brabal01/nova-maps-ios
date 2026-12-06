# UI navigation flow

## V6.3.1 panel gestures

The explorer and the navigation drawer share an interactive height control. Content tracks a vertical drag and retains its exact release height within the panel's bounds. A relative position adapts to a change in window height. A scroll gesture beginning below the top stays with the scroll content. A downward gesture beginning at the top can collapse the panel. Horizontal carousels keep their own gesture. The map receives settled insets, so it avoids camera fitting and overlay updates during the drag. Button and VoiceOver actions still offer named presets. Direct manipulation works with Reduce Motion enabled and programmatic panel transitions honor the preference. Saved Places keeps system presentation detents and keyboard handling.

## Ownership and returns

`ExplorerPresentation` owns the browse, search, place and measuring contexts, the chosen panel height, one settings/layers/saved-places sheet and the return context for a selected place. The existing `RouteFlow` owns route editing, preview, waypoint picking, library and maneuvers. The existing `NavigationSession` owns guided and unguided navigation. The explorer and navigation map surfaces are mutually exclusive.

| Context | Presentation and controls | Return |
| --- | --- | --- |
| Browse | Compact search dock with routes, saved places and Free Drive. Location and display are in one map control group. Compass appears when useful | Base context |
| Search | The focused field expands with keyboard, recent searches, suggestions, categories and saved places. A result list can collapse to the map. A scoped search uses the current region on explicit action | Cancel clears the current result layer and returns to browse |
| Place | Medium detail in the existing panel. Directions, save and share precede contact data and coordinates. Imagery has a separate viewer when a public scene is available | Back restores the originating result list or browse context |
| Measurement | Compact measurement result and Done action. Tap the map to place or replace the second point | Return to the detail. Planning clears the measurement before starting |
| Route edit | Mode, endpoints, ordered stops and a disclosure for schedule and preferences | Close restores the prior explorer context |
| Route preview | Calculated alternatives and a real Start or Apple Maps handoff. Editing, maneuvers and library are separate child panels. Compact overview retains a way to expand | Maneuvers, map picking and library return to the same draft or preview |
| Waypoint on map | Compact panel leaves the viewport for pin selection and confirmation | Confirm or return to the editor without clearing other points |
| Driving | Readable instruction card, route line, speed, ETA and distance. Voice, camera and End stay easy to reach. Secondary steps are in a menu | End returns to the explorer and preserved route context |
| Walking | Walking symbol, instructions and remaining progress. Heading uses existing compass and GPS policy | End returns to the explorer |
| Free Drive | Minimal map state with heading, speed, 2D/3D, layers and End | End returns to browse and preserves unrelated live recovery |
| Settings and imagery | Native settings stacks and sheet. Look Around opens from an available inline preview | Dismiss returns to the launch context |

## Camera and marker lifecycle

Bottom and top safe-area insets resize the native map view itself. The camera fits a rectangle inside the resulting bounds and leaves asymmetric margins for controls and attribution. A short debounce handles panel and keyboard changes. A pan, pinch or rotation cancels follow-on place and route fitting. Live tracking and navigation camera commands continue using the existing location engine. On short viewports the navigation marker's forward camera offset is smaller.

`SearchMapMarkers` reconciles result IDs into MapKit annotations. It clusters inactive results and unclusters the chosen item. List and map use the same result ID and place detail. Markers stay available while reviewing a result and leave when search is cancelled or another map context owns the surface. The visible-area action reuses the original query. Camera movement creates no search request.

`InterfaceFixtures` is a Debug-only screenshot aid. It requires a UI-testing launch argument, uses a dedicated preferences suite for fixture search and route history and marks synthetic provider output on screen. Navigation playback remains separately labeled and isolated in Diagnostics.

## V3.2 confirmed search and area refresh

Typing schedules a cancellable `MKLocalSearchCompleter` call. Completions appear as suggestions without geographic pins. Submitting a general category uses `MKLocalPointsOfInterestRequest` and an appropriate region. Other text uses a natural-language request and a chosen completion uses `MKLocalSearch.Request(completion:)`. Each path accepts real `MKMapItem` coordinates through the provider and commits one deduplicated batch. Selection belongs to the explorer and preserves that batch.

A new general submission stops tracking, cancels pending location-follow intent, lowers the sheet and replaces old results when the response arrives. The camera fits a robust geographic group drawn from up to 40 ranked results, and the complete returned list remains available. The fitting geometry excludes an isolated distant point only when a clear majority forms a group. Native map businesses still use MapKit’s own filters and density.

After manual movement, MapKit’s region completion event can surface a single floating area action. Search remains explicit and retains the old batch during the scoped refresh. Pending camera adjustments cancel when the user takes over. A camera move made by the app does not trigger a network request.
