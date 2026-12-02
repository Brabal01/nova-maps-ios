# Nova Maps V7 — Public Transport Intelligence Readiness

This document defines the technical architecture and data-provider roadmap for **Nova Maps V7 Public Transport Intelligence** following V6's keyless hybrid search, integrated traffic rendering, and saved collections foundation.

## 1. Objectives

Deliver a first-class European and Czech public transit experience without paid APIs or mandatory user keys, inspired by modern native transit clients (including Czech/European patterns such as Publit):

- Interactive transit stops directly on the map with real-time departure boards.
- Live vehicle positions (trams, buses, metro, regional & intercity trains) rendered smoothly along active routes and nearby corridors.
- Real-time delay, platform/track changes, and service alerts integrated into both route planning and active transit guidance.
- Seamless multi-modal transitions (walk → transit → transfer → walk) with clear stop-by-stop progress and alighting reminders.

## 2. Core Open-Data Architecture

### 2.1 Routing & Schedule Engine — Transitous / MOTIS
- **Already integrated in Nova Maps V5**: `Sources/Routing/TransitousRoutingProvider.swift` queries the public **Transitous** (MOTIS v2) instance.
- **V7 Extensions**:
  - **Stop Departure Boards** (`/api/v1/stoptimes`): fetch upcoming departures for any tapped transit stop, including scheduled vs. real-time departure (`realTime: Bool`), delay delta, headsign, track/platform, and line color.
  - **Nearby Stops Discovery** (`/api/v1/map/stops`): viewport-bounded stop lookup for the interactive transit map layer with zoom-adaptive clustering.
  - **Trip Detail & Intermediate Stops** (`/api/v1/trip`): full stop sequence, real-time arrival/departure per intermediate stop, and polyline geometry for live vehicle interpolation.

### 2.2 Real-Time Feeds — GTFS & GTFS-RT
- **GTFS Static**: agency metadata, route colors/types (`route_type`: tram, subway, rail, bus, ferry, trolleybus), stop coordinates, and parent station grouping.
- **GTFS-RT (Protocol Buffers)**:
  - `TripUpdate`: per-stop arrival/departure delays, skipped stops, canceled trips, and platform reassignments.
  - `VehiclePosition`: live GPS coordinates, bearing, speed, occupancy status, and trip ID matching.
  - `Alert`: active disruptions, detours, and line closures scoped to routes/stops.
- **Regional Open Feeds (Czechia & Europe)**:
  - **PID / Golemio Open Data** (Prague & Central Bohemia real-time GTFS-RT).
  - **IDS JMK / KORDIS** (South Moravia), **DPO** (Ostrava), **DPMO** (Olomouc), and **CIS JŘ / Správa železnic** open feeds where publicly licensed and accessible without paid contracts.
  - All regional feeds will plug into a provider-agnostic `TransitRealtimeProvider` protocol so Transitous (MOTIS) serves as the universal European baseline and regional adapters enrich live vehicle positions where licensed.

## 3. Proposed Module Structure (`Sources/Transit/`)

| Component | Responsibility |
| --- | --- |
| `TransitStopService.swift` | Viewport stop discovery, parent-station deduplication, and caching. |
| `DepartureBoardService.swift` | Live departure queries with scheduled/real-time delta, platform badges, and auto-refresh (30s). |
| `LiveVehicleTracker.swift` | Polling + dead-reckoning interpolation of `VehiclePosition` annotations along trip geometry. |
| `TransitAlertEngine.swift` | Disruption parsing and contextual alert banners in route preview and active transit guidance. |
| `TransitStopSheet.swift` | Liquid Glass bottom sheet showing live departures, line filters, and 1-tap "Route from/to stop". |

## 4. UI / UX & Performance Guardrails

- **Map Clarity**: Show transit stop markers only above city/neighborhood zoom thresholds (`latitudeDelta < 0.08`) or when the dedicated Transit layer is toggled ON.
- **Battery & Bandwidth**: Poll departure boards only while a stop sheet or active transit trip is visible; pause timers automatically when `scenePhase != .active`.
- **SideStore & LiveContainer Compatibility**: Pure `URLSession` + Swift `Codable` / lightweight protobuf decoding with zero push-notification entitlements required.
- **Truthfulness**: Clearly distinguish `Real-time` (live green/orange delay badge) from `Scheduled` (neutral gray) — never present scheduled times as live GPS telemetry.
