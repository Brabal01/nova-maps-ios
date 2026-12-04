# Premium UI/UX proposal and interaction audit

Conceptual layouts and source-derived interaction review for build 45. Screen composition, typography and touch observations require device confirmation. Source locations are pinned by the [coverage index](COVERAGE_INDEX.md). UI-001 and UX-001 are the implementation work items.

## Proposed Nova Maps design system

- **Color and depth** · Use the map as the dominant surface. Use Nova teal for a selected action or active focus and reserve the clear blue route for navigation identity. Use neutral adaptive light/dark panels with one material layer. Hazard and error roles use recognizable shapes and words with color. Translucent backgrounds fall back to opaque high-contrast surfaces under Reduce Transparency and where attribution or labels need contrast.
- **Type** · System type with a strong distance metric, large maneuver and regular road names. Use tabular digits for countdown/speed, secondary semantic text for provenance, and scaled labels for all sizes. Give two lines to road names in guidance when necessary. Resolve truncation by moving less urgent information to the drawer. Plan Czech labels and RTL. Never mirror map headings, road arrows or lane travel order as a side effect of interface layout direction.
- **Hierarchy** · A primary button uses one filled treatment per panel. Secondary buttons use a plain labeled row or a bordered treatment. Compact side-rail controls use 44–52 pt hit targets, standard symbols, spoken intent and current value. Destructive actions use an explicit noun and confirmation where loss is consequential.
- **Layout** · Use an 8 pt spacing grid as a base and 16 pt panel inset. Draw route geometry with the existing native renderer. Calculate map focal insets from actual visible control and panel bounds. Keep attribution and selected feature visible at all detents. Default right rail for thumb access with a compact one-column rail, bottom alignment on small portrait screens, and a narrow leading sidebar with side rail in landscape. Reflow rail away from the busiest controls.
- **Motion and feedback** · Crossfade state changes and keep lane/radar visual arrival small and deterministic. Use Reduce Motion to remove animated flight or drawer spring. Do not steal camera ownership on a data refresh. Haptics are optional, for accepted actions and deliberate toggles. Loading keeps an existing selection and disables only conflicting actions. Errors say what is still available and expose a retry at the place of failure.
- **Controls** · Back returns to the preceding context and restores state. Close dismisses the surface. Keep their labels distinct. More holds low-frequency/administrative actions. A persistent title or labels replaces fragile icon interpretation on high-value interactions. VoiceOver order proceeds maneuver, immediate warning, useful map controls, navigation dock and secondary detail. Support Switch Control, adjustable panel detents and keyboard focus restoration. [Apple accessibility guidance](https://developer.apple.com/design/human-interface-guidelines/accessibility).

## Conceptual wireframes

Text diagrams show content hierarchy and relative placement. They do not represent screenshots or production art.

```text
MAIN MAP                         SEARCH                           PLACE
┌─────────────────────┐         ┌─────────────────────┐         ┌─────────────────────┐
│                     │         │ ‹ [Find a place  ×] │         │ map • selected pin   │
│      map            │         │ map · selected area │         │                     │
│       •   [Layers]  │         │ [Search this area]  │         │ ‹ Results       [⋯] │
│           [Locate]  │         │ ───                 │         │ Name                │
│ Attribution         │         │ Results             │         │ Category · Address  │
│ ───                 │         │ Place name    [→]   │         │ Hours · source      │
│ [Find a place     ] │         │ address · distance  │         │ [Directions] [Save] │
│ Saved · Plan · Drive│         │ More results…       │         │ Details below      │
└─────────────────────┘         └─────────────────────┘         └─────────────────────┘

ROUTE PLANNER                    MULTI-STOP                       GUIDED DRIVING
┌─────────────────────┐         ┌─────────────────────┐         ┌─────────────────────┐
│ overview · alts     │         │ map · stop numbers  │         │ ↱ 350 m             │
│      ╲ route ╱      │         │ ───                 │         │ Turn onto Main St   │
│ [Fit]               │         │ Trip · 4 positions  │         │ ↑  ↑  ↱  lanes       │
│ ───                 │         │ A Origin         ▤  │         │ map and route [◉]  │
│ Drive Walk Bike Bus │         │ 1 Visit · 10:30  ▤  │         │ [54] [50]           │
│ ~24 min · 18 km     │         │ 2 Lunch · 12:00  ▤  │         │ ◉ Mapped camera     │
│ Valhalla · Options  │         │ B Destination      │         │ ───                 │
│ [Start navigation]  │         │ [Add] [Optimize]    │         │ 15:10 · 9 min · 7km │
└─────────────────────┘         └─────────────────────┘         └─────────────────────┘

LANE DETAIL                      RADAR / AVERAGE                  FREE DRIVE
┌─────────────────────┐         ┌─────────────────────┐         ┌─────────────────────┐
│ ↱ 350 m · Main St   │         │ ↱ Next maneuver     │         │ Free Drive     [⋯]  │
│  ↑    ↑    ↑+↱      │         │ map and route       │         │        map     [◉]  │
│         Use right   │         │ [54] [50]           │         │   [42] [50]         │
│ map and route       │         │ ◉ Mapped camera     │         │ signal / alert line │
│ details in drawer   │         │ Average 49 · 1.2 km│         │ ───                 │
│ ETA                 │         │ ETA dock            │         │ Road ref · Options  │
└─────────────────────┘         └─────────────────────┘         └─────────────────────┘

PARKING                           SETTINGS
┌─────────────────────┐          ┌─────────────────────┐
│ map · lot · goal     │          │ ‹     Settings     │
│ ───                  │          │ Navigation          │
│ Parking near goal    │          │ Voice · Road data   │
│ Lot A · ~4 min walk  │          │ Route providers     │
│ Access / fee if known│          │ Map and appearance  │
│ [Route via Lot A]    │          │ Search and places   │
│ Walk continues to …  │          │ Library and privacy │
│ More parking options │          │ Diagnostics         │
└─────────────────────┘          └─────────────────────┘
```

The navigation diagrams depict separate states. Combine warnings in one context row prioritized by imminence and validity. When average speed is active, use a small reading with measured/estimated provenance; preserve the primary speed-limit sign and current maneuver. Use native icon ordering and text fallback without fabricating a lane recommendation.

## Screen-by-screen controls and presentation

Paths below point into `Sources/Design` unless noted. Proposal labels are English drafts for paired localization. Standard tap target minimum is 44 pt, including small visual glyphs.

| Surface and current entry | Current interaction or layout issue | Proposal and reuse |
|---|---|---|
| Startup / initial permission, ExplorerView | Onboarding, missing GPS and map states can compete for attention. Alert Done with empty closure intentionally dismisses, Open Settings opens system settings. | Show map and permission strip only when needed. One location request tied to user action, with “Open iOS Settings” and an accessible plain dismissal. |
| Main map / home, ExplorerView:555–661 | Quick action tiles and floating controls coexist with panel search. “Routes” can mean planner or library. | Bottom search entry and three short secondary destinations. “Plan route” with route symbol, “Saved” bookmark, “Free Drive” steering wheel. Map fills remaining viewport. |
| Compass and recenter, MapControls:126,159–203 | Orientation, rotate-to-north and recenter semantics depend on state. Pressing location cycles/picks a tracking behavior. | Label “Recenter on you” and announce following state. Add “Orient north” with compass deviation; optional hold/menu for follow-mode commands. Keep one location action per map. |
| Map 2D/3D and layers, MapControls:159–203,234–288 | Pitch and layers controls are adjacent. Layer choice, surrounding traffic and route traffic appear under multiple entry points. | “Map layers” opens one sheet with basemap choice and layer state. 2D/3D stays on rail only where the state is meaningful. Explain Apple native fallback coupling in traffic detail. |
| Search categories/suggestions/history, ExplorerView:555–604, SearchContents | Category, query, suggestion and history actions coexist across detents. Keyboard steals viewport in expanded state. | Selected category chips change the committed query once. Suggestion rows fulfill autocomplete with one clear action. Group history under recents, retain one clear/back pair and show keyboard only when typing. |
| Search results/map markers/cluster, ExplorerView:244–265,780–792,1305–1326 | Opening result details and then asking for Directions adds a step for route-first intent. Selection context reconstruction can compete with camera movement. | Accessory “Directions to [place]” plus standard result row for details. List and markers stay on the same batch. Cluster marker announces count and zoom intent. |
| Selected marker and dropped pin, ExplorerView:691–709 and MapCanvas | Close vs back depends on source. Pin precision and unavailable detail can look alike. | Compact place card, identity and address/coordinate, one explicit Back to results or Close pin action and a clear detail error if resolving fails. |
| Place details, PlaceDetailView:310 onward | Conditional facts, enrichment and external actions can raise visual density. | Title and pertinent facts first. One Directions primary, Save secondary, overflow for Share and approved external opens. “Hours unavailable” only where decision-critical. |
| Route planner/mode, RoutePlannerPanel:120–186,490–548 | Mode, alternatives and calculate states are distributed around draft controls. Provider settings live outside task. | Labeled mode bar with adaptive widths, provider badge that opens one route options panel, calculated route and one explicit “Start [mode]” after selection. Disable modes with reasons. |
| Route alternatives/preview, RoutePreviewViews:215 onward | Map and list expose the same objects, while delay and fallback can require reading extra labels. | Select via compare rows or map. One identity in both. Show travel time, caveated traffic, selected provider and unsupported preferences at the point of comparison. |
| Multi-stop and waypoint editing, RoutePlannerPanel:227–242,394–423, RouteWaypointEditor, RouteWaypointDetailsView | Lock, make origin/destination, drag, remove, times and notes need several controls. | Stable ordered list, accessible move earlier/later in each row menu, badge only for locked or constrained, one detail editor. Inline ten-position message. Shared edit controls with navigation when stopped. |
| Optimization/projected schedule, RouteOptimizationViews | Candidate, permission and conflicts need differentiated actions. | Show before/after timeline and one “Apply route”. Highlight actual route, measured benefits and specific conflicts. Preview dismiss preserves draft. |
| Saved places, collections and saved trips, SavedPlacesView, RouteLibraryView | Collections, trips and pinned places use separate actions; repeated rename/share/reorder entries. | Common library shell with Places, Collections and Trips. Row context menus for Rename, Share, Move, Duplicate and Delete. Restore unfinished trip in planner entry. |
| Drive, NavigationScreen:608–711,843–925,985–1239 | Competing cues, rail, drawer and overlays. Some icon and gesture states use the same container. | Persistent primary maneuver, nearby lanes and stable compact ETA dock. Standard adds contextual advice. Advanced can expand details. Minimal preserves urgent conditions in a single slot. |
| Walking and cycling, NavigationScreen and NavigationLocationProvider | Some common controls reflect driving concepts. Device motion and handling differ by mode. | Same guidance hierarchy with mode-appropriate scale and semantics. Walking emphasizes next decision and remaining duration. Cycling uses larger and fewer targets with pause and voice accessible. |
| Maneuver preview, NavigationScreen:781,1609–1672, ManeuverSwipe | Both swipe and optional controls make return less discoverable. | Label “Maneuver preview” with accessible Previous/Next and visible “Resume guidance”. Name preview recenter separately “Center preview”. Maintain manual preview camera ownership. |
| Lane guidance and motorway signage, LaneGuidanceStripView, HighwaySignboardView | Lane visuals, multi-arrow evidence and sign detail can compete. | Integrate lanes directly under maneuver. Supplemental sign chips carry exact exit number and branch/road ref. Accessible summary names only verified recommendations. |
| Speed, radar and average section, RoadIntelligenceViews, NavigationScreen:938–968 | Outputs and toggles are separate. A visible alert can be silent. Active average section can disappear on a tile swap. | Speed and posted limit in paired stack with accessible units. Radar row explains mapped provenance, output state and relevant section. Preserve legally required suppression and expected warning priority. |
| Free Drive, NavigationScreen | No route by design. Speed and road content competes with guided-style controls. | Named Free Drive header, road and speed in bottom dock, one Stop Free Drive action with obvious target. Keep visual/audio cues eligible only in foreground. |
| Navigation voice and route controls, NavigationScreen:843–925,1216 onward | Top mute/pause voice and drawer choices risk confusion with pausing the trip. | One speaker state control with “Mute guidance”/“Unmute guidance”, repeat near current cue, trip pause/resume and end clearly labeled in drawer. Route overview recognizable as map scale. |
| Edit remaining / place on route / stop insert, NavigationStopEditor, NavigationPlaceActionSheet | Next/best/replace and override flow can be dense, stale or disabled. | Keep “Add next” primary where safe. Include detour estimate and conflicts. Keep complex editing behind stopped-gate with explicit reason. Confirm destination replacement and constraint overrides clearly. |
| Arrived at intermediate stop, NavigationScreen:1252 onward | Continue and Stay must remain distinguishable at road speed. | “At [stop]” with Continue, Stay and expandable Remaining itinerary. Explicit Stay persists and cannot be overridden by movement. End as a separated destructive control. |
| Parking and motorway, NavigationStopEditor, MotorwayAssistantView, ServiceAreaListView | Parking confirmation includes expected detour uncertainty. “Ahead” does not guarantee connected access. | Compact parking/service list with routeable entrance if verified, detour preview, mapped provenance and actual route confirmation. “Nearby mapped services” until ahead/access are established. |
| Parked car, ParkedCarView | Save/Edit/current coordinates and walking actions need explicit ownership. | Parked-car pin and timestamp, one “Walk to car”, secondary notes/floor and Delete with meaningful confirmation. |
| Recovery, NavigationRecoveryView | Record, review-only and active navigation actions need to communicate what is known before resume. | Home restore strip opens itinerary state once. Shows original stop, changed/unavailable entities and reason. Distinguish Continue, Stay and Discard. Never auto-install uncertain records. |
| Trip summary, TripSummaryView | Planned and measured values can appear equally exact. | Show observed totals with location-coverage meaning, planned reference in detail, completed/skipped status and deliberate export controls. |
| Settings root/default, SettingsView | Nested providers, route preferences, units, appearance, traffic and destructive resets. | Group by map, navigation, providers, library/privacy and diagnostics. Show current choices in subtitles. Scope reset and retain appropriate confirmation. |
| Provider settings, SettingsView:473–778 | Controls can imply unsupported preference or inactive capability. Several similar traffic and place menus. | Actual provider and per-mode support matrix at point of selection. Show configurable options only where relevant with explanatory footer. Keep API keys out of copy/share. |
| Road Intelligence settings, RoadIntelligenceViews:247–365 | Many switches in one form. Mobile switch is deliberately disabled and explained. Camera category, channel and warning distance interactions deserve separate sections. | Map Data consent, Speed, Camera warnings and Advanced. Replace inactive mobile toggle with info row, expose eligibility at runtime, route people to channel settings. |
| Voice settings, NavigationSettingsView | Language, voice, alert-only and volume mixing need clear preview behavior. | Voice mode picker plus explicit sample test when available. Announce loading and missing voice. Clarify that mute covers radar audio. |
| Diagnostics, NavigationDiagnosticsView | Dense technical breakdown and several counters with no direct recovery action. | Overview first, source and reason disclosure grouped by subsystem, export review with size and retention terms. |
| Loading/error/offline/GPS loss/empty, ExplorerView, SearchContents, NavigationScreen, RoutePlannerPanel | Loader and failed-result UI vary. “No data” can mean empty, stale, unauthenticated, denied or offline. | Status row keeps context and separates “Searching”, “Unavailable offline”, “No matches”, “Permission required” and “Waiting for GPS”. Retry supported operations. Do not issue speculative turns. |

## Button audit disposition

The [static control inventory](COVERAGE_INDEX.md) includes buttons, toggles, menus, navigation links, gestures, steppers and context actions. The table above covers their significant user journeys at screen level. Static inspection identified intentionally empty cancel/dismiss actions in Settings and location alerts. Those dismiss by framework behavior. The disabled mobile switch has an explanation. The settings reset/clear cache and collection/route removal actions have different scopes and should retain clear labels. Waze has no action. The broken Free Drive warning is a production event connection, rather than a no-op button.

| Control family | Proposed location, size, state and semantics |
|---|---|
| Search | 52 pt main-map bar, magnifier and “Find a place”. While loading keep Clear and Back usable, announce result state. |
| Call-to-action | 50–56 pt in lower panel, visible verb and contextual destination. Progress text such as “Calculating route”, keep an accessible Cancel. |
| Recenter, compass, pitch, layer | 48 pt compact rail, relevant SF Symbols. Requested action is accessibility label and selected/following value is separate. Disabled recenter offers permission or GPS explanation. |
| Pause voice / trip pause | 48 pt speaker in driving rail, label the next action. Trip Pause/Resume is a labeled drawer row. Keep existing accepted navigation visible during optional request. |
| Add Next / Replace / Skip | 48–52 pt contextual sheet actions. Show affected stop and route. Gate detailed nonurgent edits by safe state and give a reason. Keep Cancel available while route is pending. |
| End or destructive clear | 44 pt minimum and visually separate. Name affected data or trip, with targeted confirmation. |
| Choice chips and toggles | 44 pt minimum, selected traits and status. Retain committed choices across detents. Unsupported features get a visible explanation without pretending to apply. |
| Sheet back and close | 44 pt minimum. Close is labeled “Close [panel]”. Back names prior task, e.g. “Back to results”. Use one persistent placement. |

### Sheets and panels

Use compact contextual cards for a selected place or a simple alert; a reusable detent panel for search, planner, route preview and live trip options. Expanded modal sheets are for complex stop details, recovery review and system pickers. Use NavigationStack for settings/library depth and native sharing. Label the adjustable handle and expose an alternate VoiceOver action. Delay keyboard focus until user input where restore is intended. Keep collapsible/map-interactive background only when it preserves selection predictably. Confirmation dialogs are for irreversible changes, commitment to a specific reroute, or explicit data/constraint choices.

### User journeys

Tap estimates count deliberate taps and the keyboard submit. They exclude typing, network waits, scroll, initial authorization and optional confirmations unless listed. Actual tap counts depend on the state and detent.

| Journey | Current source-derived path | Proposed path and target |
|---|---|---|
| Search to guided route | Search → submit → result → Directions → Start, approximately 5. | Search → submit → Directions on row → Start, 4. |
| Find restaurant | Expand/search entry → Restaurants shortcut → result, 2–3. | Restaurants contextual shortcut → result, 2; retain viewport. |
| Select map feature | Tap feature → compact details, 1, with async resolve. | 1, preserve result/marker state and lightweight loading. |
| Save favorite | Select place → Save → choose collection as shown, 2–3. | Save as common default, 2; collection optional in menu. |
| Change routing provider | Settings → Routing provider → choice, 3 or more from map. | Route options/provider chip → choice, 2 from planner. |
| Change mode | Plan → mode chip, 2 from map. | 2 with readable, stateful mode names. |
| Add intermediate stop | Planner → Add stop → search/pick or map → confirm, around 4. | Planner → Add stop → choose, around 3, with summary and undo. |
| Optimize trip | Itinerary → Optimize → review → Apply, usually 2–4 taps plus any provider consent. | Optimize → Apply, 2 once in itinerary. Keep consent and infeasibility review. |
| Fuel stop while driving | Driver Options / Motorway → fuel → place → Add next → confirm where appropriate, roughly 4–5. | When safe, Services → Fuel → candidate → Add next, 4. Preserve explicit replacement approval. |
| Find parking | Near destination prompts suggestions, or parked-car / route workflows. Typical prompt → candidate → confirm, 2–3. | Nearby parking → candidate → route confirmation, 2–3 with access and walk context. |
| Resume live after preview | Recenter-related button behavior depends on preview state and current authority. | One labeled Resume guidance action. |
| Change orientation | Compass cycle or settings profile, 1–multiple. | One tap for orient north, menu for alternate persistent mode. |
| Change voice | Options/Settings → Navigation/Voice → choice, 3–4. | One mute/unmute tap live; settings detail for language and voice. |
| Enable Road Intelligence | First use consent or Settings → Road intelligence → toggle. | Preserve informed first-use consent; direct settings link from unavailable Road Data row. |
| Review radar settings | Settings → Road intelligence → camera section, 2 taps plus scroll. | Road Intelligence → Camera warnings dedicated section, 2; status summary surfaced in driving mode. |
| Resume interrupted trip | Recovery notice → review → Continue, approximately 2–3. | 2 for valid stored itinerary; review-only path retains resolution and explicit consent. |

### Visual acceptance

On iPhone 14 validate portrait and landscape with standard and largest accessibility sizes, light, dark and increased contrast. Use Czech longest fixture names and an RTL system locale to check layout direction. Keep map attribution, incident and traffic provider provenance visible. Inspect VoiceOver and short/long press behavior on all visible driving actions. Verify camera ownership and disabled-state explanation. Test reduced motion and transparency, permission denial, stale GPS, slow search, no match, detent drag, preview return and route-calculation cancellation. Current and proposed tap counts should be measured on the same scripted journeys before comparing.

