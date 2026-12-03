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
| **V6.1 — Foundation & Release Safety** | Safe persistence (`schemaVersion`, partial recovery, quarantine & 5-backup ring, downgrade protection), transactional Import/Export with preview & limits, temporary POI enrichment safety hold (F-004/F-005), Release `SideStore` smoke testing, flaky-test detection, strict IPA validation & Verified/UNVERIFIED gating (`1.5.1` build `12`) | Completed (ReleaseSmokeTests browse-return fix included in V6.2) — see [V6.1 report](docs/V6_1_FOUNDATION_RELEASE_SAFETY.md) |
| **V6.2 — Global Traffic, Route Rendering & Navigation Experience** | Global-First architecture (`GlobalRegionEngine`, LHD/RHD), `GlobalTrafficCoordinator` + `TrafficSegmentMatcher` + keyless German `AutobahnOpenTrafficProvider` + optional Keychain `TomTomTrafficProvider`, full-width Traffic Rendering 2.0, continuous solid cyan walking route, Navigation Camera 2.0 (70–80% forward look-ahead), street name fixes & contextual map label, Roundabout Intelligence, Advanced Lane Guidance, Road Objects, F-008/F-012/F-013/F-014/F-015/F-016/F-022 fixes (`1.5.2` build `13`) | Completed — see [V6.2 report](docs/V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md) |
| **V6.3 — Search Experience 2.0 & Navigation Experience** | Permanent Fast IPA Build (`fast-ipa.yml`) vs manual Full Verification (`full-verification.yml`), solid Apple-Maps-style `#007AFF` driving route default + translucent fallback, smooth single-animation recenter camera state machine, always-visible Apple-style compass + per-mode North Up/Heading Up/Course Up, Apple-style blue dot + real accuracy halo + smooth Core Location heading cone, Pedestrian Map Matching 2.0 (GPS validity vs route matching separation, adaptive corridor, 17 replay tests), swipeable maneuver preview with map junction framing & smart auto-return, 1-tap `PlaceSelectionCoordinator` + swipeable Compact Place Detail, prominent red pin + 13 global categories, true Apple+Photon Hybrid Search 2.0 (F-006/F-007/F-024), enhanced history & orientation settings (`1.5.3` build `14`) | **Implemented (Fast IPA Build in verification)** — see [V6.3 Search](docs/V6_3_SEARCH_EXPERIENCE.md) & [V6.3 Navigation](docs/V6_3_NAVIGATION_HOTFIX.md) |
| **V6.3.1 — Google Places Research & Navigation Polish** | Roundabouts, maneuver previews, traffic route paint and interactive panels | Implemented, device checks pending. Google data remains blocked under the [integration policy](docs/GOOGLE_PLACES_INTEGRATION_POLICY.md) |
| **V6.3.2 — Navigation & Traffic Recovery** | Road Intelligence activation, verified independent-route roundabout topology, stable measured traffic snapshots and Release diagnostics | Device acceptance pending. Google Places and Czech live flow require provider access. See [recovery](docs/V6_3_2_RECOVERY.md). |
| **V6.3.3 — Stability Recovery & Search Experience 3.0** | Complete P0/P1 crash, renderer, geometry, and concurrency hardening; Search Intent & Camera Engine 3.0 with Outlier Detection 2.0; Hybrid Search 3.0 with stable UUIDs & LRU caching; Map Results 3.0 with screen-space collision-aware labels & same-building cluster list; Search & Runtime Stability diagnostics (`1.5.6` build `17`) | **Implemented (Fast IPA Build & Variant A smoke verification in progress)** — see [V6.3.3 report](docs/V6_3_3_STABILITY_SEARCH_EXPERIENCE.md). |
| **V6.4 — Places & POI Intelligence** | Rebuild `PlaceEntityMatcher`, add explicit external enrichment consent and keep each provider's content within its permitted uses | Planned |
| **V6.5 — Navigation Engine 2.0** | Full multi-stage voice synthesis architecture, predictive off-route & rerouting refinement, cross-provider maneuver alignment (extending V6.2 roundabout/maneuver consistency & V6.3 Pedestrian Map Matching 2.0 without duplicating them) | Planned |
| **V6.6 — Global Road Intelligence 2.0** | Worldwide toll/vignette/fee/legal database, additional regional DATEX II open traffic adapters, expanded regional signage & road hazards (extending V6.2 road objects & global region engine) | Planned |
| **V6.7 — Advanced Lane Guidance** | Complex highway gantry/exit signboards, destination lane shields, and turbo-roundabout lane-level transitions (extending V6.2 straight-through & multi-lane guidance) | Planned |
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
