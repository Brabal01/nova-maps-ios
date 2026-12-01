# Test plan

## Automated

| Suite | Coverage |
| --- | --- |
| GeoPointTests | English and Czech coordinate formats, bounds, date-line distance |
| SettingsAndLibraryTests | Night schedule, units, defaults, saved roles, deduplication and deletion |
| SearchEngineTests | Late or cancelled results cannot replace a newer query. Region scope travels with the active request |
| ExplorerSmokeTests | Launch, enter coordinates, render a dropped pin, open Settings |
| RoutePlanningTests | Request flags, forward and backward schedules, totals, alternative selection, partial failure, cancellation, offline state, waypoint order and toll facts |
| RouteLibraryAndSpatialTests | Preferences, persistence, route-history deduplication, GPS privacy, corridor filtering, date-line geometry and handoff URLs |
| RoutePlannerSmokeTests | Open the planner, replace current location with typed coordinates, open route history and return to the explorer |

Run `bash scripts/test-ios.sh` after XcodeGen generation. The script waits for simulator boot and lets Xcode retry a failed test once. Review both attempts in the log if a retry occurs. Automated search tests use a controlled response fixture and make no live requests. The coordinate UI smoke test can run without a place service response. Consult [project status](docs/PROJECT_STATUS.md) for executed results.

## Simulated location

Import `fixtures/PragueWalk.gpx` through Xcode's **Debug > Simulate Location** menu during an attached simulator session. Check the permission prompt, follow mode, stopping follow by panning and camera behavior when fixes stop. The fixture is a short sequence of manually authored positions for QA. It does not model compass hardware or car-speed behavior.

## Physical iPhone

1. Install through SideStore and launch at least once on iOS 18 and once on the current iOS when devices are available.
2. Check permission denial, allowing later in Settings, approximate location and location recovery after backgrounding. Walk outdoors to check the course camera. Test vehicle motion only as a passenger.
3. Switch all map styles, toggle traffic, tilt to 3D, restore north, drop a pin and measure between two points. Try an area with and without Look Around coverage. Test airplane mode and reconnection.
4. Switch to Czech and English. Exercise VoiceOver, Reduce Motion, accessibility text sizes, portrait and landscape, dark mode and local expiry/reinstallation through SideStore.
5. Search for an address, business, city and transit stop. Inspect a detail with available contacts and one with sparse data. Save and reopen a named place and a coordinate pin. Verify history deletion.

| Location | Foundation check | Later travel regression |
| --- | --- | --- |
| Olomouc | Search Horní náměstí, save a named pin, check traffic and categories | City traffic, tram transfers, roundabouts |
| Prague | Search Malostranské náměstí and compare map styles | Complex junctions, pedestrian routing, metro without GPS |
| Brno | Find Brno hlavní nádraží and search within the viewport | Urban driving and transfers from train to tram |
| Valašské Meziříčí | Search with diacritics, place a pin and test sparse coverage | Roundabout approach and regional bus/train interchange |
| Vienna | Search Wien Hauptbahnhof and Austrian addresses | Motorway transitions and rail/metro connections |
| London | Search Waterloo, test UK number/address display and Look Around availability | Dense pedestrian access, complex junctions and interchange |

The later travel regression column describes future test cases for route and transit functionality.

## V2 live integration and device checks

The following checks use MapKit's live data or physical hardware. Use the iOS 18 minimum and a current iPhone where available. Dates, alternatives and toll data can vary. Fixed fixtures cover the planning and persistence logic in CI.

| Scenario | Check |
| --- | --- |
| Olomouc → Prague by car | Request a real route, compare available alternatives by card and map line, and confirm the selected route stays prominent on shared segments |
| Olomouc → Brno by car | Compare default, avoid highways and avoid tolls. Verify warnings for any returned route that still includes them |
| Valašské Meziříčí → Olomouc | Compare leave-now with a future departure. Confirm the local display time and update timestamp behavior |
| Olomouc → Brno → Vienna | Add, edit, remove and drag intermediate stops. Compare arrivals at each stop and work backward from a chosen arrival time |
| Central Olomouc walk | Inspect a short route and maneuver focus. Try identical endpoints. On iOS 26+ also check cycling coverage with Apple |
| Search along the route | Find a restaurant, petrol station and parking. Verify map markers, open details and add a restaurant and petrol station to the correct legs |
| Pick points on the map | Choose and confirm start, destination and intermediate stops with a long press or the center tool. Test address fallback and cancellation |
| Saved trips and history | Save, rename, delete, reopen and edit a saved itinerary. Verify history deduplication, individual deletion, clear and opt-out |
| Share and open in Apple Maps | Verify the Share Sheet, optional current GPS sharing, stop order on iOS 18.4+ and endpoint fallback on older iOS releases |
| GPS, offline and cancellation | Deny location, plan from a different start, enable airplane mode and retry after reconnection. Make rapid changes and verify that stale results cannot reappear |
| Return to the explorer | Close the planner, verify route layers disappear and repeat the Foundation checks on all map styles. Exercise VoiceOver, Dynamic Type and the keyboard |
