# Nova Maps — Global-First Architectural Policy

Status: **Permanent Mandatory Policy** (introduced in V6.2, `1.5.2` build `13`).

## Core Principle

Nova Maps is a **worldwide native iOS mapping and navigation application**. It is **not** built solely for the Czech Republic or Central Europe. Every subsystem, data model, UI component, voice formatter, and test suite must be designed for global operation.

## Covered Domains

All current and future implementations across these domains must follow Global-First design:

- Live traffic flow, congestion severity, traffic incidents, and road closures
- Roundabouts (standard, mini, multi-lane, turbo, chained) and exit counting
- Lane guidance (turning, straight-through, combined, highway splits, restricted lanes)
- Road objects (traffic lights, stop signs, railway level crossings)
- Speed limits, speed units, and mapped enforcement cameras (respecting local law)
- Highway exits, directional signposts, road numbers, and road shields
- Tolls, electronic/physical vignettes, toll booths, urban congestion charges, toll bridges/tunnels
- Street names, search, POIs, public transit, parking, and offline maps

## Mandatory Capabilities

1. **Automatic Region Detection (`GlobalRegionEngine`):** Resolve region/country, driving side (`DrivingSide.left` vs `.right`), default measurement system, and time zone conservatively from coordinates without hardcoding Czech or European assumptions.
2. **Cross-Border Routes:** Routes crossing national borders must cleanly re-evaluate regional traffic providers, driving side, speed/distance units, legal enforcement rules, and toll systems without crashing or dropping guidance.
3. **Multi-Provider Regional Adapters:** National or regional open-data feeds (e.g., German Autobahn App API, Czech NDIC, Dutch NDW, US 511) must be isolated regional adapters behind shared protocols (`RouteTrafficProvider`, `RoadIntelligenceProvider`), never required for core operation.
4. **Left-Hand & Right-Hand Traffic (LHD / RHD):** Roundabout ring rotation, exit arm angles, lane travel ordering, and visual glyphs must adapt dynamically to `DrivingSide` (counter-clockwise for RHD, clockwise for LHD).
5. **Units & Scripts:** Support metric (`m`/`km`, `km/h`) and imperial (`ft`/`mi`, `mph`), Latin with diacritics (`Vejdovského`, `Champs-Élysées`, `Berliner Straße`, `São Paulo`), CJK (`国道1号`, Korean), Cyrillic, Arabic/Hebrew RTL, and regional road shields (`D1`, `A4`, `M25`, `I-95`, `国道1号`).
6. **Honest Data States:** Always distinguish **available**, **partially available**, **stale**, and **unavailable** data. Never fabricate fake congestion, fake lane counts, fake roundabout exit numbers, or fake traffic-light signal phases.
7. **Apple Isolation & Licensing:** Keep Apple `MKDirections` route geometry/steps isolated from external services per [DATA_LICENSING.md](DATA_LICENSING.md). Never mix geometry from one routing provider with maneuver steps from another.
