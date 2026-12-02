# UI state matrix (`AppUIState`)

## V5.1

V5.1 resolves settings, layers, saved places and transit planning explicitly. A modal wins over underlying explorer state. Expanded sheets, measurement and waypoint picking suppress floating controls. Dismissal restores the underlying draft or selection. Transport selection stays pinned in both planning and alternatives. In wide landscape the detail region sits next to the map.

Every screen context has a single authoritative state in `ExplorerPresentation` / `NavigationSession`. Components outside the active state are not rendered simultaneously.

| State | Primary surface | Visible chrome | Hidden chrome | Keyboard | Camera state |
| --- | --- | --- | --- | --- | --- |
| `browse` | Explorer map | Compact search dock, quick actions (Routes, Saved, Free Drive), map controls (Layers, Location, conditional Compass) | Route overlays, navigation HUD | Dismissed | `freeBrowsing` / `followUser` (local initial zoom on first fix) |
| `searchActive` | Explorer map + keyboard-safe sheet | Pill search bar, circular close `×`, compact Recents card, Find Nearby grid, suggestions | Map floating controls, route overlays | Active (scroll above keyboard) | Preserved |
| `searchResults` | Explorer map + half-height sheet | Compact result rows with distances, clustered map markers, "Search this area" pill after manual pan | Navigation HUD | Dismissed | Fits result cluster |
| `placeDetail` | Explorer map + medium sheet | Place heading, category, address, distance, Directions / Save / Share / Look Around | Search suggestions | Dismissed | Focuses selected place |
| `measurement` | Explorer map + compact bar | Geodesic distance readout, Done action | Map controls, search markers | Dismissed | Preserved |
| `routePlanning` | Explorer map + planner sheet | Always-visible mode pill switcher (`car`, `walk`, `bike`, `transit`), waypoint card, `Now ⌄` / `Avoid ⌄` pills | Browse quick actions, search markers | Only when editing waypoint | Fits draft |
| `routeAlternatives` | Explorer map + preview sheet | Mode pill switcher, selected route card with green `GO` button, alternative cards, transit line badges, steps/edit actions | Browse quick actions | Dismissed | `routeOverview` fitting all alternatives |
| `drivingNavigation` | Navigation map | Dark maneuver HUD, top lane strip (when active), roundabout exit pill, road shields, circular speed limit + speed, 3-column bottom bar + End | Explorer dock, transit network overlays | Dismissed | `followRoute` (3D speed-adaptive) |
| `walkingNavigation` | Navigation map | Dark maneuver HUD, walking symbol, bottom bar + End | Car speed limits, cameras, lanes | Dismissed | `followRoute` (pedestrian zoom) |
| `cyclingNavigation` | Navigation map | Dark maneuver HUD, cycling telemetry, bottom bar + End | Car speed limits, cameras, lanes | Dismissed | `followRoute` (cycling zoom) |
| `transitNavigation` | Navigation map | `TransitNavigationView` (line badge, headsign, platform, remaining stops, live/estimated badge, next leg) + bottom bar | Car HUD, speed limits, cameras | Dismissed | `followRoute` / `routeOverview` |
| `freeDrive` | Navigation map | Minimal top status (if needed), speed & road context, compact Free Drive bar + End | Maneuver HUD, explorer dock | Dismissed | `followUser` |
