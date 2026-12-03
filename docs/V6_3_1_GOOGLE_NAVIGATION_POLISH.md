# V6.3.1 Google Places research and navigation polish

Nova Maps 1.5.4 build 15 branches from V6.3 at e61210e. Apple MapKit and MKDirections remain the defaults. The application still targets iOS 18.

| Area | Cause and implementation |
| --- | --- |
| Google Places | Official Places UI Kit requires billing, a Cloud project and a key. The consumer web clients examined have undocumented data interfaces and no authorization for Nova Maps' use. Apple, Photon/OSM and Hybrid remain available under Search Experience 2.0. [Provider decision](GOOGLE_PLACES_INTEGRATION_POLICY.md) |
| Roundabouts | The instruction recognizer matched an initial “Vyjeďte z kruhového objezdu” but missed Apple’s “Z kruhového objezdu vyjeďte…” form. The planner also used a separate structured-only icon check. The canonical resolver now recognizes the Czech repro, inflected exits and supported international text forms. The rendered exit arm uses geometry when available and the travel arc honors driving side. The HUD, planner, preview and voice consume the same maneuver result. |
| Maneuver preview | V6.3 used a 15-second interaction timestamp that was not reset at list boundaries, a distance-only safety trigger even when stationary, and a gesture that only acted at release. The controller now tracks a monotonic interaction deadline and a live approach sample. The UI follows the drag and cameras supersede prior previews. [Policy and behavior](MANEUVER_PREVIEW.md) |
| Traffic | The prior separate MKPolyline overlays could draw fill and congestion with different path simplification and cap behavior. Native Apple colors belong to map tiles and can appear adjacent to the route as zoom changes. The active driving renderer uses one casing and one fill mask per continuous leg and preserves map overlay identity for repainting. Point-only warnings produce markers. Structured route paint and incidents show provider attribution, and demo overlays carry a simulation label. Apple routes are excluded from external matching and transfer. [Providers and limitations](GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md) |
| Bottom panels | The shared explorer grabber and navigation drawer previously snapped on release. The shared panel now tracks vertical gestures locally, honors scroll position and axis, and publishes settled map insets. Saved Places retains its native interactive detents. [UI flow](UI_NAVIGATION_FLOW.md) |

## Verification

Regression cases cover the Czech instruction and other languages, canonical preview selections, ten consecutive steps, inactivity and gesture resets, stationary and imminent approaches, route invalidation, route overlay reuse, pixel-level traffic width at two zooms across tile clips, separate native traffic and panel gesture routing. See [project status](PROJECT_STATUS.md) for the actual build, test and device results.

## iPhone 14 acceptance

1. Install the V6.3.1 SideStore IPA over V6.3 and check saved places, appearance, traffic preferences, permissions and background speech. Repeat a fresh installation and launch in LiveContainer if it is in use.
2. With iOS and the app in Czech, approach the Silnice 55 roundabout reported in V6.3. Compare the planner list, current instruction, following instruction, preview and spoken prompt. Repeat with an English instruction and a route in a left-hand traffic region where available. Confirm that a known exit is inside the ring and that an unknown one leaves the center blank.
3. Use a route with at least eleven upcoming steps while safely stationary or as a passenger. Swipe ten times, reverse direction, drag slowly and release, and repeat at the boundary. Confirm the latest step and camera win. During a controlled drive or ride, verify the 30/45-second deadlines, an active gesture at expiry, stationary preview by a junction, resumption and immediate recalculation. Walk to a turn to verify the adaptive return with no inactivity deadline.
4. On the same Prague route, pan and zoom from city overview through street, junction and 3D views with surrounding traffic and optional Apple fallback off and on. Compare against a supported independent route with measured segments, or a visibly labeled Debug fixture on a simulator. Confirm that only verified segments replace the full inner fill and that traveled gray stays inside the casing. Apple map traffic visibility varies by scale.
5. Slowly and quickly drag the search, place, dropped pin, route planner, route preview and navigation panels. Check scrollbar routing, top-of-scroll collapse, place carousel, keyboard, 2D/3D camera, map attribution, VoiceOver and Reduce Motion. Exercise saved places in its native sheet. Record any frame pacing with Instruments before reporting a performance number.

Use the Fast IPA for device work. Automated iOS suites are intentionally outside that workflow.
