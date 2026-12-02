# Roadmap

## V4 checkpoint scope

The independent GPS/OSM foundation, speed display and alerts, current road details, and restricted same-road mapped camera capabilities are implemented as of this checkpoint. Route-attached data, mobile sources and complete test and device coverage are tracked in the [project status](docs/PROJECT_STATUS.md). Future stages remain in this roadmap.

| Version | Scope | Acceptance |
| --- | --- | --- |
| V1 Foundation | Map, location, search, place views, settings, localization and SideStore CI | Simulator tests, unsigned arm64 IPA and physical iPhone smoke test |
| V2 Route Planning | Modular route requests, alternatives, intermediate stops, ETA, route fitting and search along route | Cover automotive and walking first. Verify provider support per mode and option |
| V3 Navigation | Driving and walking guidance, voice, background location, recovery, rerouting, camera, basic Free Drive and parking | Test real automotive and pedestrian trips with supervised device use |
| V3.1 UI and UX | Map-first explorer, contextual panels, search markers, route preview, guidance surfaces and accessibility | Verify on the iPhone simulator and record physical checks separately |
| V3.2 Map search and guidance UI | Confirmed search with automatic fit, contextual area refresh, category markers, compact panels and a clearer guidance hierarchy | Review the actual simulator frames and confirm live device acceptance separately |
| V4 Road data | Verified speed limits and overspeed warnings, lane guidance, signs, signals, stop signs, rail crossings and roundabout exits | Verify data licenses, coverage, freshness and directed segment matching |
| V5 Advanced Free Drive and Parking | Advanced Free Drive, parking assistance near the destination and availability from verified sources | Validate nearby road identity and source coverage before showing parking availability |
| V6 Keyless Hybrid Search, Traffic & Saved Collections (`1.5.0` build `11`) | Integrated route traffic rendering (`TrafficRenderingEngine`), keyless hybrid Apple + Photon/OSM + Wikimedia/Wikidata enrichment (zero paid APIs/keys/scraping), Place Details 2.0, custom Saved Collections with JSON backup, Traffic & Data Providers settings | Verified licensing audit in [DATA_LICENSING.md](docs/DATA_LICENSING.md), simulator unit/UI tests, unsigned SideStore IPA, and field checks |
| V7 Public transport data | Transitous (MOTIS), interactive transit stops, realtime departures, GTFS-RT delays and live vehicles — see [V7 Readiness](docs/V7_PUBLIC_TRANSPORT_READINESS.md) | Verify live data and feed-level coverage |
| V8 Advanced Transit Navigation | Transfers, alternatives, platforms, recommended exits, subway guidance without GPS and Live Activities | Validate realtime versus estimated data and Apple signing |
| V9 Offline maps | Compatible offline data and renderer | Verify redistribution and cache terms, usability and storage |
| V10 Production quality | Performance, battery, UX, accessibility and field regression checks | Measure and document outcomes on physical devices |

Start each milestone from the last verified build. See [API capabilities](docs/API_CAPABILITIES.md) for provider and signing constraints.

## Planned capabilities

### Place search

- Evaluate Google Places as the default for addresses and businesses with a Google/Apple switch.
- Surface reviews, photos and opening hours when permitted. Review the EEA terms, Places UI Kit and its Apple map attribution and display requirements before integration.

### Driving and cycling

- Use Apple MKDirections as the primary route source for in-app turn-by-turn guidance with voice, speed, speed limits and overspeed warnings.
- Add verified lane guidance in route previews and during navigation, signs, correct roundabout exit numbers, traffic lights, stop signs and rail crossings.
- Add automatic zoom, faster-route proposals, a parking assistant and destination-free Free Drive.
- Keep regional cycling and future bicycle navigation on the roadmap.

### V4 speed-camera alerts

The V4 checkpoint provides optional mapped same-road alerts in Free Drive and estimated average speed after observed entry in both driving modes. Planned-route camera approaches and additional jurisdictions remain part of V4 pending the relevant permission and source verification.

- Support fixed speed cameras, average-speed enforcement sections and red-light cameras. Include mobile cameras where a reliable source provides them.
- Offer visual, audible and spoken alerts with individual preferences.
- Show distance to the verified enforcement point or section, the applicable speed limit and average speed within a verified measurement section.
- Filter alerts by travel direction and relevant road so that cameras on parallel or opposing roads do not trigger unrelated alerts.
- Review legal restrictions in each country and gate availability and alert behavior accordingly.

### Public transport

- Evaluate Transitous/MOTIS with design inspiration from [Publit](https://github.com/elija-7580/Publit).
- Add optional transit layers with colored lines and interactive stops, departures by platform, vehicle locations and trip details, delays and favorite stops.
- Add missed-connection alternatives, subway guidance without GPS, documented station exits, exit reminders and Live Activities.

### Map and privacy

- Maintain Apple Look Around and distance measurement. Explore privacy-preserving visited-place history and offline maps with a compatible provider.
- Preserve future widgets, App Intents and shortcuts, navigation Live Activities, other signed integrations, and active cycling guidance. Evaluate regional and provisioned behavior before release.
