# V7 screen redesign specification

## V7 implementation checkpoint

The owner approved adaptive white and charcoal, teal primary actions and the established blue route. The control inventory below originated in the independent V6.10 audit. Implementation and evidence for the current checkpoint are tracked separately in the [visual QA report](V7_VISUAL_QA_REPORT.md).

| Surface | V7 checkpoint change | Remaining rendered review |
|---|---|---|
| Explorer, location and map layers | Search inset, three legible dock actions, combined map rail, map-only radar consent, direct transit toggle. | Small and accessibility text, landscape, reachability, attribution. |
| Search, categories and place | Direct directions per result with independent row selection, framed keyboard list, explicit empty/error states, full-width Directions and secondary actions. | Czech result and return journeys, keyboard geometry, saved and recent behavior. |
| Route planner and itinerary | Reachable endpoint rows and labels, labeled mode controls, contextual provider selection, preserved optimizer and schedule controls, actual per-route providers and unsupported avoidances. | Ordinary and multi-stop journeys, drag/keyboard accessibility, compare and Apply. |
| Driving, lanes and signs | Adaptive maneuver surface, separate secondary guidance, road-warning and speed instruments grouped near the bottom, motorway context uses the same surface. | Physical distraction, all density modes, warning placement, long road names. |
| Walking, cycling and maneuver preview | Mode-sensitive icons and constraints, shared arrival dock, visible live/preview/manual distinctions and dedicated camera actions. | Real gestures, continuous walking, landscape and zoom ownership. |
| Free Drive | Current road in compact journey area when known, destination action, speed/limit and warning cluster. | No guided state, GPS and foreground lifecycle, actual sound and muted behavior. |
| Transit map, departure board and trip detail | Native markers, source links, exact journey times, observed versus predicted events, served lines, trip detail and local favorites. | Test-fixture visual journey, feed-specific browser checks, physical readability. |
| Transit planning | Provider-backed filters, a detailed timeline and source links. | No-match states, realtime and scheduled cases, operator coverage. |
| Parking, motorway, itinerary, stop arrival and recovery | Motorway matches the adaptive guidance surfaces. Stop arrival and recovery expose one primary action and retain explicit Stay and Continue. The active itinerary changes only after a validated route install. | Dedicated screen-by-screen visual pass, Stay/Continue, park-to-walk, invalid recovery. |
| Saved places, saved trips, parked car and trip summary | Existing system controls and shared surfaces retain their destinations and actions. Parked car gives walking directions primary placement and explains missing GPS. Favorite controls use the shared hit target. | Dedicated consistency, touch-target and accessibility pass. |
| Settings, diagnostics, permission, GPS loss and offline | Settings regrouped by task. Shared state notices use the same presentation. | Confirm every old preference path, all offline/GPS variants and VoiceOver. |

## Journey comparison

The baseline column combines recovered frames with a source trace when the screen was absent from the capture set. The candidate column describes the implemented controls. Simulator and hardware results are tracked in the visual QA report.

| Journey | Baseline | Build 47 |
|---|---|---|
| Search and start navigation | Open the result, open Directions, then select GO. | Choose Directions directly from a result row or inspect the place first. Start navigation names the action. |
| Enable radar | Layer switch and radar settings both influenced visibility. | Map Layers owns the switch and its explicit map consent. Availability and status are visible on the map. |
| Inspect radar | Native annotation tap opened mapped details where rendered. | Route-free tap opens native details with evidence, freshness, known values and explicit unknowns. |
| Enable public transport | Existing map layer switch. | The same layer action in the shared rail opens a named public-transport toggle. |
| Find a transit stop | Pan or zoom to a covered area and select a marker. | The same direct selection, with a separate status and attribution line. |
| View departures | Select a stop for its board. | The same entrance, with distinct scheduled and realtime fields and a visible fetch time. |
| Inspect a trip | Departure row ended at the event summary. | Select the departure to see ordered provider calls and service status. |
| Save a favorite stop | The stop star toggled local state. | The star has a labeled touch target and announces both favorite states. |
| Add a waypoint | Open itinerary then choose a stop and apply the edit. | Add stop stays in the planner. An accepted active route continues while an optional edit calculates. |
| Find parking | Eligible mapped suggestions and a secondary walking action after parking. | Parking continuation commits with the route. The parked-car sheet gives its walking action primary placement. |
| Return from maneuver preview | Preview camera and resume used symbol controls. | The banner differentiates automatic and manual preview. Resume and recenter have explicit roles. |
| Change provider | Through Settings or route preferences. | The planner exposes provider selection in context and shows the actual route provider. |
| Restore navigation | Accepted recovery called Continue, including stationary cases. | The restore sheet shows remaining and historical stops and labels the stationary path Review stopped trip. |

## Historical design proposal

## Visual baseline

The build 45 review traces `ExplorerView`, `SearchContents`, `PlaceDetailView`, `RoutePlannerPanel`, `NavigationScreen` and the controls indexed in the [audit](../audit/DESIGN_AND_CONTROLS.md). The latest screenshot archive found in Actions is [V6.2 simulator screenshots](https://github.com/Brabal01/nova-maps-ios/actions/runs/47120102743/artifacts/15737895007) at `bb3a43fd5447242c87aff08223112c96a2bd7deb`. Its light and dark main map views show truncated Saved and Free Drive labels. Its search result capture shows the map and result panel together with map color bleeding into the sheet. Use these as historical references. Build 45 screenshot capture and rendered inspection are pending.

## Design direction for owner review

Keep the map as the dominant surface and use one connected presentation system. A bottom search dock and a single map control rail position frequent actions consistently. In guidance, one maneuver area owns the top. An ETA dock and a stable warning row own the bottom. Keep the existing map and camera owners.

The recommended appearance uses an adaptive white or charcoal sheet and guidance surface with teal action emphasis and the established blue route. Limit translucent material to the small floating control rail where legible. The alternative retains blue/indigo actions and the existing dark guidance treatment in both appearances. Both variants use the same screen hierarchy and preserve native map attribution. These are conceptual layouts for an iPhone 14 portrait screen.

```text
HOME                         SEARCH                       PLACE
┌────────────────────┐       ┌────────────────────┐       ┌────────────────────┐
│                    │       │ Map and matches    │       │ Map and selected   │
│ Native map    [N]  │       │ share one result   │       │ pin                │
│            [Layers]│       │ batch              │       │                    │
│            [Locate]│       ├────────────────────┤       ├────────────────────┤
│                    │       │ ‹   Find a place × │       │ ‹ Back to results  │
│ Attribution        │       │ Nearby categories  │       │ Place name         │
├────────────────────┤       │ Place   Directions │       │ Verified details   │
│ [ Find a place ] ⚙ │       │ Place   Directions │       │ [ Directions ]     │
│ Saved  Plan  Drive │       │ Place   Directions │       │ Save          More │
└────────────────────┘       └────────────────────┘       └────────────────────┘

ROUTE PLANNER                STANDARD GUIDANCE            FREE DRIVE
┌────────────────────┐       ┌────────────────────┐       ┌────────────────────┐
│ Map and selected   │       │ ↱ 350 m            │       │ Free Drive    Stop │
│ route alternative  │       │ Road name          │       │                    │
│                    │       │ Verified lanes     │       │ Native map         │
├────────────────────┤       │                    │       │             [Rail] │
│ Drive Walk Cycle   │       │ Native map  [Rail] │       │                    │
│ From → To          │       │                    │       │ Attribution        │
│ + Add stop         │       │ Speed / limit      │       ├────────────────────┤
│ Provider · Options │       │ Mapped warning     │       │ Speed / limit      │
│ 24 min · 18 km     │       ├────────────────────┤       │ Current road       │
│ [ Start driving ]  │       │ ETA   Trip options │       │ [ Find a place ]   │
└────────────────────┘       └────────────────────┘       └────────────────────┘
```

In landscape, place guidance in a narrow side panel using measured map insets. At accessibility sizes, allow labeled rows and actions to wrap or stack. Reserve space for map attribution in each orientation and detent. VoiceOver order starts with the current task, then a critical warning if present, task controls and secondary details.

## Screen and control inventory

| Surface | Proposed hierarchy and behavior |
|---|---|
| Main map / permission | Search primary. Saved, Plan route and Free Drive as labeled secondary actions with adaptive widths. Recenter, compass and layers in one rail. A permission strip appears only when location is needed. |
| Search / categories / map results | One entry and Back/Clear pair. Suggestions and categories retain the committed-query boundary. Results and pins share the selected batch. Direction action appears on result rows while the row opens detail. |
| Place / dropped pin | Place name, address or pin coordinates, verified open status where useful, Directions primary, Save secondary, and an overflow for Share and approved external actions. Restore prior selection and search when returning. |
| Planner / alternatives | Labeled transport selection, origin and destination, Add stop, provider and route options, route summary and Start. Match selected route across map and rows. Show fallback and unsupported avoidance close to the route. |
| Itinerary / optimization | Ordered stop rows with move actions accessible without drag, visit and constraint indicators, a dedicated editor, and one Apply action after comparison. Keep actual provider, conflicts and Stop/Cancel visible as appropriate. |
| Driving / display modes | Distance and maneuver first, road name and verified lanes underneath, then map. Speed, limit and warnings stay stable. Minimal shows essentials and enabled urgent alerts. Standard adds immediate travel context. Advanced expands route, sign and upcoming road details. |
| Lanes / roundabouts / signs | Convey selected lane by recognizable emphasis and readable accessibility summary. Use provider-backed exit references, exit numbers and directions. Keep lane order tied to travel direction in all languages. |
| Walking | Prioritize the next path choice and remaining time, with walking orientation and distance scales. Keep the continuous route line visible against map details. |
| Cycling | Use a readable distance and next maneuver, quick pause/mute where useful and fewer large targets. Keep routing choices within supported cycling providers. |
| Maneuver preview | Preview heading, Previous/Next, Center preview where applicable, and a visible Resume guidance action. Gesture completion retains manual camera ownership. |
| Warning / radar | One compact warning slot with symbol and short text. Current speed and posted limit stay legible. Explain mapped coverage and settings in Road Intelligence rather than requiring detailed reading while driving. |
| Free Drive | Current road, speed, limit, relevant road context, camera/road warnings and one action to find a destination. Explicit Stop. Foreground-only lifecycle. |
| Active trip / quick stops | Add next as primary where eligible. Best eligible position, replace destination and full edit are contextual. Explain estimates and constraints. Confirm a replacement and keep accepted guidance live during calculation. |
| Arrival / parking | At-stop title, Continue and Stay, then Remaining itinerary and End. Parking list shows known access, detour and walking details. Parked state provides a direct walking continuation with verified destination. |
| Recovery | Compact restore strip opens reviewed trip, remaining stops, stationary state and reason if review is required. Continue and Discard use distinct labels and outcomes. |
| Saved data | Consistent rows for favorites, collections, trips and recents. Parked car and trip summary use the same action hierarchy. Move, Rename, Duplicate, Share and Delete are comparable across surfaces where available. |
| Settings | Map and appearance, Navigation, Providers, Voice and audio, Road Intelligence and Radar, Traffic, Saved data and recovery, Privacy, Advanced diagnostics. Each row describes its purpose or current value. |
| Failure / offline | Inline status describes the actual limitation. Preserve selection and data on retry where safe. Existing guidance, location uncertainty and unavailable routing each receive distinct status text. |

## Shared interaction rules

Use the existing design primitives to establish one filled primary button, one secondary treatment, named contextual and navigation controls, native toggles, an overflow, a back action and a labeled dismissal. Use at least 44 pt hit targets, with larger frequently used driving actions. State indicators include text or a recognizable symbol. Keep primary placement stable while provider calls or warnings update. Use adaptive type and tabular digits for speed, distance and ETA. Give long Czech labels room to reflow and preserve proper names in both localizations.

Use compact contextual panels for quick map actions and coordinated detents for browsing, planning and trip options. Use dedicated editors only for deeper tasks. Respect keyboard, safe areas, accessible detent adjustment and Reduce Motion. Use haptics for deliberate accepts or toggles and keep ordinary GPS updates free of motion cues.

## Visual evidence plan

Capture matched source revisions and settings for home, search, place, planner, itinerary, optimization, all guidance densities, lane/roundabout/signboard, radar, maneuver preview, Free Drive, parking, arrival, recovery, offline and settings. Record light and dark appearance, supported landscape, long Czech names, large type, VoiceOver order, Increase Contrast, Reduce Transparency and Reduce Motion. Keep named attachments and screenshots tied to the exact run. After the first complete version, review spacing, overflow, alignment, symbol choices, accessibility, motion and map occlusion, correct observed issues and run a final consistency check.
