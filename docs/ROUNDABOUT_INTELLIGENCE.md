# Roundabout Intelligence (V6.2, updated V6.4.2)

## V6.4.2 resolution integrity

- Roundabout sentence detection now accepts additional provider openings (for example Czech
  `Použijte druhý výjezd na kruhovém objezdu`) without treating a street named
  `U Kruhového objezdu` as a roundabout.
- Numeric ordinals are limited to exits 1–12 and require an ordinal suffix or an explicit
  take/use cue. A road number (`Silnice 55`, `Route 55`) is never promoted to an exit number.
- The topology counter reports a diagnostic `ExitCountResult` (exit, usable candidate count,
  reason). A roundabout node with multiple outbound ways is resolved only when the departure
  bearing selects exactly one; otherwise the ordinal remains unknown.
- Diagnostics record routing source, topology availability/age, candidate exits and the unresolved
  reason, plus aggregate detected/verified/provider/text/topology/unresolved counters.
- Independent topology tiles may be prefetched only during active OSRM/Valhalla driving guidance
  (cache-first, 600 m cadence, 3 km horizon). Route planning adds no requests; Apple routes never
  use OSM topology.
- Apple `MKDirections` still supplies no structured exit number. Its localized instruction is the
  only ordinal source; otherwise the icon keeps a blank centre.

# Roundabout Intelligence (V6.2)

Implementation: `Sources/Navigation/RoundaboutResolver.swift`, `Sources/Design/RoundaboutIconView.swift`, `Sources/Navigation/NavigationManeuver.swift`.

## V6.3.2 topology

The resolver keeps provider-supplied ordinals ahead of explicit text. For an eligible Valhalla or OSRM maneuver with no ordinal, the resolver may use fresh Road Intelligence topology that was already loaded from an authorized driving tile. The approach, departure and permitted turns must identify a complete, direction-consistent ring or a tagged mini-roundabout. Shared exits are deduplicated only when the outgoing road identity, bearing and position agree. Ambiguous rings and unverified exits keep a blank icon center.

Planning adds no Overpass requests. Apple routes use their own structured and textual evidence. Visual roundabout instructions and voice prompts consume the same canonical ordinal. The diagnostics panel reports the last roundabout source and when the provider or topology could not verify an exit.

## Canonical Resolution Pipeline

1. **Detection:** Recognizes roundabouts from structured routing providers (Valhalla/OSRM `.roundaboutEnter`/`.roundaboutExit`), multilingual instruction text (EN, CS, DE, FR, ES, IT, PL, NL, PT), and OSM `junction=roundabout` / `junction=circular` / `highway=mini_roundabout` topology.
2. **Short-Arc Fix (Olomouc Vejdovského Regression):** A 1st-exit right turn only traverses ~45–90° of the roundabout ring, which previously failed the `>= 105°` circular arc check and degraded the icon to a generic arrow (`.unknown`). V6.2 always resolves reliably identified roundabouts to `.roundabout` without requiring a > 105° arc.
3. **Exit Counting:** Prefers structured provider exit counts when present; `RoundaboutResolver.countExit(in:entryPoint:departurePoint:drivingSide:)` counts only usable drivable outgoing exits on OSM `RoadGraph` (ignoring incoming-only one-ways, service ways, and dual-carriageway entrance stubs within 12 m). If exit count cannot be reliably determined, displays the roundabout ring icon without fabricating a number.
4. **Global LHD / RHD Vector Icon:** `RoundaboutIconView` renders the full ring, entry stem, bold directional travel arc (counter-clockwise for RHD, clockwise for LHD), dynamic exit arm & arrowhead aligned to `exitAngleDegrees`, and the **exit number directly inside the center of the ring**.
5. **Unified Voice Synthesis:** `RoundaboutVoiceFormatter` produces canonical Czech (with proper accusative ordinal inflection: *první*, *druhý*, *třetí*, *čtvrtý*, *pátý*...) and English prompts directly from the same canonical `NavigationManeuver`.

## V6.7 lane boundary

The V6.7 lane resolver deliberately does not derive an approach lane from a roundabout exit ordinal.
A verified ordinal alone is not proof that the first exit is the right lane or the third exit is the
left lane. Independent OSM approach lanes are withheld until the exit association and directed
connectivity are reliable; provider-native lanes attached to a roundabout step are preserved.

Turbo roundabouts are recognised only from explicit reliable road data. V6.7 does not infer spiral
internal trajectories, permitted internal lane changes or solid-marking crossings from geometry. When
connectivity is unavailable, ordinary roundabout guidance and the verified exit ordinal remain, with
no speculative lane recommendation. See [lane guidance](LANE_GUIDANCE.md).
