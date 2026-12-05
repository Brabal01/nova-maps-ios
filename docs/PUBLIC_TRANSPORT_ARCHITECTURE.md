# Public Transport Architecture (V7 foundation)

## 1. Provider and authorised endpoints

Nova Maps uses the community-run **Transitous** production API at `https://api.transitous.org/api/v6/`. Transitous is a MOTIS 2 service. The app does not use staging, internal or `*.motis-project.org` hosts.

Current stable endpoints used or verified:

| Capability | Endpoint | Status |
|---|---|---|
| Journey planning | `GET /api/v6/plan` | Existing provider, updated from `/api/v1/plan` |
| Stops in a map box | `GET /api/v6/map/stops` | Implemented |
| Departure/arrival board | `GET /api/v6/stoptimes` | Implemented |
| Routes serving a stop | `GET /api/v6/stop` | Verified; route metadata available |
| Trip details | `GET /api/v6/trip` | Available, not yet surfaced |
| Trips in a map box | `GET /api/v6/map/trips` | Trip shapes/timetable, **not observed vehicle positions** |
| Geocoding | `GET /api/v1/geocode` | Existing provider path |

Requests send `NovaMaps-iOS/3.0 (https://github.com/Brabal01/nova-maps-ios)` as the User-Agent, as required by the Transitous usage policy. The project is open source and noncommercial.

Live validation on 2026-12-04:

- `/api/v6/plan` for Olomouc returned a 540 s journey with walk → tram 4 → walk.
- `/api/v6/map/stops` for a small Olomouc box returned 22 stops with `REGIONAL_RAIL`, `TRAM` and `BUS` modes.
- `/api/v6/stoptimes` returned `realTime: true` with predicted and scheduled timestamps, `realTime: false` with `NO_RT_DATA`, platform data, cancellation flags and route colors.

## 2. Models

- `TransitStopSummary`: stable provider stop id, name, coordinate, Modes, optional parent station.
- `TransitDeparture`: stable trip/stop/scheduled identity, line, headsign, mode, agency, colors, scheduled and expected time, platform, cancellation, realtime flag, accessibility where supplied.
- `TransitBoard`: stop, ordered departures and fetch timestamp.
- `TransitVehicleKind`: walk, bus, tram, metro, rail, ferry, trolleybus, funicular, other. MOTIS mode strings map through one shared initializer.

A missing realtime timestamp does not become “on time”. The UI distinguishes **Live** from **Scheduled** and shows a delay only when a real predicted value differs from the timetable.

## 3. Stop layer

`TransitLayerStore` owns a bounded, debounced viewport layer:

- off by default,
- requests only while the layer is enabled and the map is visible,
- 550 ms settle debounce,
- viewports larger than 0.6° by 0.9° show “Zoom in to load transit stops”,
- request boxes are capped at 0.25° by 0.40°,
- stop results are cached for 10 minutes and capped at 120 visible markers,
- stable stop identities, mode symbols and MapKit clustering.

The layer displays stops and their modes. It does **not** invent line geometry or line colours that the stop-map response does not contain.

## 4. Stop detail and departures

Tapping a stop opens `TransitStopDetailView`:

- stop name and mode summary,
- favorite-stop toggle,
- line badge with provider colour when available,
- destination/headsign,
- mode and platform,
- scheduled time, predicted time and delay,
- cancellation,
- “Live” versus “Scheduled” state,
- data freshness and provider attribution,
- directions to the stop,
- empty, loading and failure states.

Favorite stops are stored locally in `FavoriteTransitStopStore` (`transit.favoriteStops.v1`) and are independent of saved places.

## 5. Journey planner

The existing `TransitousRoutingProvider` remains the single planning path. It now targets `/api/v6/plan`. It supports departure-now and arrive-by requests through the existing schedule model, multiple itineraries, transit legs with boarding/alighting stops, intermediate stops, realtime flags, line colours and provider attribution.

Unsupported in this foundation:

- preferred-mode filtering in the planner UI,
- explicit walking-distance preference,
- accessibility filtering,
- platform-level station exits,
- underground navigation.

These remain roadmap items; the app does not fabricate them.

## 6. Transit navigation

The existing `TransitNavigationTracker` evaluates walking, boarding, remaining stops, alighting and transfer states from the accepted itinerary. It keeps GPS absence honest and marks underground legs as estimated. No new recovery state is enabled until leg identity and progress can be restored reliably.

## 7. Live vehicle positions

**Not implemented.** The authorised Transitous/MOTIS stable endpoints return timetabled trips and shapes, not observed vehicle coordinates. Nova Maps does not move a marker along a predicted route and label it live. A future implementation requires a legitimate GTFS-Realtime `vehicle.position` feed with explicit licence, coverage and freshness.

## 8. Request budget and privacy

- Stop-map responses: 10-minute cache, 550 ms viewport debounce, minimum 1.5 s between different stop requests.
- Departure boards: 30-second cache, minimum 0.75 s between different boards, only while a stop detail is visible.
- One request per visible viewport, not one per stop.
- No route geometry, user identity or location history is sent.
- Provider attribution links to transitous.org/sources and OpenStreetMap copyright.

## 9. Tests

`Tests/V7TransitFoundationTests.swift` covers MOTIS mode mapping, favorite persistence, stop decoding, scheduled versus realtime separation, platform/cancellation fields, request pacing, layer publication and disabled state. Network tests are fixture-based through a custom `URLProtocol`; live checks above are recorded evidence, not CI tests.
