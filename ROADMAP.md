# Roadmap

## Approved Development Direction (V6.1 → V13)

All previously requested capabilities are preserved below. Unfinished items remain tracked explicitly until implemented and verified.

| Version | Scope | Notes & Status |
| --- | --- | --- |
| **V1 Foundation** | Map, location, search, place views, settings, EN/CS localization, SideStore CI | Completed |
| **V2 Route Planning** | Modular routing, alternatives, waypoints, ETA, corridor search, route library | Completed |
| **V3 Navigation** | Driving & walking guidance, voice, background audio/location, recovery, Free Drive | Completed |
| **V3.1 / V3.2 UI & UX** | Map-first explorer, contextual panels, category pins, area search, light/dark | Completed |
| **V4 / V4.1 Road Data & Accuracy** | Independent OSM speed limits, overspeed alerts, cameras, typed maneuvers, diagnostics | Completed |
| **V5 / V5.1 / V5.2 Engine & UI 2.0** | Multi-provider routing (Apple/Valhalla/OSRM/Transitous), directed map matching, P0 route rendering fix, Liquid Glass UI 2.0 | Completed |
| **V6 Hybrid Search & Traffic Engine** | Integrated traffic overlay engine, keyless Photon/OSM search, Saved Collections, Place Details 2.0 | Completed (`1.5.0` build `11`; real per-segment Release traffic feed open for V6.2) |
| **V6.1 — Foundation & Release Safety** | Safe persistence (`schemaVersion`, partial recovery, quarantine & 5-backup ring, downgrade protection), transactional Import/Export with preview & limits, temporary POI enrichment safety hold (F-004/F-005), Release `SideStore` smoke testing, flaky-test detection, strict IPA validation & Verified/UNVERIFIED gating (`1.5.1` build `12`) | **In progress / CI verification** — see [V6.1 report](docs/V6_1_FOUNDATION_RELEASE_SAFETY.md) |
| **V6.2 — Route Rendering & Traffic 2.0** | Real per-segment traffic data source for Release (current Release V6 has no real per-segment feed; uses Apple native traffic corridor fallback), refined traffic segment widths & transitions, continuous pedestrian route line | Planned |
| **V6.3 — Search Experience 2.0** | Next-generation search UX, ranking, filters, and hybrid autocomplete architecture | Planned |
| **V6.4 — Places & POI Intelligence** | Full reconstruction of `PlaceEntityMatcher` (fixing F-004 permanently), explicit user opt-in consent & privacy controls for external POI enrichment (fixing F-005 permanently), verified photos/hours/details | Planned |
| **V6.5 — Navigation Engine 2.0** | Enhanced maneuver modeling, roundabout exit numbers, route progress precision | Planned |
| **V6.6 — Road Intelligence 2.0** | Traffic lights, railway crossings, stop signs, road hazards and verified regional signage | Planned |
| **V6.7 — Advanced Lane Guidance** | Multi-lane approach visualization, highway directional signs, exit shields | Planned |
| **V6.8 — Premium Driving Experience** | Advanced Free Drive, destination parking assistance & verified availability | Planned |
| **V6.9 — Navigation Background & Stability** | Long-trip thermal/battery optimization, background GPS resilience, audio routing hardening | Planned |
| **V7 — Public Transport Intelligence** | Transitous (MOTIS), interactive transit stops, live departure boards, GTFS-RT delays & live vehicles — see [V7 Readiness](docs/V7_PUBLIC_TRANSPORT_READINESS.md) | Planned |
| **V8 — Advanced Transit Navigation** | Transfers, alternatives, platforms, recommended exits, underground subway estimation | Planned |
| **V9 — MapLibre & Offline Maps** | Compatible open vector basemap (MapLibre), downloadable offline maps & local routing | Planned |
| **V10 — Production Quality** | End-to-end performance, battery, accessibility, Dynamic Type, VoiceOver & physical-device field QA | Planned |
| **V11 — Apple Ecosystem** | Live Activities (signed Full target), CarPlay, Siri/Shortcuts, Watch companion | Planned |
| **V12 — Synchronization & Backup** | Optional encrypted sync & cross-device backup without mandatory third-party lock-in | Planned |
| **V13 — Community Intelligence** | Privacy-preserving community hazard & road reports with strict verification | Planned |

Start each milestone from the last verified build. See [API capabilities](docs/API_CAPABILITIES.md) and [Data licensing](docs/DATA_LICENSING.md) for provider and signing constraints.
