# Known issues & verified limitations (V6.2)

## V6.2 (`1.5.2` build `13`)

- **Global keyless per-segment live traffic coverage (External Blocker — F-001):** No universal free, keyless global live traffic flow API exists without violating provider terms or scraping. Release V6.2 supports keyless German federal motorway open data (`AutobahnOpenTrafficProvider`) and optional user-configured TomTom live traffic (Keychain API key, OFF by default). Outside covered regions without a user key, Nova Maps uses the fixed `HollowRouteCorridorRenderer` Apple Native Traffic fallback (transparent center revealing Apple's native traffic layer, with clear disclosure that MapKit shows surrounding roads too) and never fabricates congestion segments.
- **Apple MapKit Attachment 6 Isolation:** Apple `MKDirections` routes remain strictly isolated from external servers. Straight-through lane guidance, traffic lights, railway crossings, and stop signs during default Apple driving come from the independent GPS-derived OSM `RoadGraph` tile (when Road Intelligence is enabled); route-planning lane guidance appears when using structured providers (OSRM/Valhalla).
- **External POI enrichment remains suspended (F-004 / F-005 — Deferred to V6.4):** `PlaceEnrichmentPolicy.isTemporarilySuspended = true` and `externalPlaceEnrichmentEnabled = false` are preserved unchanged from V6.1.
- **Physical iPhone 14 field verification pending:** Simulator verification and pixel-level unit rendering tests run in Xcode 27.2 CI; live driving GPS, real-world Olomouc Vejdovského roundabout approach, Bluetooth audio ducking, and SideStore upgrade checks remain pending on physical iPhone 14 hardware.

## V6.1 (`1.5.1` build `12`)

- **Real-time per-segment traffic data in Release (Deferred to V6.2):** Public Apple `MKRoute` does not expose per-segment congestion arrays. Release V6/V6.1 uses Apple MapKit's native traffic layer inside a translucent blue corridor fallback without fabricating congestion segments. Real per-segment traffic data integration is tracked for **V6.2 — Route Rendering & Traffic 2.0**.
- **External POI enrichment temporarily suspended (F-004 / F-005 — Deferred to V6.4):** Automatic OpenStreetMap Overpass / Wikidata / Wikimedia Commons place-detail enrichment is intentionally paused in V6.1 (`PlaceEnrichmentPolicy.isTemporarilySuspended = true`) to prevent misattributed business details (e.g., Hotel vs. Restaurant sharing a name) and unconsented external requests. Apple Maps and Photon search + native details continue working normally.
- **Physical SideStore upgrade check pending:** Automated Release IPA validation confirms bundle structure, `PrivacyInfo.xcprivacy`, localizations, ARM64 architecture, and absence of Debug fixtures, but does not replace live SideStore/LiveContainer installation and upgrade verification on a physical iPhone 14.

## V5.1

V5.1: the physical V5 crash has no confirmed stack trace. For V6, verify provider availability of regional sign conventions and direction-specific roundabout geometry. Visual and physical-device acceptance require a build from the candidate commit.

1. **Physical iPhone field testing pending**: All V5 changes were engineered on Windows without a local Mac/iPhone. Live GPS behavior, Bluetooth audio ducking, lock-screen background execution, and real-world driving accuracy require verification on a physical iPhone via SideStore IPA.
2. **CI build status**: Compilation and XCTest / XCUITest execution on Xcode 27.2 occur in GitHub Actions (see `docs/PROJECT_STATUS.md` for the latest verified run status).
3. **Public routing demo servers**: Valhalla (`valhalla1.openstreetmap.de`), OSRM (`router.project-osrm.org`), and Transitous (`api.transitous.org`) are free public community endpoints with fair-use limits and no commercial SLA. High-volume production use would require self-hosting or a hosted key.
4. **Live Activities Widget Extension**: `NavigationActivityState` maintains a single-source telemetry snapshot synchronized from `NavigationSession`, but no separate WidgetKit extension target or App Group entitlement is added to `project.yml` so that the unsigned SideStore target remains viable under free Apple account 3-App-ID limits.
5. **Apple `MKDirections` structured data limits**: Apple's public `MKRoute.Step` API still does not expose lane guidance, highway shields, or structured roundabout exit counts; those appear automatically when routing via Valhalla/OSRM (or when explicitly selected in Advanced Settings).
6. **Underground metro / tunnel positioning**: Without GPS signal underground, `TransitNavigationTracker` estimates stop progress from GTFS/real-time schedules and explicitly marks the status as `Estimated`.
