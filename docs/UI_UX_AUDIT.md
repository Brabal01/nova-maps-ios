# V3.1 UI and UX audit

## Baseline and evidence

The baseline is V3 at `73d7ac6f656afe84fab2287058cb5b8dd6db9d70`, the head of open PR #2. The UI was inspected in source and in the actual screen recording from the V3 iPhone simulator run 46763332527. At 6 seconds its explorer left roughly half the height to the map after system bars and the default search panel. At 13 and 16 seconds the recording showed Apple business labels once a close viewport and tiles were available. The recording predates the final V3 voice selector adjustment, which was inspected in source. No physical-device coverage was inferred from the recording. [Baseline diagnostics](https://github.com/Brabal01/nova-maps-ios/actions/runs/46763332527)

| Classification | Evidence at V3 | V3.1 change |
| --- | --- | --- |
| UX issue | `ExplorerView` opened at `.middle`. A handle, search row and category column consumed valuable map area on first launch. Four map buttons lived in one corner while Free Drive and debug simulation lived in another | Start with a compact search dock. Put everyday controls near it and contextual commands in one map control group |
| UX issue | Editing search cleared the selection and raised the panel automatically. The shared panel height was used for browsing, details and some in-progress map selection | Use mode-specific defaults and keep a stored return context from detail. Give map selection priority over scrolling form content |
| Bug | `SearchEngine` delivered actual result items to the list. `MapCanvas` only rendered the currently selected pin and route-proximity markers, so the main search result set had no map representation | Reconcile search markers by result ID, cluster unselected results and share the same selection between map and list |
| Bug | The main map camera used a fixed center and 1,500 m distance on selection. A subsequent panel resize only refit route previews | Fit the selected place and route to the visible viewport with reserved control margins. Preserve manual pans |
| Bug | Distance measurement could retain its origin through planning or other modes and exposed two cancel controls in different states | Make measurement a separate panel context and clear it before route or navigation transitions |
| Bug | Ending Free Drive or the Debug simulation cleared the stored live itinerary because all exit paths shared unconditional cleanup | Keep an unrelated recovery snapshot when leaving an unguided or simulated session |
| UX issue | Details placed permanent coordinates ahead of saving, contact and imagery | Prioritize directions, saving and sharing. Keep secondary actions behind a disclosure |
| UX issue | A ready route still put endpoint controls, schedule and avoidance preferences before alternatives. The common pane had no dedicated map-first preview state | Show the selected route and primary action first. Expose editing and options on demand |
| UX issue | Driving, walking and Free Drive shared the same main panel structure. The driving summary displayed full date strings and vertically stacked ancillary content | Separate summary behavior by guidance context. Use compact ETA, time and distance and keep secondary commands in a menu |
| Working | The V3 navigation engine, Apple routing and turn text, provider-backed searches, route editing and native map feature selection are functional surfaces | Continue using their existing model and public API boundaries |
| Not implemented | Google Places, transit feeds, offline maps, lane and speed data, structured maneuver types and live parking occupancy have no verified provider in the current app | Keep roadmap milestones and omit their controls until they have real data |

## Why the map showed fewer businesses

1. **Apple basemap labels** use Apple styling, coverage, zoom and rendering decisions. V3 did not deliberately disable the Standard or Hybrid POI display filter. Its initial roughly 320 km viewport cannot be expected to label neighborhood businesses. Pure imagery has a different annotation model. Visible Apple POIs are selectable when exploring or picking a waypoint.
2. **Apple search results** come from `MKLocalSearch` or `MKLocalPointsOfInterestRequest` after a user action. A scoped search uses the current region and a nearby category intentionally samples a smaller area at broad zoom.
3. **Nova Maps annotations** in V3 consisted of selection, measured points and route-specific annotations. V3.1 renders actual main search results as a separate lifetime-bound layer.
4. **Future place sources** remain on the roadmap. The app does not fetch business data on map movements.

[Apple POI sample](https://developer.apple.com/documentation/mapkit/interacting-with-nearby-points-of-interest) · [Local search regions](https://developer.apple.com/documentation/mapkit/mklocalsearch/request/region) · [Apple material guidance](https://developer.apple.com/design/human-interface-guidelines/materials)
