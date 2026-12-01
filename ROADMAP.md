# Roadmap

| Version | Scope | Acceptance |
| --- | --- | --- |
| V1 Foundation | Map, location, search, place views, settings, localization and SideStore CI | Simulator tests, unsigned arm64 IPA and physical iPhone smoke test |
| V2 Route Planning | Modular route requests, alternatives, intermediate stops, ETA, route fitting and search along route | Cover automotive and walking first. Verify provider support per mode and option |
| V3 Navigation | Maneuvers, spoken prompts, navigation camera, rerouting and foreground/background behavior | Test actual automotive and pedestrian trips with safe supervised device use |
| V4 Advanced Driving | Free Drive, speed, roadway metadata and traffic-aware ETA | Validate data freshness, source coverage and road-segment matching before showing warnings |
| V5 Public Transport | TransitEngine, live departures, alternative journeys and Live Trip | Verify feed-level coverage and distinguish schedules, live data and estimates |
| V6 iOS Integration | Live Activities, widgets, App Intents, shortcuts and other available integrations | Test signing and behavior on SideStore and separately provisioned builds |
| V7 Production Quality | Performance, battery, UX and real-world regression checks | Measure and document outcomes on physical devices |

Start each milestone from the last verified build. See [API capabilities](docs/API_CAPABILITIES.md) for provider and signing constraints.
