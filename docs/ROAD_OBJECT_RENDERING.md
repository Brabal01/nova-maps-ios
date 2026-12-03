# Road Object Rendering — Traffic Lights, Railway Crossings & Stop Signs (V6.2)

Implementation: `Sources/RoadIntelligence/RoadObjectsEngine.swift`, `Sources/RoadIntelligence/OverpassRoadData.swift`, `Sources/Map/RouteOverlayManager.swift` (`RoadObjectAnnotationView`).

## Scope & Rate-Limit Safety

- **Active Driving & Free Drive Only:** Road objects are shown strictly during active driving navigation and Free Drive. They are never shown or fetched during route planning (not even from cache) to keep route preview clean and protect public Overpass API quotas.
- **Zero Extra HTTP Requests:** `OverpassClient.query(_:)` fetches `highway=traffic_signals`, `highway=stop`, and `railway=level_crossing` nodes inside the existing single GPS-derived `RoadTile` query (48h disk cache, 20s pacing, 4 MB cap).

## Filtering & Honesty Guarantees

- **Strict Way Membership & Direction:** Only nodes directly on the matched OSM `RoadWay` / connected forward corridor (up to 1,500 m ahead) matching travel direction (`direction`, `traffic_signals:direction`) are displayed. Side-street STOP signs and opposite-direction signals are rejected.
- **Grade-Separated Exclusion:** `railway=level_crossing` nodes on bridges, tunnels, or non-zero layers are excluded.
- **Crossing Protection Subtypes:** Distinguishes `.barrier`, `.protected` (lights/bell), `.unprotected`, and `.unspecified` when OSM tags provide them; never implies live barrier position.
- **Traffic Signal Honesty:** Traffic light icons represent physical existence only — never fake red/green states or countdowns without a verified live SPaT feed.
- **Deduplication & Passed Dimming:** Clusters duplicate signal nodes within 18 m per intersection and dims recently passed objects (up to 40 m behind) before removing them.
