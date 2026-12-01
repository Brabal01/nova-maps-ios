# Route matching

Matching uses the selected Apple route polyline and its leg/step geometry. The engine converts the active leg to indexed segments with local projection, cursor distance and bearing. The route-wide grid uses wrapped longitude and 0.003-degree cells. Subdividing segments at roughly 145 m keeps index entries bounded; each GPS fix queries nearby cells and scores only relevant candidates. The index is reused while navigating a route.

The score blends lateral residual, heading, previous verified offset and plausible travel since the previous fix. Opposite headings can still identify the same route axis so reverse travel remains detectable. Candidates on distant parts of a self-crossing or repeated route are penalized by continuity. Similar scores on separated cursor ranges and a large lateral residual lower confidence. Low-confidence matches preserve verified progress and render filtered GPS positions instead. Reliable forward movement updates a hysteretic cursor. Arrival and instructions use the tracked cursor and GPS measurements.

| Threshold | Driving | Walking |
| --- | --- | --- |
| Maximum accepted horizontal uncertainty | 45 m | 37 m |
| Maximum horizontal uncertainty for critical events | 26 m | 18 m |
| Stale fix timeout | 12 s | 14 s |
| Minimum speed before GPS course steers heading | 2.8 m/s | 0.9 m/s |
| Base deviation corridor before uncertainty adjustment | 24 m | 15 m |
| Base arrival radius | 34 m | 22 m |

The larger driving corridor permits higher speed and freeway curvature. Walking uses stronger positional thresholds and more time before escalating a deviation. The deviation corridor grows with uncertainty. Three moving samples spanning at least four seconds driving or five seconds walking are required, with hysteresis upon re-entry. Opposite travel requires a reliable match, an opposing course of at least 135 degrees and sufficiently decreasing route offsets over several samples. It indicates disagreement with the planned direction. The engine has no legal-direction or wrong-lane assertion.

Arrival uses the active leg endpoint, credible GPS proximity, route alignment and at least two measurements spaced by a span of 1.2 seconds or more. At crossings or under poor GPS the cursor may stay behind the physical vehicle. The sensor filter rejects implausible jumps and bad or old input, holds reliable driving heading when stationary, and allows a credible compass in walking. Angles take the shorter arc around zero degrees.

The renderer tracks a distinct display state. It interpolates marker and heading and can lead a moving marker from the accepted fix by at most 8 m, whether the base point is matched or filtered. It stops applying this lead when fixes are stale or the user is stationary. That movement cannot trigger any route event. Tunnels, bridges, multi-level junctions and parallel frontage roads can remain ambiguous without a directed road network, lane topology or reliable altitude. Hardware testing should measure false and missed triggers before adjusting these thresholds.
