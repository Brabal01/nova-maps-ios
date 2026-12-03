# Roundabout Intelligence (V6.2)

Implementation: `Sources/Navigation/RoundaboutResolver.swift`, `Sources/Design/RoundaboutIconView.swift`, `Sources/Navigation/NavigationManeuver.swift`.

## Canonical Resolution Pipeline

1. **Detection:** Recognizes roundabouts from structured routing providers (Valhalla/OSRM `.roundaboutEnter`/`.roundaboutExit`), multilingual instruction text (EN, CS, DE, FR, ES, IT, PL, NL, PT), and OSM `junction=roundabout` / `junction=circular` / `highway=mini_roundabout` topology.
2. **Short-Arc Fix (Olomouc Vejdovského Regression):** A 1st-exit right turn only traverses ~45–90° of the roundabout ring, which previously failed the `>= 105°` circular arc check and degraded the icon to a generic arrow (`.unknown`). V6.2 always resolves reliably identified roundabouts to `.roundabout` without requiring a > 105° arc.
3. **Exit Counting:** Prefers structured provider exit counts when present; `RoundaboutResolver.countExit(in:entryPoint:departurePoint:drivingSide:)` counts only usable drivable outgoing exits on OSM `RoadGraph` (ignoring incoming-only one-ways, service ways, and dual-carriageway entrance stubs within 12 m). If exit count cannot be reliably determined, displays the roundabout ring icon without fabricating a number.
4. **Global LHD / RHD Vector Icon:** `RoundaboutIconView` renders the full ring, entry stem, bold directional travel arc (counter-clockwise for RHD, clockwise for LHD), dynamic exit arm & arrowhead aligned to `exitAngleDegrees`, and the **exit number directly inside the center of the ring**.
5. **Unified Voice Synthesis:** `RoundaboutVoiceFormatter` produces canonical Czech (with proper accusative ordinal inflection: *první*, *druhý*, *třetí*, *čtvrtý*, *pátý*...) and English prompts directly from the same canonical `NavigationManeuver`.
