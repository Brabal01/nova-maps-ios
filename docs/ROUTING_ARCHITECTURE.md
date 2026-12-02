# Routing architecture (V5)

Nova Maps V5 separates map rendering, place search, route calculation, route validation, map matching, progress evaluation, voice guidance, and UI presentation into independent layers.

## Provider orchestration (`CompositeRoutingProvider`)

- **Driving & Walking (`automatic`)**: Primary `AppleRoutingProvider` (`MKDirections`) -> Fallback `ValhallaRoutingProvider` -> Fallback `OSRMRoutingProvider`.
- **Cycling (`automatic`)**: Primary `ValhallaRoutingProvider` (or Apple on iOS 26+ when configured) -> Fallback `OSRMRoutingProvider`.
- **Public Transit (`automatic`)**: Primary `TransitousRoutingProvider` (MOTIS API v1, precision-7 polylines, Czech PID/GTFS + European coverage).
- **Advanced Override**: Power users can choose `Automatic`, `Apple Maps`, `Valhalla`, or `OSRM` under **Settings > Advanced > Routing provider** without exposing technical terminology in primary flows.

## Consistency & fallback invariants

1. **Single geometry & step source**: A route never mixes polyline geometry from one provider with maneuver instructions from another.
2. **Mode fidelity**: Fallback preserves the exact `RouteMode`, intermediate waypoints, stop ordering, and routing preferences (`avoidHighways`, `avoidTolls`, `avoidFerries`). A driving route is never substituted for walking, cycling, or transit.
3. **Validation (`RouteValidator`)**: Every route option is checked for finite coordinates, non-degenerate length, deduplicated consecutive vertices (<0.25 m), and rejection of bogus straight-line non-road geometries on live provider responses.
4. **Transparent attribution**: Every `RouteAlternative` carries `RouteProviderMetadata` (`provider`, `fallbackFrom`, `dataQuality`, `attribution`).
5. **Heading-aware rerouting**: Active navigation passes current course heading into `LegRequest.heading` (used by Valhalla `heading`/`heading_tolerance` and OSRM `bearings`) to prevent illogical U-turns.
