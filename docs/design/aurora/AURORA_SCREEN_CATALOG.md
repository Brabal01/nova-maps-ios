# Nova Maps — Aurora 80-Screen Catalog

Status legend:
- **Impl**: `I` = implemented in source, `Č` = partial / data-dependent, `N` = not implemented, `B` = blocked by policy/entitlement/provider authorization.
- **Feasibility**: `A` = achievable in main SideStore IPA, `D` = dependent on live regional data coverage, `S` = requires separate Apple system extension/entitlement/signing path, `V11` = deferred to V11 by repository policy (`AGENTS.md`).
- **Build Target**: `3.0.0 (54)` on `feature/aurora-ui-complete-redesign`.

## A — Driving Navigation (01–10)

| ID | Screen | Impl | Feas. | Primary Entry Points | Automated Test Status | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 01 | Active driving navigation | I | A | `NavigationScreen`, `NavigationSession` | `RedesignJourneyTests`, `NavigationEngineTests` | Pending build 54 run |
| 02 | Roundabout guidance | I | D | `RoundaboutResolver`, `RoundaboutIconView` | `RoundaboutLaneAndRoadObjectsV62Tests` | Pending build 54 run |
| 03 | Motorway & signboards | Č | D | `HighwaySignboardView`, `MotorwayAssistantView` | `V66ValhallaMetadataTests` | Pending build 54 run |
| 04 | Lane guidance incl. straight | Č | D | `LaneGuidanceStripView`, `ManeuverLaneResolver` | `V67LaneGuidanceTests` | Pending build 54 run |
| 05 | Radar, signals & rail crossing | Č | D | `RoadIntelligenceViews`, `RadarMapViews`, `RadarLayerStore` | `V7RadarEngineTests`, `Build50RadarIntegrityTests` | Pending build 54 run |
| 06 | Congestion & faster route | Č | D | `TrafficRenderingEngine`, `NavigationSession`, `WazeHandoff` | `TrafficRenderingEngineTests`, `AuroraPanelAndWazeTests` | Pending build 54 run |
| 07 | Active waypoints / stops | I | A | `NavigationStopEditor`, `NavigationInsertionPlanner`, `ActiveItinerarySchedule` | `V68ActiveItineraryTests`, `V68InsertionPlannerTests` | Pending build 54 run |
| 08 | Free Drive | I | D | `NavigationSession`, `NavigationScreen` | `V69LifecycleRecoveryTests` | Pending build 54 run |
| 09 | Arrival & parking | Č | D | `TripSummaryView`, `ParkingAssistant`, `ParkedCarView` | `V68TripPlannerTests` | Pending build 54 run |
| 10 | Maneuver preview | I | A | `ManeuverPreview`, `ManeuverSwipe`, `NavigationMap` | `V68ManeuverPreviewRecoveryTests`, `V68ManeuverPreviewUITests` | Pending build 54 run |

## B — Public Transit, Rail & Metro (11–20)

| ID | Screen | Impl | Feas. | Primary Entry Points | Automated Test Status | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 11 | Transit search & alternatives | I | D | `RoutePlannerPanel`, `TransitScheduleEditor`, `TransitConnectionRow` | `V7TransitFoundationTests`, `RedesignJourneyTests` | Pending build 54 run |
| 12 | Full transit journey timeline | I | D | `TransitJourneyTimeline`, `TransitTripDetailsView` | `V7TransitFoundationTests` | Pending build 54 run |
| 13 | Walk to transit stop | I | D | `TransitNavigationView`, `NavigationMap`, `RouteOverlayManager` | `AuroraPanelAndWazeTests` (solid line + directional arrow) | Pending build 54 run |
| 14 | Stop board & departures | I | D | `TransitMapViews`, `TransitousService` | `V7TransitFoundationTests`, `V7LayerJourneyUITests` | Pending build 54 run |
| 15 | Live vehicle positions | B | D | `TransitousService`, `TransitousHTTP` | Blocked: requires authorized regional GTFS-RT `VehiclePositions` feed; schedule/board fallback active | Blocked (provider auth) |
| 16 | Vehicle & trip detail | Č | D | `TransitTripDetailsView` | `V7TransitFoundationTests` (schedule/trip stops; live vehicle ID gated on #15) | Pending build 54 run |
| 17 | Active transit ride | Č | D | `TransitNavigationView`, `TransitNavigationTracker` | `V7TransitFoundationTests`, `RedesignJourneyTests` | Pending build 54 run |
| 18 | Transfers, disruptions & alternatives | Č | D | `TransitousRoutingProvider`, `TransitJourneyTimeline` | `V7TransitFoundationTests` | Pending build 54 run |
| 19 | Metro, platforms & exits | Č | D | `TransitTripDetailsView`, `TransitNavigationTracker` | Manual leg stepping without GPS supported | Pending build 54 run |
| 20 | Alighting & completion | Č | A+D | `TransitNavigationTracker`, `TransitNavigationView` | `V7TransitFoundationTests` (in-app alert; system push notification gated separately) | Pending build 54 run |

## C — Walking & Cycling Navigation (21–30)

| ID | Screen | Impl | Feas. | Primary Entry Points | Automated Test Status | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 21 | Walking route preview | I | A+D | `RouteFlow`, `RoutePlannerPanel` | `RoutePlanningTests` | Pending build 54 run |
| 22 | Active walking navigation | I | A | `NavigationScreen`, `NavigationMap`, `RouteOverlayManager` | `V63NavigationAndRenderingTests`, `AuroraPanelAndWazeTests` (solid blue line + rotating arrow) | Pending build 54 run |
| 23 | Compass & heading cone | I | A | `UserLocationIndicator`, `NavigationMap`, `NavigationMotion` | `V63NavigationAndRenderingTests`, `AuroraPanelAndWazeTests` | Pending build 54 run |
| 24 | Pedestrian zones & parks | Č | A+D | `RouteGeometryIndex`, `NavigationProgress` | `V63PedestrianMapMatchingTests` | Pending build 54 run |
| 25 | Step-free / stairs alternatives | N | D | `ValhallaRoutingProvider`, `RoutePlanningEngine` | Deferred pending verified pedestrian accessibility metadata from provider | Not ready (data-dependent) |
| 26 | Specific building entrance | N | D | `PlaceDetailView`, `WaypointPlaceService` | General destination routing fallback active; entrance nodes require structured OSM entrance routing | Not ready (data-dependent) |
| 27 | Cycling route preview | I | A+D | `CompositeRoutingProvider`, `RouteFlow` | `RoutePlanningTests`, `RedesignJourneyTests` | Pending build 54 run |
| 28 | Active cycling navigation | I | A+D | `GuidanceModeViews`, `NavigationScreen` | `RedesignJourneyTests` | Pending build 54 run |
| 29 | Elevation profile & surface | N | D | `ValhallaRoutingProvider`, `ItineraryModels` | Deferred pending verified per-segment elevation/surface API response parsing | Not ready (data-dependent) |
| 30 | Pedestrian/cycling arrival | Č | A+D | `TripSummaryView`, `NavigationSession` | `NavigationEngineTests` | Pending build 54 run |

## D — Search & Place Details (31–40)

| ID | Screen | Impl | Feas. | Primary Entry Points | Automated Test Status | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 31 | Default search (R10/R05) | I | A | `ExplorerView`, `SearchContents` | `RedesignJourneyTests`, `SearchJourneyTests` | Pending build 54 run |
| 32 | Address & place autocomplete | I | A+D | `SearchEngine`, `PlaceSearchProvider`, `LocalSearchQuery` | `SearchEngineTests`, `Build50SearchIntegrityTests` | Pending build 54 run |
| 33 | Results list & map batch | I | A+D | `SearchMapMarkers`, `SearchContents` | `V633SearchEngineAndCameraTests` | Pending build 54 run |
| 34 | POI categories (single commit) | I | A+D | `SearchIntent`, `SearchSubmission` | `V66CategorySearchUITests`, `V66SearchRecoveryTests` | Pending build 54 run |
| 35 | Restaurant / business detail | I | A+D | `PlaceDetailView`, `WazeHandoff` | `RedesignJourneyTests`, `AuroraPanelAndWazeTests` | Pending build 54 run |
| 36 | Address / landmark detail | I | A+D | `PlaceSelectionCoordinator`, `PlaceDetailView` | `ReleaseSmokeTests`, `SearchJourneyTests` | Pending build 54 run |
| 37 | Photos, reviews & hours | Č | D | `PlaceEnrichmentService`, `VerifiedPlaceHoursStore` | `POIDataSafetyTests` (Wikimedia photos + OSM verified hours; third-party reviews excluded without license) | Pending build 54 run |
| 38 | Search along route | I | A+D | `AlongRouteSearch`, `NavigationPlaceActionSheet` | `V68InsertionPlannerTests` | Pending build 54 run |
| 39 | Search in area & filters | I | A+D | `SearchViewport`, `SearchCameraController`, `ExplorerView` | `V633SearchEngineAndCameraTests` | Pending build 54 run |
| 40 | Apple Look Around | I | D | `PlaceDetailView` (`LookAroundViewer`) | Handled with loading, cancellation & no-coverage fallback | Pending build 54 run |

## E — Settings & Personalization (41–50)

| ID | Screen | Impl | Feas. | Primary Entry Points | Automated Test Status | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 41 | Main Settings (R07) | I | A | `SettingsView`, `NovaBottomTabBar` | `RedesignJourneyTests`, `SettingsAndLibraryTests` | Pending build 54 run |
| 42 | Theme & appearance | I | A | `MapSettings`, `NovaMapsApp` | `SettingsAndLibraryTests` | Pending build 54 run |
| 43 | Map style & layers | I | A+D | `MapControls` (`FloatingLayersPanel`), `MapCanvas` | `RedesignJourneyTests`, `V7LayerJourneyUITests` | Pending build 54 run |
| 44 | Data providers | I | D | `SettingsView` (`DataProvidersSettingsView`), `MapSettings` | `SettingsAndLibraryTests` | Pending build 54 run |
| 45 | Driving preferences | I | A+D | `NavigationSettingsView`, `NavigationSettings` | `SettingsAndLibraryTests` | Pending build 54 run |
| 46 | Walking & cycling settings | Č | A+D | `NavigationSettings`, `SettingsView` (`MapOrientationSettingsView`) | `V63NavigationAndRenderingTests` | Pending build 54 run |
| 47 | Transit preferences | Č | A+D | `TransitRoutePreferencesView`, `TransitousService` | `V7TransitFoundationTests` | Pending build 54 run |
| 48 | Voice guidance & audio | I | A | `NavigationVoice`, `NavigationSettingsView` | `NavigationEngineV5Tests`, `V7RadarEngineTests` | Pending build 54 run |
| 49 | Radars, limits & alerts | I | A+D | `RadarLayerStore`, `NavigationRoadIntelligence`, `RadarSettingsView` | `V7RadarEngineTests`, `Build50RadarIntegrityTests` | Pending build 54 run |
| 50 | Privacy, permissions, backup & info | I | A | `SettingsView`, `PersistenceGuard`, `AuroraQuickGuideView` | `PersistenceSafetyAndImportTests` | Pending build 54 run |

## F — Saved Places, History & Collections (51–60)

| ID | Screen | Impl | Feas. | Primary Entry Points | Automated Test Status | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 51 | Main Library / Saved Places | I | A | `LibraryExperience`, `SavedPlacesView` | `ReleaseSmokeTests`, `SettingsAndLibraryTests` | Pending build 54 run |
| 52 | Home & Work shortcuts | I | A | `LocalLibrary`, `SavedPlacesView`, `NovaHomeSheetContent` | `SettingsAndLibraryTests` | Pending build 54 run |
| 53 | Favorites | I | A | `LocalLibrary`, `SavedPlacesView` (with Waze handoff) | `SettingsAndLibraryTests`, `AuroraPanelAndWazeTests` | Pending build 54 run |
| 54 | Custom place collections | I | A | `LocalLibrary` (`SavedCollection`), `SavedPlacesView` (`CollectionEditorSheet`) | `PersistenceSafetyAndImportTests`, `SettingsAndLibraryTests` | Pending build 54 run |
| 55 | Collection map view | I | A | `SavedPlacesView` (`mapPreview`, collection filter + map visibility toggle) | `SettingsAndLibraryTests` | Pending build 54 run |
| 56 | Add / edit place | I | A | `SavedPlacesView` (`PinEditorSheet`), `PlaceDetailView` (`SavePlaceSheet`) | `SettingsAndLibraryTests` | Pending build 54 run |
| 57 | Search & visited place history | I | A | `LibraryExperience`, `LocalLibrary` | `SettingsAndLibraryTests` | Pending build 54 run |
| 58 | Saved & recent routes | I | A+D | `RouteLibrary`, `RouteLibraryView` | `RouteLibraryAndSpatialTests` | Pending build 54 run |
| 59 | Import & export | I | A | `LibraryImportExport`, `RouteInterchange`, `SavedPlacesView` | `PersistenceSafetyAndImportTests` | Pending build 54 run |
| 60 | Backup & restore | I | A | `PersistenceGuard`, `LocalLibrary`, `SavedPlacesView` | `PersistenceSafetyAndImportTests` | Pending build 54 run |

## G — iOS System Integrations (61–70)

| ID | Screen | Impl | Feas. | Primary Entry Points | Blocker / Fallback Evidence | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 61 | Live Activity driving | B | S/V11 | `NavigationActivityState`, `project.yml` | Deferred to V11 by `AGENTS.md`; requires WidgetKit extension target + ActivityKit signing outside SideStore base IPA | Blocked (V11 + signing) |
| 62 | Live Activity walking | B | S/V11 | Same as #61 | Same as #61 | Blocked (V11 + signing) |
| 63 | Live Activity transit | B | S/V11 | Same as #61 | Same as #61 | Blocked (V11 + signing) |
| 64 | Dynamic Island compact | B | S/V11 | Same as #61 | Deferred to V11; requires Dynamic Island hardware (iPhone 14 Pro+) | Blocked (V11 + hardware) |
| 65 | Dynamic Island expanded | B | S/V11 | Same as #61 | Same as #64 | Blocked (V11 + hardware) |
| 66 | Lock screen navigation | Č | S/V11 | `NavigationLocationProvider`, `NavigationRecovery` | Background location + audio guidance active per permission (`V69LifecycleRecoveryTests`); visual Lock Screen ActivityKit widget deferred to V11 | Pending build 54 background check |
| 67 | Quick destinations widget | B | S | `LocalLibrary`, `project.yml` | Requires separate signed WidgetKit extension + App Group entitlement; SideStore main IPA stays entitlement-free | Blocked (extension signing) |
| 68 | Transit departures widget | B | S+D | `TransitousService`, `project.yml` | Same as #67 plus background timeline refresh budget | Blocked (extension signing) |
| 69 | CarPlay navigation | B | S | `project.yml`, `NavigationSession` | Requires Apple-approved `com.apple.developer.carplay-navigation` entitlement and provisioning profile | Blocked (Apple entitlement) |
| 70 | CarPlay dashboard | B | S | Same as #69 | Requires #69 CarPlay navigation entitlement + vehicle/simulator test | Blocked (Apple entitlement) |

## H — Onboarding & System / Error States (71–80)

| ID | Screen | Impl | Feas. | Primary Entry Points | Automated Test Status | Physical iPhone 14 Status |
|---|---|---|---|---|---|---|
| 71 | Splash / launch screen | I | A | `Resources/Info.plist`, `NovaMapsApp` | `ReleaseSmokeTests` | Pending build 54 run |
| 72 | First launch (map immediate) | I | A | `NovaMapsApp`, `ExplorerView` | `ReleaseSmokeTests`, `ExplorerSmokeTests` | Pending build 54 run |
| 73 | Optional quick guide / onboarding | I | A | `AuroraQuickGuideView`, `SettingsView` | Accessible non-blocking guide without blocking cold launch or requesting permissions | Pending build 54 run |
| 74 | Location permission flow | I | A | `LocationEngine`, `ExplorerView` | `NavigationEngineTests` | Pending build 54 run |
| 75 | Map & search loading skeletons | I | A | `NovaSkeletonRow`, `SearchContents`, `MapCanvas` | Fixed-height Reduce-Motion-aware loading skeleton with VoiceOver status | Pending build 54 run |
| 76 | Offline mode | I | A | `Connectivity`, `SearchEngine`, `SearchContents` | `OpenDataSearchAndLibraryTests` | Pending build 54 run |
| 77 | Lost / inaccurate GPS | I | A | `NavigationProgress`, `NavigationScreen` | `NavigationAccuracyTests`, `V65NavigationAccuracyTests` | Pending build 54 run |
| 78 | Route recalculation | I | A+D | `NavigationSession`, `NavigationScreen` | `NavigationEngineTests`, `V69LifecycleRecoveryTests` | Pending build 54 run |
| 79 | Provider / route failure | I | A+D | `RoutePlanningSession`, `RoutePlannerPanel` | `RoutePlanningTests`, `V64RoutingRecoveryTests` | Pending build 54 run |
| 80 | Trip completion & summary | I | A+D | `TripSummaryView`, `TripSummary` | `V68TripPlannerTests` | Pending build 54 run |
## Build 54 status notes

- **Screen 05 (radar):** the map layer paints a covering batch from the on-disk cache, a rate limited or temporarily unavailable source is retried on its real cooldown, a failed refresh keeps the usable points and reports stale data, and the acquisition box reuses a stable grid key. Regressions: Tests/Build50RadarIntegrityTests.swift.
- **Screen 09 (arrival and parking):** the parking fee state is typed as free, paid, conditional or unknown from an explicit source tag, and the result list offers All, Free, Paid, Parking garages and Park and ride. Regressions: Tests/ParkingFeeTests.swift.
- **Search result rows:** an authorized image is shown only for a result with an exact OpenStreetMap identity, the category artwork stays the base layer, and the fuel price of a station is shown with its own publication time and attribution. Regressions: Tests/Build50SearchIntegrityTests.swift, Tests/FuelPriceTests.swift.
- **Panel:** the draggable range no longer collapses in a short or landscape viewport, and the collapsed Home position keeps the handle plus one short contextual row. Regressions: Tests/AuroraPanelAndWazeTests.swift.
- **Screen 06 (Waze):** the destination hand-off is live, but the coverage panel states that in-app Waze alerts need an authorised partner feed that Nova Maps does not have.