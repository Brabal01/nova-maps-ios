# Pinned source, interaction and test inventory

Snapshot: `8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af`. Each source line points to the audited revision. Inventory uses tracked files and lexical matching. It provides discovery and traceability. It does not record execution, coverage of each branch or verification of each control.

## Production modules and source paths

Production Swift files: 133. Unit test Swift files: 46. UI test Swift files: 10.

### AppCore (4)

Application composition, coordinates, connectivity and system diagnostics

- [Sources/AppCore/Connectivity.swift](../../Sources/AppCore/Connectivity.swift)
- [Sources/AppCore/Diagnostics.swift](../../Sources/AppCore/Diagnostics.swift)
- [Sources/AppCore/GeoPoint.swift](../../Sources/AppCore/GeoPoint.swift)
- [Sources/AppCore/NovaMapsApp.swift](../../Sources/AppCore/NovaMapsApp.swift)

### Design (36)

Explorer, sheets, navigation HUD, provider screens, controls and localized presentation

- [Sources/Design/DesignSystem.swift](../../Sources/Design/DesignSystem.swift)
- [Sources/Design/ExplorerPresentation.swift](../../Sources/Design/ExplorerPresentation.swift)
- [Sources/Design/ExplorerView.swift](../../Sources/Design/ExplorerView.swift)
- [Sources/Design/HighwaySignboardView.swift](../../Sources/Design/HighwaySignboardView.swift)
- [Sources/Design/InteractivePanel.swift](../../Sources/Design/InteractivePanel.swift)
- [Sources/Design/InterfaceFixtures.swift](../../Sources/Design/InterfaceFixtures.swift)
- [Sources/Design/LaneGuidanceStripView.swift](../../Sources/Design/LaneGuidanceStripView.swift)
- [Sources/Design/ManeuverSwipe.swift](../../Sources/Design/ManeuverSwipe.swift)
- [Sources/Design/MapControls.swift](../../Sources/Design/MapControls.swift)
- [Sources/Design/MotorwayAssistantView.swift](../../Sources/Design/MotorwayAssistantView.swift)
- [Sources/Design/NavigationDiagnosticsView.swift](../../Sources/Design/NavigationDiagnosticsView.swift)
- [Sources/Design/NavigationPlaceActionSheet.swift](../../Sources/Design/NavigationPlaceActionSheet.swift)
- [Sources/Design/NavigationRecoveryView.swift](../../Sources/Design/NavigationRecoveryView.swift)
- [Sources/Design/NavigationScreen.swift](../../Sources/Design/NavigationScreen.swift)
- [Sources/Design/NavigationSettingsView.swift](../../Sources/Design/NavigationSettingsView.swift)
- [Sources/Design/NavigationStopDetailsView.swift](../../Sources/Design/NavigationStopDetailsView.swift)
- [Sources/Design/NavigationStopEditor.swift](../../Sources/Design/NavigationStopEditor.swift)
- [Sources/Design/ParkedCarView.swift](../../Sources/Design/ParkedCarView.swift)
- [Sources/Design/PlaceDetailView.swift](../../Sources/Design/PlaceDetailView.swift)
- [Sources/Design/RoadFeeCatalogView.swift](../../Sources/Design/RoadFeeCatalogView.swift)
- [Sources/Design/RoadIntelligenceViews.swift](../../Sources/Design/RoadIntelligenceViews.swift)
- [Sources/Design/RoundaboutIconView.swift](../../Sources/Design/RoundaboutIconView.swift)
- [Sources/Design/RouteFlow.swift](../../Sources/Design/RouteFlow.swift)
- [Sources/Design/RouteLibraryView.swift](../../Sources/Design/RouteLibraryView.swift)
- [Sources/Design/RouteOptimizationViews.swift](../../Sources/Design/RouteOptimizationViews.swift)
- [Sources/Design/RoutePlannerPanel.swift](../../Sources/Design/RoutePlannerPanel.swift)
- [Sources/Design/RoutePreviewViews.swift](../../Sources/Design/RoutePreviewViews.swift)
- [Sources/Design/RouteShareViews.swift](../../Sources/Design/RouteShareViews.swift)
- [Sources/Design/RouteWaypointDetailsView.swift](../../Sources/Design/RouteWaypointDetailsView.swift)
- [Sources/Design/RouteWaypointEditor.swift](../../Sources/Design/RouteWaypointEditor.swift)
- [Sources/Design/SavedPlacesView.swift](../../Sources/Design/SavedPlacesView.swift)
- [Sources/Design/SearchContents.swift](../../Sources/Design/SearchContents.swift)
- [Sources/Design/ServiceAreaListView.swift](../../Sources/Design/ServiceAreaListView.swift)
- [Sources/Design/SettingsView.swift](../../Sources/Design/SettingsView.swift)
- [Sources/Design/TransitNavigationView.swift](../../Sources/Design/TransitNavigationView.swift)
- [Sources/Design/TripSummaryView.swift](../../Sources/Design/TripSummaryView.swift)

### Location (1)

Explorer location and authorization

- [Sources/Location/LocationEngine.swift](../../Sources/Location/LocationEngine.swift)

### Map (14)

Native map bridge, camera ownership, overlays, annotations and traffic rendering and adapters

- [Sources/Map/DrivingRoutePaint.swift](../../Sources/Map/DrivingRoutePaint.swift)
- [Sources/Map/ETABubbleLayout.swift](../../Sources/Map/ETABubbleLayout.swift)
- [Sources/Map/GlobalTrafficProviders.swift](../../Sources/Map/GlobalTrafficProviders.swift)
- [Sources/Map/MapCameraCoordinator.swift](../../Sources/Map/MapCameraCoordinator.swift)
- [Sources/Map/MapCanvas.swift](../../Sources/Map/MapCanvas.swift)
- [Sources/Map/MapEngine.swift](../../Sources/Map/MapEngine.swift)
- [Sources/Map/MapGeometrySafety.swift](../../Sources/Map/MapGeometrySafety.swift)
- [Sources/Map/NavigationGestureOwnership.swift](../../Sources/Map/NavigationGestureOwnership.swift)
- [Sources/Map/NavigationMap.swift](../../Sources/Map/NavigationMap.swift)
- [Sources/Map/PlaceDetailService.swift](../../Sources/Map/PlaceDetailService.swift)
- [Sources/Map/RouteOverlayManager.swift](../../Sources/Map/RouteOverlayManager.swift)
- [Sources/Map/SearchMapMarkers.swift](../../Sources/Map/SearchMapMarkers.swift)
- [Sources/Map/TrafficRenderingEngine.swift](../../Sources/Map/TrafficRenderingEngine.swift)
- [Sources/Map/UserLocationIndicator.swift](../../Sources/Map/UserLocationIndicator.swift)

### Navigation (24)

Session, progress, matching, lifecycle, audio, resource policy, parking, recovery and trip summaries

- [Sources/Navigation/ActiveItinerarySchedule.swift](../../Sources/Navigation/ActiveItinerarySchedule.swift)
- [Sources/Navigation/CrashBreadcrumbs.swift](../../Sources/Navigation/CrashBreadcrumbs.swift)
- [Sources/Navigation/ManeuverPreview.swift](../../Sources/Navigation/ManeuverPreview.swift)
- [Sources/Navigation/ManeuverPreviewIndex.swift](../../Sources/Navigation/ManeuverPreviewIndex.swift)
- [Sources/Navigation/NavigationActivityState.swift](../../Sources/Navigation/NavigationActivityState.swift)
- [Sources/Navigation/NavigationEventLog.swift](../../Sources/Navigation/NavigationEventLog.swift)
- [Sources/Navigation/NavigationInsertionPlanner.swift](../../Sources/Navigation/NavigationInsertionPlanner.swift)
- [Sources/Navigation/NavigationLocationProvider.swift](../../Sources/Navigation/NavigationLocationProvider.swift)
- [Sources/Navigation/NavigationManeuver.swift](../../Sources/Navigation/NavigationManeuver.swift)
- [Sources/Navigation/NavigationMotion.swift](../../Sources/Navigation/NavigationMotion.swift)
- [Sources/Navigation/NavigationProgress.swift](../../Sources/Navigation/NavigationProgress.swift)
- [Sources/Navigation/NavigationRecovery.swift](../../Sources/Navigation/NavigationRecovery.swift)
- [Sources/Navigation/NavigationResourcePolicy.swift](../../Sources/Navigation/NavigationResourcePolicy.swift)
- [Sources/Navigation/NavigationSession.swift](../../Sources/Navigation/NavigationSession.swift)
- [Sources/Navigation/NavigationSettings.swift](../../Sources/Navigation/NavigationSettings.swift)
- [Sources/Navigation/NavigationSimulation.swift](../../Sources/Navigation/NavigationSimulation.swift)
- [Sources/Navigation/NavigationValueFormatter.swift](../../Sources/Navigation/NavigationValueFormatter.swift)
- [Sources/Navigation/NavigationVoice.swift](../../Sources/Navigation/NavigationVoice.swift)
- [Sources/Navigation/ParkedCar.swift](../../Sources/Navigation/ParkedCar.swift)
- [Sources/Navigation/ParkingAssistant.swift](../../Sources/Navigation/ParkingAssistant.swift)
- [Sources/Navigation/RoundaboutResolver.swift](../../Sources/Navigation/RoundaboutResolver.swift)
- [Sources/Navigation/RouteGeometryIndex.swift](../../Sources/Navigation/RouteGeometryIndex.swift)
- [Sources/Navigation/TransitNavigationTracker.swift](../../Sources/Navigation/TransitNavigationTracker.swift)
- [Sources/Navigation/TripSummary.swift](../../Sources/Navigation/TripSummary.swift)

### Persistence (3)

Local places, imports/exports and protected persistence

- [Sources/Persistence/LibraryImportExport.swift](../../Sources/Persistence/LibraryImportExport.swift)
- [Sources/Persistence/LocalLibrary.swift](../../Sources/Persistence/LocalLibrary.swift)
- [Sources/Persistence/PersistenceGuard.swift](../../Sources/Persistence/PersistenceGuard.swift)

### RoadIntelligence (15)

Independent OSM data, regional policy, matching, lanes, warnings and service areas

- [Sources/RoadIntelligence/GlobalRegionEngine.swift](../../Sources/RoadIntelligence/GlobalRegionEngine.swift)
- [Sources/RoadIntelligence/ManeuverLaneResolver.swift](../../Sources/RoadIntelligence/ManeuverLaneResolver.swift)
- [Sources/RoadIntelligence/NavigationRoadIntelligence.swift](../../Sources/RoadIntelligence/NavigationRoadIntelligence.swift)
- [Sources/RoadIntelligence/OSMLaneParser.swift](../../Sources/RoadIntelligence/OSMLaneParser.swift)
- [Sources/RoadIntelligence/OverpassRoadData.swift](../../Sources/RoadIntelligence/OverpassRoadData.swift)
- [Sources/RoadIntelligence/RoadAlert.swift](../../Sources/RoadIntelligence/RoadAlert.swift)
- [Sources/RoadIntelligence/RoadAttributes.swift](../../Sources/RoadIntelligence/RoadAttributes.swift)
- [Sources/RoadIntelligence/RoadFees.swift](../../Sources/RoadIntelligence/RoadFees.swift)
- [Sources/RoadIntelligence/RoadGraph.swift](../../Sources/RoadIntelligence/RoadGraph.swift)
- [Sources/RoadIntelligence/RoadNetworkMatcher.swift](../../Sources/RoadIntelligence/RoadNetworkMatcher.swift)
- [Sources/RoadIntelligence/RoadObjectsEngine.swift](../../Sources/RoadIntelligence/RoadObjectsEngine.swift)
- [Sources/RoadIntelligence/RoadRegionIndex.swift](../../Sources/RoadIntelligence/RoadRegionIndex.swift)
- [Sources/RoadIntelligence/ServiceAreaProvider.swift](../../Sources/RoadIntelligence/ServiceAreaProvider.swift)
- [Sources/RoadIntelligence/SpeedCameraProvider.swift](../../Sources/RoadIntelligence/SpeedCameraProvider.swift)
- [Sources/RoadIntelligence/SpeedLimits.swift](../../Sources/RoadIntelligence/SpeedLimits.swift)

### Routing (19)

Providers, route model, validation, itinerary schedule, matrices, library and draft recovery

- [Sources/Routing/AlongRouteSearch.swift](../../Sources/Routing/AlongRouteSearch.swift)
- [Sources/Routing/AppleRoutingProvider.swift](../../Sources/Routing/AppleRoutingProvider.swift)
- [Sources/Routing/CompositeRoutingProvider.swift](../../Sources/Routing/CompositeRoutingProvider.swift)
- [Sources/Routing/ItineraryModels.swift](../../Sources/Routing/ItineraryModels.swift)
- [Sources/Routing/ItineraryOptimizer.swift](../../Sources/Routing/ItineraryOptimizer.swift)
- [Sources/Routing/ItineraryScheduler.swift](../../Sources/Routing/ItineraryScheduler.swift)
- [Sources/Routing/OSRMRoutingProvider.swift](../../Sources/Routing/OSRMRoutingProvider.swift)
- [Sources/Routing/PolylineCodec.swift](../../Sources/Routing/PolylineCodec.swift)
- [Sources/Routing/RoadReference.swift](../../Sources/Routing/RoadReference.swift)
- [Sources/Routing/RouteDraftRecovery.swift](../../Sources/Routing/RouteDraftRecovery.swift)
- [Sources/Routing/RouteInterchange.swift](../../Sources/Routing/RouteInterchange.swift)
- [Sources/Routing/RouteLibrary.swift](../../Sources/Routing/RouteLibrary.swift)
- [Sources/Routing/RouteModels.swift](../../Sources/Routing/RouteModels.swift)
- [Sources/Routing/RoutePlanningEngine.swift](../../Sources/Routing/RoutePlanningEngine.swift)
- [Sources/Routing/RoutePlanningSession.swift](../../Sources/Routing/RoutePlanningSession.swift)
- [Sources/Routing/RouteValidator.swift](../../Sources/Routing/RouteValidator.swift)
- [Sources/Routing/TransitousRoutingProvider.swift](../../Sources/Routing/TransitousRoutingProvider.swift)
- [Sources/Routing/ValhallaRoutingProvider.swift](../../Sources/Routing/ValhallaRoutingProvider.swift)
- [Sources/Routing/WaypointPlaceService.swift](../../Sources/Routing/WaypointPlaceService.swift)

### Search (16)

Query state, cancellation, Apple/Photon and dormant Google integration, place enrichment and hours

- [Sources/Search/Google/GooglePlaceDetails.swift](../../Sources/Search/Google/GooglePlaceDetails.swift)
- [Sources/Search/Google/GooglePlaceDetailsService.swift](../../Sources/Search/Google/GooglePlaceDetailsService.swift)
- [Sources/Search/Google/GooglePlacesClient.swift](../../Sources/Search/Google/GooglePlacesClient.swift)
- [Sources/Search/Google/GooglePlacesParser.swift](../../Sources/Search/Google/GooglePlacesParser.swift)
- [Sources/Search/Google/GooglePlacesProvider.swift](../../Sources/Search/Google/GooglePlacesProvider.swift)
- [Sources/Search/OpenDataPlaceProvider.swift](../../Sources/Search/OpenDataPlaceProvider.swift)
- [Sources/Search/OpeningHoursParser.swift](../../Sources/Search/OpeningHoursParser.swift)
- [Sources/Search/PlaceEnrichmentService.swift](../../Sources/Search/PlaceEnrichmentService.swift)
- [Sources/Search/PlaceSearchProvider.swift](../../Sources/Search/PlaceSearchProvider.swift)
- [Sources/Search/PlaceSelectionCoordinator.swift](../../Sources/Search/PlaceSelectionCoordinator.swift)
- [Sources/Search/SearchCameraController.swift](../../Sources/Search/SearchCameraController.swift)
- [Sources/Search/SearchEngine.swift](../../Sources/Search/SearchEngine.swift)
- [Sources/Search/SearchIntent.swift](../../Sources/Search/SearchIntent.swift)
- [Sources/Search/SearchSubmission.swift](../../Sources/Search/SearchSubmission.swift)
- [Sources/Search/SearchViewport.swift](../../Sources/Search/SearchViewport.swift)
- [Sources/Search/VerifiedPlaceHoursStore.swift](../../Sources/Search/VerifiedPlaceHoursStore.swift)

### Settings (1)

Persisted map/search/provider settings

- [Sources/Settings/MapSettings.swift](../../Sources/Settings/MapSettings.swift)

## Project, resources, workflow, scripts and documentation

- [.github/workflows/fast-ipa.yml](../../.github/workflows/fast-ipa.yml)
- [.github/workflows/full-verification.yml](../../.github/workflows/full-verification.yml)
- [AGENTS.md](../../AGENTS.md)
- [ARCHITECTURE.md](../../ARCHITECTURE.md)
- [BUILD.md](../../BUILD.md)
- [CHANGELOG.md](../../CHANGELOG.md)
- [HANDOVER.md](../../HANDOVER.md)
- [README.md](../../README.md)
- [ROADMAP.md](../../ROADMAP.md)
- [Resources/Assets.xcassets/AppIcon.appiconset/Contents.json](../../Resources/Assets.xcassets/AppIcon.appiconset/Contents.json)
- [Resources/Assets.xcassets/AppIcon.appiconset/NovaIcon.png](../../Resources/Assets.xcassets/AppIcon.appiconset/NovaIcon.png)
- [Resources/Assets.xcassets/Contents.json](../../Resources/Assets.xcassets/Contents.json)
- [Resources/Info.plist](../../Resources/Info.plist)
- [Resources/PrivacyInfo.xcprivacy](../../Resources/PrivacyInfo.xcprivacy)
- [Resources/RoadCountries.json](../../Resources/RoadCountries.json)
- [Resources/RoadSpeedWarning.wav](../../Resources/RoadSpeedWarning.wav)
- [Resources/cs.lproj/InfoPlist.strings](../../Resources/cs.lproj/InfoPlist.strings)
- [Resources/cs.lproj/Localizable.strings](../../Resources/cs.lproj/Localizable.strings)
- [Resources/en.lproj/InfoPlist.strings](../../Resources/en.lproj/InfoPlist.strings)
- [Resources/en.lproj/Localizable.strings](../../Resources/en.lproj/Localizable.strings)
- [TESTING.md](../../TESTING.md)
- [docs/ADVANCED_LANE_GUIDANCE.md](../../docs/ADVANCED_LANE_GUIDANCE.md)
- [docs/API_CAPABILITIES.md](../../docs/API_CAPABILITIES.md)
- [docs/DATA_LICENSING.md](../../docs/DATA_LICENSING.md)
- [docs/DESIGN_SYSTEM.md](../../docs/DESIGN_SYSTEM.md)
- [docs/FAST_IPA_BUILD.md](../../docs/FAST_IPA_BUILD.md)
- [docs/GLOBAL_ARCHITECTURE_POLICY.md](../../docs/GLOBAL_ARCHITECTURE_POLICY.md)
- [docs/GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md](../../docs/GLOBAL_TRAFFIC_PROVIDER_RESEARCH.md)
- [docs/GOOGLE_PLACES_INTEGRATION_POLICY.md](../../docs/GOOGLE_PLACES_INTEGRATION_POLICY.md)
- [docs/GOOGLE_PLACES_SETUP.md](../../docs/GOOGLE_PLACES_SETUP.md)
- [docs/KNOWN_ISSUES.md](../../docs/KNOWN_ISSUES.md)
- [docs/LANE_GUIDANCE.md](../../docs/LANE_GUIDANCE.md)
- [docs/MANEUVER_PREVIEW.md](../../docs/MANEUVER_PREVIEW.md)
- [docs/MAP_MATCHING.md](../../docs/MAP_MATCHING.md)
- [docs/NAVIGATION_CAMERA_2.md](../../docs/NAVIGATION_CAMERA_2.md)
- [docs/NAVIGATION_ENGINE.md](../../docs/NAVIGATION_ENGINE.md)
- [docs/NAVIGATION_SIMULATION.md](../../docs/NAVIGATION_SIMULATION.md)
- [docs/PEDESTRIAN_MAP_MATCHING.md](../../docs/PEDESTRIAN_MAP_MATCHING.md)
- [docs/PROJECT_STATUS.md](../../docs/PROJECT_STATUS.md)
- [docs/RADAR_INTELLIGENCE_2_0.md](../../docs/RADAR_INTELLIGENCE_2_0.md)
- [docs/RADAR_LEGAL_POLICY.md](../../docs/RADAR_LEGAL_POLICY.md)
- [docs/ROAD_DATA_PROVIDERS.md](../../docs/ROAD_DATA_PROVIDERS.md)
- [docs/ROAD_INTELLIGENCE.md](../../docs/ROAD_INTELLIGENCE.md)
- [docs/ROAD_MAP_MATCHING.md](../../docs/ROAD_MAP_MATCHING.md)
- [docs/ROAD_OBJECT_RENDERING.md](../../docs/ROAD_OBJECT_RENDERING.md)
- [docs/ROUNDABOUT_INTELLIGENCE.md](../../docs/ROUNDABOUT_INTELLIGENCE.md)
- [docs/ROUTING_ALTERNATIVES.md](../../docs/ROUTING_ALTERNATIVES.md)
- [docs/ROUTING_ARCHITECTURE.md](../../docs/ROUTING_ARCHITECTURE.md)
- [docs/ROUTING_PROVIDER_MATRIX.md](../../docs/ROUTING_PROVIDER_MATRIX.md)
- [docs/SPEED_CAMERA_ALERTS.md](../../docs/SPEED_CAMERA_ALERTS.md)
- [docs/SPEED_LIMITS.md](../../docs/SPEED_LIMITS.md)
- [docs/TEST_PLAN.md](../../docs/TEST_PLAN.md)
- [docs/UI_NAVIGATION_FLOW.md](../../docs/UI_NAVIGATION_FLOW.md)
- [docs/UI_STATE_MATRIX.md](../../docs/UI_STATE_MATRIX.md)
- [docs/UI_UX_AUDIT.md](../../docs/UI_UX_AUDIT.md)
- [docs/USER_LOCATION_INDICATOR.md](../../docs/USER_LOCATION_INDICATOR.md)
- [docs/V3_2_VISUAL_DIRECTION.md](../../docs/V3_2_VISUAL_DIRECTION.md)
- [docs/V4_1_NAVIGATION_ACCURACY.md](../../docs/V4_1_NAVIGATION_ACCURACY.md)
- [docs/V4_1_SCOPE_REVIEW.md](../../docs/V4_1_SCOPE_REVIEW.md)
- [docs/V4_CHECKPOINT.md](../../docs/V4_CHECKPOINT.md)
- [docs/V5_1_UI_REDESIGN.md](../../docs/V5_1_UI_REDESIGN.md)
- [docs/V6_1_FOUNDATION_RELEASE_SAFETY.md](../../docs/V6_1_FOUNDATION_RELEASE_SAFETY.md)
- [docs/V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md](../../docs/V6_2_GLOBAL_TRAFFIC_ROUTE_RENDERING.md)
- [docs/V6_3_1_GOOGLE_NAVIGATION_POLISH.md](../../docs/V6_3_1_GOOGLE_NAVIGATION_POLISH.md)
- [docs/V6_3_2_RECOVERY.md](../../docs/V6_3_2_RECOVERY.md)
- [docs/V6_3_3_STABILITY_SEARCH_EXPERIENCE.md](../../docs/V6_3_3_STABILITY_SEARCH_EXPERIENCE.md)
- [docs/V6_3_NAVIGATION_HOTFIX.md](../../docs/V6_3_NAVIGATION_HOTFIX.md)
- [docs/V6_3_SEARCH_EXPERIENCE.md](../../docs/V6_3_SEARCH_EXPERIENCE.md)
- [docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md](../../docs/V6_4_1_CRASH_GOOGLE_COMPLETION.md)
- [docs/V6_4_2_MAP_SEARCH_NAVIGATION_INTELLIGENCE.md](../../docs/V6_4_2_MAP_SEARCH_NAVIGATION_INTELLIGENCE.md)
- [docs/V6_4_ROUTING_SEARCH_GOOGLE.md](../../docs/V6_4_ROUTING_SEARCH_GOOGLE.md)
- [docs/V6_5_NAVIGATION_ENGINE_2_0.md](../../docs/V6_5_NAVIGATION_ENGINE_2_0.md)
- [docs/V6_6_GLOBAL_ROAD_INTELLIGENCE_2_0.md](../../docs/V6_6_GLOBAL_ROAD_INTELLIGENCE_2_0.md)
- [docs/V6_7_ADVANCED_LANE_GUIDANCE.md](../../docs/V6_7_ADVANCED_LANE_GUIDANCE.md)
- [docs/V6_8_SMART_TRIP_PLANNER_PREMIUM_DRIVING.md](../../docs/V6_8_SMART_TRIP_PLANNER_PREMIUM_DRIVING.md)
- [docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md](../../docs/V6_9_BACKGROUND_NAVIGATION_BATTERY_STABILITY.md)
- [docs/V6_GOOGLE_PLACES_READINESS.md](../../docs/V6_GOOGLE_PLACES_READINESS.md)
- [docs/V7_PUBLIC_TRANSPORT_READINESS.md](../../docs/V7_PUBLIC_TRANSPORT_READINESS.md)
- [docs/WAZE_INTEGRATION.md](../../docs/WAZE_INTEGRATION.md)
- [fixtures/PragueWalk.gpx](../../fixtures/PragueWalk.gpx)
- [project.yml](../../project.yml)
- [scripts/analyze-test-results.py](../../scripts/analyze-test-results.py)
- [scripts/build-ipa.sh](../../scripts/build-ipa.sh)
- [scripts/export-screenshots.py](../../scripts/export-screenshots.py)
- [scripts/package-ipa.py](../../scripts/package-ipa.py)
- [scripts/select-simulator.py](../../scripts/select-simulator.py)
- [scripts/smoke-osm.py](../../scripts/smoke-osm.py)
- [scripts/test-apple-guidance.sh](../../scripts/test-apple-guidance.sh)
- [scripts/test-ios.sh](../../scripts/test-ios.sh)
- [scripts/test-release-smoke.sh](../../scripts/test-release-smoke.sh)
- [scripts/validate-ipa.py](../../scripts/validate-ipa.py)
- [scripts/write-release-manifest.py](../../scripts/write-release-manifest.py)

## Test suite and case inventory

The method list matches conventional XCTest method declarations and Swift Testing entry annotations. It can include conditional, disabled, or unexecuted cases. Case names describe intended behavior. Review the assertions before counting a method as meaningful coverage.

### [Tests/CityReplayScenariosTests.swift](../../Tests/CityReplayScenariosTests.swift)

- [L19](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/CityReplayScenariosTests.swift#L19) `func testOlomoucRoundaboutAndTurnReplay() throws {`
- [L40](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/CityReplayScenariosTests.swift#L40) `func testValasskeMeziriciHighwayExitAndArrivalReplay() throws {`
- [L65](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/CityReplayScenariosTests.swift#L65) `func testBrnoOutAndBackParallelRoadDisambiguation() throws {`
- [L86](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/CityReplayScenariosTests.swift#L86) `func testPragueWalkingModeUsesPedestrianCorridor() throws {`
- [L101](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/CityReplayScenariosTests.swift#L101) `func testViennaMultiLaneGuidanceClearsAfterPassing() throws {`
- [L129](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/CityReplayScenariosTests.swift#L129) `func testLondonComplexJunctionDetourAndReturn() throws {`

### [Tests/ExplorerPresentationTests.swift](../../Tests/ExplorerPresentationTests.swift)

- [L6](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/ExplorerPresentationTests.swift#L6) `func testResultDetailKeepsSearchAndReturnsToResults() {`
- [L25](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/ExplorerPresentationTests.swift#L25) `func testMeasurementSuppressesResultsAndDoesNotReplaceItsContextOnMapTap() {`
- [L44](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/ExplorerPresentationTests.swift#L44) `func testResultMarkersStayStableAndLeaveWithSearchContext() throws {`

### [Tests/GeoPointTests.swift](../../Tests/GeoPointTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GeoPointTests.swift#L5) `func testParsesCommonEnglishAndCzechFormats() throws {`
- [L15](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GeoPointTests.swift#L15) `func testGuardsBoundariesAndRejectsPlaceNames() {`
- [L26](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GeoPointTests.swift#L26) `func testStraightLineDistanceAcrossDateLine() throws {`

### [Tests/GlobalTrafficAndRenderingV62Tests.swift](../../Tests/GlobalTrafficAndRenderingV62Tests.swift)

- [L42](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L42) `func testUnavailableSourceNeverFabricatesTrafficSegments() async {`
- [L52](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L52) `func testAppleGeometryCannotReachEligibleTrafficAdapter() async {`
- [L68](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L68) `func testRouteTrafficRefreshKeepsValidSnapshotWhenProviderReturnsEmpty() async throws {`
- [L90](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L90) `func testMeasuredFreeFlowOnSecondLegDoesNotPaintGap() throws {`
- [L112](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L112) `func testStaleTrafficObservationsAreDropped() {`
- [L128](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L128) `func testOppositeDirectionTrafficIsRejected() {`
- [L143](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L143) `func testParallelRoadTrafficIsRejected() {`
- [L163](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L163) `func testGradeSeparatedBridgeTunnelMismatchIsRejected() {`
- [L184](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L184) `func testMatchedSameDirectionTrafficAndRoadClosureSucceed() {`
- [L214](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L214) `func testCrossBorderRouteDetectsBothCountriesAndInvalidatesOnRouteChange() async {`
- [L237](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L237) `func testTranslucentTrafficCorridorUsesNativeCasingAndTranslucentFill() throws {`
- [L263](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L263) `func testWalkingRouteIsContinuousSolid() {`
- [L291](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L291) `func testDuplicateOverlayIDsAreDeduplicatedWithoutCrashing() {`
- [L312](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L312) `func testOverlaySyncRepairsMissingOverlaysAndAnnotationsAfterBasemapChange() {`
- [L334](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L334) `func testEquivalentTrafficSnapshotWithNewTimestampDoesNotTriggerVisualChange() {`
- [L352](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/GlobalTrafficAndRenderingV62Tests.swift#L352) `func testETABubblesChooseUniqueDivergentSectionsAndAvoidScreenCollisions() {`

### [Tests/LiveNavigationAccuracyTests.swift](../../Tests/LiveNavigationAccuracyTests.swift)

- [L7](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/LiveNavigationAccuracyTests.swift#L7) `func testLiveAppleGuidanceInOlomouc() async throws {`

### [Tests/NavigationAccuracyTests.swift](../../Tests/NavigationAccuracyTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L5) `func testOrdinaryRightAndLeftStayDistinctFromRoundabouts() throws {`
- [L15](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L15) `func testRoundaboutTextNeedsCorroborationAndKeepsExitNumber() throws {`
- [L37](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L37) `func testCzechRoundaboutOrdinalDropsOnlyTheRedundantDecimalZero() throws {`
- [L55](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L55) `func testSharpTurnStraightAndOpposedText() throws {`
- [L67](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L67) `func testStepStartsAfterBlankProviderLegAndSharedGeometryStaysIntact() throws {`
- [L80](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L80) `func testProviderInstructionAtEndOfStepDoesNotFireAtItsStart() throws {`
- [L92](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L92) `func testAmbiguousRepeatedTurnUsesEvidenceFromOtherStepsOnSameLeg() throws {`
- [L103](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L103) `func testShortConsecutiveManeuversAndUnreliableFixSuppressSpeech() throws {`
- [L129](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L129) `func testDistanceSpeedTimeAndInvalidValuesInBothLocales() {`
- [L146](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationAccuracyTests.swift#L146) `func testDiagnosticsStartsOffAndExportsTechnicalEventsOnly() throws {`

### [Tests/NavigationCameraAndStreetNamesV62Tests.swift](../../Tests/NavigationCameraAndStreetNamesV62Tests.swift)

- [L9](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L9) `func testCameraLookAheadPlacesArrowInLowerBandWithGenerousForwardRoom() {`
- [L31](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L31) `func testCameraAdaptiveDistanceScalesForCityHighwayAndRoundaboutApproach() {`
- [L45](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L45) `func testStationaryAndGPSLossFreezeVisualPointLead() {`
- [L63](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L63) `func testCzechRoundaboutInstructionExtractsPureStreetNameOnly() {`
- [L71](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L71) `func testGlobalStreetNameExtractionSupportsInternationalScriptsAndRoadRefs() {`
- [L83](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L83) `func testManeuverPhrasesAreNeverReturnedAsStreetNames() {`
- [L90](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L90) `func testDurationFormattingUsesUnambiguousMinNotSingleLetterM() {`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L97) `func testFallbackOSRMReportsUnhonoredAvoidancePreferences() {`
- [L106](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationCameraAndStreetNamesV62Tests.swift#L106) `func testVoicePriorityQueueDoesNotInterruptEqualOrLowerPrioritySpeech() {`

### [Tests/NavigationEngineTests.swift](../../Tests/NavigationEngineTests.swift)

- [L7](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L7) `func testProjectionAndDateLineGeometry() throws {`
- [L19](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L19) `func testMatchingFavorsHeadingAndContinuityAtCrossing() throws {`
- [L37](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L37) `func testParallelGeometryDoesNotJumpToLaterPass() throws {`
- [L50](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L50) `func testFilterRejectsStaleInaccurateJumpsAndForeignSources() throws {`
- [L66](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L66) `func testHeadingRemainsStableWhileStoppedAndWrapsNorth() {`
- [L82](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L82) `func testDeviationRequiresSustainedMovementAndAccuracy() {`
- [L100](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L100) `func testOppositeRouteDirectionRequiresDecreasingProgress() {`
- [L113](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L113) `func testProgressManeuverAndETAUseProviderDistancesAndDuration() throws {`
- [L132](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L132) `func testConfirmedWaypointAndDestinationEachFireOnce() throws {`
- [L149](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L149) `func testFreeDriveAndSimulationUseIndependentRealInputs() {`
- [L162](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L162) `func testVoiceDeduplicationAndRequestBackoff() {`
- [L184](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L184) `func testFasterOfferRequiresFreshComparableBaseline() throws {`
- [L204](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L204) `func testRecoveryIsOptInAndExpiresAndClears() async throws {`
- [L224](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L224) `func testSessionStartsFromGPSAndReplansInTheOriginalStopOrder() async throws {`
- [L256](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L256) `func testEditingKeepsStopOrderAndFailedSkipKeepsCurrentRoute() async throws {`
- [L291](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L291) `func testCancelledReplacementCannotReopenAnEndedSession() async throws {`
- [L317](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L317) `func testRecoveryAndFreeDriveUseFreshLocationInSeparateSessions() async throws {`
- [L354](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L354) `func testSimulationStopRequiresConfirmationOnlyWhenConfigured() {`
- [L403](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L403) `func testExplicitStayOverridesAutomaticContinuation() {`
- [L430](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineTests.swift#L430) `func testEndingFreeDriveOrSimulationKeepsAnUnfinishedGuidedTrip() {`

### [Tests/NavigationEngineV5Tests.swift](../../Tests/NavigationEngineV5Tests.swift)

- [L21](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineV5Tests.swift#L21) `func testDirectedMapMatchingRejectsOppositeDirectionTravel() throws {`
- [L46](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineV5Tests.swift#L46) `func testStationaryHeadingDoesNotSpinRandomly() {`
- [L68](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineV5Tests.swift#L68) `func testOffRouteStateMachineIgnoresSingleSpikeAndDetectsSustainedDeviation() throws {`
- [L111](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineV5Tests.swift#L111) `func testFourStageAdaptiveCuePolicyForHighwayAndWalking() {`
- [L152](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/NavigationEngineV5Tests.swift#L152) `func testTransitNavigationTrackerEstimatesUndergroundSubwayProgress() {`

### [Tests/OpenDataSearchAndLibraryTests.swift](../../Tests/OpenDataSearchAndLibraryTests.swift)

- [L14](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/OpenDataSearchAndLibraryTests.swift#L14) `func testOpeningHoursParser247AndWeekdaySchedule() {`
- [L34](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/OpenDataSearchAndLibraryTests.swift#L34) `func testPlaceEntityMatcherStrictlyRejectsWrongNearbyBusiness() {`
- [L63](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/OpenDataSearchAndLibraryTests.swift#L63) `func testPhotonGeoJSONParsingAndCrossProviderDeduplication() throws {`
- [L104](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/OpenDataSearchAndLibraryTests.swift#L104) `func testLocalLibraryV1BackwardCompatibilityCollectionsAndImportExport() throws {`

### [Tests/POIDataSafetyTests.swift](../../Tests/POIDataSafetyTests.swift)

- [L34](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/POIDataSafetyTests.swift#L34) `func testAutomaticUnverifiedEnrichmentIsDisabled() {`
- [L58](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/POIDataSafetyTests.swift#L58) `func testDisabledEnrichmentDoesNotCallNetwork() async {`
- [L78](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/POIDataSafetyTests.swift#L78) `func testUnverifiedPlaceDataIsNotPresentedAsConfirmed() async {`
- [L99](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/POIDataSafetyTests.swift#L99) `func testNativeProviderDetailsRemainAvailable() {`
- [L115](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/POIDataSafetyTests.swift#L115) `func testSearchStillWorksWithoutEnrichment() async throws {`

### [Tests/PersistenceSafetyAndImportTests.swift](../../Tests/PersistenceSafetyAndImportTests.swift)

- [L15](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L15) `func testCorruptedPinBlobIsBackedUpNotOverwritten() {`
- [L43](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L43) `func testSinglyBadPinDoesNotDropOthers() throws {`
- [L83](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L83) `func testLegacyPinsDecodeIntoCurrentSchema() throws {`
- [L111](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L111) `func testLegacyCollectionsMigration() throws {`
- [L138](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L138) `func testUnknownFutureSchemaPreservesOriginalData() {`
- [L165](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L165) `func testFailedMigrationDoesNotOverwriteOriginalData() {`
- [L179](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L179) `func testDowngradeProtection() {`
- [L196](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L196) `func testHomeAndWorkRolesSurviveMigration() throws {`
- [L214](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L214) `func testCollectionRelationshipsSurviveMigration() throws {`
- [L229](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L229) `func testRouteLibraryCorruptedBlobIsBackedUpNotOverwritten() {`
- [L247](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L247) `func testImportRejectsInvalidCoordinates() {`
- [L274](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L274) `func testImportRejectsUnsupportedSchema() {`
- [L288](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L288) `func testImportRejectsOversizedArchive() {`
- [L303](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L303) `func testMalformedImportPreservesExistingLibrary() {`
- [L314](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L314) `func testDuplicateIdentifiersHandledSafely() throws {`
- [L350](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L350) `func testImportExportRoundTrip() throws {`
- [L374](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L374) `func testDistinctNearbyPlacesAreNotMerged() throws {`
- [L409](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L409) `func testFailedImportIsAtomic() throws {`
- [L451](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/PersistenceSafetyAndImportTests.swift#L451) `func testReplaceModeCreatesBackupAndAllowsRestore() throws {`

### [Tests/RoadIntelligenceTests.swift](../../Tests/RoadIntelligenceTests.swift)

- [L9](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L9) `func testRoadGeometryOrientationAndRestrictions() throws {`
- [L30](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L30) `func testRefusesPartialGeometryAndPartialResponses() throws {`
- [L37](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L37) `func testParallelRoadsAndSingleGPSJump() throws {`
- [L50](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L50) `func testOppositeCarriagewayAndStaleFix() throws {`
- [L63](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L63) `func testRoadSetupPersistsSkipAndPreservesExistingObjectPreferences() throws {`
- [L84](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L84) `func testRoadObjectsContinueAlongBackwardTravelBearing() throws {`
- [L101](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L101) `func testIndependentRouteFindsSignalAfterTurn() throws {`
- [L121](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L121) `func testAddingLaterRoadObjectKeepsExistingMapAnnotation() throws {`
- [L134](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L134) `func testCrossingDoesNotConnectBridgeAndUnderlyingRoad() throws {`
- [L147](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L147) `func testRampAndMainRoadRemainUncertainUntilSeparated() throws {`
- [L158](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L158) `func testSpeedUnitsSymbolsAndConflictingLaneLimits() throws {`
- [L173](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L173) `func testConditionalLimitsUseRoadTimeZoneAndSuppressUnknownConditions() throws {`
- [L188](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L188) `func testOverspeedToleranceHysteresisAndCooldown() {`
- [L208](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L208) `func testLiveQueryIsBoundedAndIncludesTopology() {`
- [L216](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L216) `func testCacheHitAndClear() async throws {`
- [L238](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoadIntelligenceTests.swift#L238) `func test429RetryAfterPreventsAdditionalRequests() async throws {`

### [Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift](../../Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift)

- [L9](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L9) `func testAppleRoundaboutInstructionsAcrossLanguages() {`
- [L33](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L33) `func testOlomoucVejdovskehoFirstExitRegressionScenario() {`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L73) `func testRoundaboutExits1Through5AndLeftHandTrafficInLondon() {`
- [L107](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L107) `func testTopologicalRoundaboutExitCounterIgnoresServiceAndIncomingOneWays() throws {`
- [L150](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L150) `func testThreeLaneStraightThroughMarksBothCompatibleLanesWithoutMandatoryRecommendation() {`
- [L164](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L164) `func testFourLaneStraightThroughKeepsMiddleTwoCompatibleWithoutInventingPreferred() {`
- [L181](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L181) `func testMissingOrCorruptLaneTagsReturnNilWithoutFabricatingLanes() {`
- [L188](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L188) `func testRoadObjectsExtractOnRouteSignalCrossingAndStopWhileFilteringOppositeAndBridge() throws {`
- [L233](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift#L233) `func testGlobalVerificationMatrixAcrossAllContinents() {`

### [Tests/RouteLibraryAndSpatialTests.swift](../../Tests/RouteLibraryAndSpatialTests.swift)

- [L7](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteLibraryAndSpatialTests.swift#L7) `func testLibraryPersistsPreferencesHistoryAndSavedItineraries() async throws {`
- [L52](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteLibraryAndSpatialTests.swift#L52) `func testCorridorRejectsFarawayPlacesAndDeduplicatesNearMatches() throws {`
- [L69](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteLibraryAndSpatialTests.swift#L69) `func testGeometryWrapsAcrossTheDateLine() throws {`
- [L81](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteLibraryAndSpatialTests.swift#L81) `func testAppleMapsLinksPreserveWaypointsAndAvoidanceAndProtectCurrentLocation() throws {`

### [Tests/RoutePlanningTests.swift](../../Tests/RoutePlanningTests.swift)

- [L7](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutePlanningTests.swift#L7) `func testDepartureTimesTotalsAndBoundedAlternative() async throws {`
- [L39](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutePlanningTests.swift#L39) `func testArrivalSchedulesWorkBackwardsAcrossDays() async throws {`
- [L56](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutePlanningTests.swift#L56) `func testAlternativeRecomputesLaterLegAtItsOwnTime() async throws {`
- [L74](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutePlanningTests.swift#L74) `func testFailedLegKeepsOnlyCompletedSections() async throws {`
- [L93](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutePlanningTests.swift#L93) `func testOfflineAndStaleCalculationCannotReplaceNewDraft() async throws {`
- [L124](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutePlanningTests.swift#L124) `func testMapKitRequestUsesModePreferencesAndOnlyOneDate() {`
- [L148](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutePlanningTests.swift#L148) `func testWaypointOrderAndTollAvailability() {`

### [Tests/RouteRenderingAndPerformanceTests.swift](../../Tests/RouteRenderingAndPerformanceTests.swift)

- [L36](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteRenderingAndPerformanceTests.swift#L36) `func testRendererLookupSucceedsSynchronouslyDuringAddOverlays() {`
- [L76](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteRenderingAndPerformanceTests.swift#L76) `func testDesyncDetectionAndRepairRestoresMissingOverlays() {`
- [L101](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteRenderingAndPerformanceTests.swift#L101) `func testZOrderingPlacesAlternativesBelowSelectedBelowTraveled() {`
- [L129](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteRenderingAndPerformanceTests.swift#L129) `func testInvalidGeometrySegmentsAreRejectedSafelyWithoutFabricatingLines() {`
- [L146](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RouteRenderingAndPerformanceTests.swift#L146) `func testPerformanceRouteGeometryMatchingAndOverlayUpdates() {`

### [Tests/RoutingArchitectureTests.swift](../../Tests/RoutingArchitectureTests.swift)

- [L6](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutingArchitectureTests.swift#L6) `func testPolylineCodecDecodesPrecision6And7() {`
- [L20](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutingArchitectureTests.swift#L20) `func testValhallaDecoderParsesStructuredRoundaboutAndSignpost() throws {`
- [L74](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutingArchitectureTests.swift#L74) `func testOSRMDecoderParsesLaneGuidanceAndSignposts() throws {`
- [L123](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutingArchitectureTests.swift#L123) `func testTransitousDecoderParsesPraguePIDTramLeg() throws {`
- [L179](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutingArchitectureTests.swift#L179) `func testRouteValidatorRejectsStraightLineBogusRoute() {`
- [L190](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/RoutingArchitectureTests.swift#L190) `func testCompositeRoutingProviderFallsBackCleanlyAndRecordsMetadata() async throws {`

### [Tests/SearchEngineTests.swift](../../Tests/SearchEngineTests.swift)

- [L7](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SearchEngineTests.swift#L7) `func testTypingLeavesPinsEmptyAndSubmittingCategoryCommitsResponse() async throws {`
- [L35](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SearchEngineTests.swift#L35) `func testChangingAreaRetainsOldMapBatchUntilNewQueryFinishes() async throws {`
- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SearchEngineTests.swift#L64) `func testViewportFitsClusterWithoutAnExceptionalResult() {`
- [L78](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SearchEngineTests.swift#L78) `func testNearbySearchWidensCloseCameraAndKeepsExplicitArea() {`
- [L87](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SearchEngineTests.swift#L87) `func testLateResponseCannotOverwriteNewerSearch() async throws {`

### [Tests/SettingsAndLibraryTests.swift](../../Tests/SettingsAndLibraryTests.swift)

- [L6](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SettingsAndLibraryTests.swift#L6) `func testAutomaticNightUsesLocalDayBoundaries() throws {`
- [L20](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SettingsAndLibraryTests.swift#L20) `func testExplicitDistanceUnits() {`
- [L28](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SettingsAndLibraryTests.swift#L28) `func testSettingsPersist() async throws {`
- [L44](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SettingsAndLibraryTests.swift#L44) `func testSavedRolesAndHistoryPersist() async throws {`

### [Tests/SpeedCameraTests.swift](../../Tests/SpeedCameraTests.swift)

- [L6](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L6) `func testCountryGateAndPolicyExplanation() {`
- [L21](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L21) `func testQueryIncludesEnforcementOnlyForExplicitlyAllowedTile() throws {`
- [L31](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L31) `func testAdaptiveWarningDistanceIsSpeedAwareAndBounded() {`
- [L46](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L46) `func testMultiWayAverageSectionKeepsStableIdentityAndMonotonicOffset() throws {`
- [L68](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L68) `func testAverageTrackerSurvivesWayTransitionAndUsesObservedDistance() throws {`
- [L87](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L87) `func testStartingInsideIsPartialAndNeverClaimsFullSection() throws {`
- [L102](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L102) `func testReversalAndLongGapInvalidateMeasuredAverage() throws {`
- [L120](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L120) `func testRoadAlertStoreDeduplicatesWithinSourceAndHonoursExpiry() throws {`
- [L145](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L145) `func testRoadAlertStoreKeepsDifferentProvidersSeparateWithoutCanonicalIdentity() throws {`
- [L167](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/SpeedCameraTests.swift#L167) `func testOSMEnforcementAdapterExposesStaticVerificationSource() throws {`

### [Tests/TrafficRenderingEngineTests.swift](../../Tests/TrafficRenderingEngineTests.swift)

- [L17](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/TrafficRenderingEngineTests.swift#L17) `func testTrafficRouteSlicerResolvesOverlapsByHighestSeverity() {`
- [L35](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/TrafficRenderingEngineTests.swift#L35) `func testTrafficRouteSlicerClipsBehindTraveledOffset() {`
- [L49](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/TrafficRenderingEngineTests.swift#L49) `func testRouteOverlayManagerRegistersTrafficSegmentsBeforeAddOverlaysWithZeroMissingRenderers() {`
- [L92](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/TrafficRenderingEngineTests.swift#L92) `func testNativeDrivingStyleKeepsCasingAndFillWidthsAcrossMapStyles() {`
- [L116](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/TrafficRenderingEngineTests.swift#L116) `func testStructuredPaintAndNativeMapTrafficAreIndependent() {`
- [L133](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/TrafficRenderingEngineTests.swift#L133) `func testSelectedTrafficCorridorFallbackRendersCleanly() {`
- [L160](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/TrafficRenderingEngineTests.swift#L160) `func testTrafficSettingsRemainIndependentAndResetToDefaults() {`

### [Tests/V633CrashStabilityTests.swift](../../Tests/V633CrashStabilityTests.swift)

- [L11](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L11) `func testDrivingRouteRendersThroughNativePolylineRenderersOnly() throws {`
- [L51](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L51) `func testSavedMapMarkersHandlesDuplicateCollectionIDsWithoutCrashing() {`
- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L64) `func testLocalLibrarySanitizesDuplicateCollectionAndPinIDs() {`
- [L83](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L83) `func testMapGeometrySafetyRejectsInvalidRegionsAndClampsExtremeEdgePadding() {`
- [L114](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L114) `func testPanelDragHandlesOutOfBoundsAndEmptyDetentsSafely() {`
- [L121](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L121) `func testNavigationEventLogHandlesNonFiniteValuesAndCapsBuffer() {`
- [L151](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L151) `func testRoadGraphCandidatesHandlesInvalidAndHugeRadiusSafely() throws {`
- [L169](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L169) `func testOSMRoadDataProviderSelfHealsCorruptedTileCache() async throws {`
- [L196](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L196) `func testSettingsUpgradeFromV631AndV632PreservesUserPreferences() {`
- [L213](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L213) `func testRepeatedNavigationStartStopAndRouteIdentityInvalidatesPreview() {`
- [L252](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633CrashStabilityTests.swift#L252) `func testRouteGeometryIndexRejectsEmptyAndInvalidGeometries() {`

### [Tests/V633MapRenderingAndMarkersTests.swift](../../Tests/V633MapRenderingAndMarkersTests.swift)

- [L22](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633MapRenderingAndMarkersTests.swift#L22) `func testViewportAwareSelectionRevealsLoadedResultsAfterManualPan() {`
- [L47](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633MapRenderingAndMarkersTests.swift#L47) `func testCollisionAwareLabelPlacementPrioritizesSelectedAndPreventsOverlap() {`
- [L67](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633MapRenderingAndMarkersTests.swift#L67) `func testSelectedPinNeverClustersAndUsesCrimsonTintAndHighestPriority() {`
- [L90](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633MapRenderingAndMarkersTests.swift#L90) `func testClusterTapZoomsSeparableMembersAndShowsListForSameBuilding() {`
- [L112](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633MapRenderingAndMarkersTests.swift#L112) `func testDiffBasedMarkerUpdatesPreserveUnchangedAnnotationsWithoutFlicker() {`

### [Tests/V633SearchEngineAndCameraTests.swift](../../Tests/V633SearchEngineAndCameraTests.swift)

- [L52](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L52) `func testScenario01_OlomoucLidlKeepsLocalFocusWithoutAutoSelectingOneBranch() {`
- [L75](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L75) `func testScenario02_OlomoucRestaurantsRecognizesCategoryAndRespectsLocalCapFromContinentZoom() {`
- [L99](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L99) `func testScenario03_OlomoucWithForeignOutlierNeverZoomsToEurope() {`
- [L115](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L115) `func testScenario04_TwoResultsOneLocalOneAbroadRejectsOutlier() {`
- [L132](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L132) `func testScenario05_MultipleGeographicClustersSelectsActiveContextCluster() {`
- [L152](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L152) `func testScenario06_LidlOlomoucWhileViewingPragueFliesToOlomouc() {`
- [L176](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L176) `func testScenario07_ExplicitDistantLandmarkEiffelTowerMovesToParis() {`
- [L193](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L193) `func testScenario08_ExplicitAddressInRomeFocusesRome() {`
- [L207](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L207) `func testScenario09_ManualPanDuringLoadingSuppressesCameraOverride() {`
- [L220](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L220) `func testScenario10And11_RapidQueryChangesAndProviderSwitchCancelStaleWork() async {`
- [L234](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L234) `func testScenario12And13_HybridFallbacksBetweenAppleAndPhoton() async throws {`
- [L267](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L267) `func testScenario14_RapidResultSteppingMaintainsConsistentOrder() {`
- [L280](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L280) `func testScenario15_SearchThisAreaPreservesCurrentViewport() {`
- [L296](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L296) `func testScenario16And17_AbroadAndInternationalDateLine() {`
- [L320](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L320) `func testScenario18_InvalidCoordinatesRejectedSafely() {`
- [L328](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L328) `func testScenario19_MultipleBranchesOfSameChainRemainDistinctWithStableIDs() {`
- [L340](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V633SearchEngineAndCameraTests.swift#L340) `func testScenario20_SelectedResultOutsideMarkerLimitAlwaysRetained() {`

### [Tests/V63NavigationAndRenderingTests.swift](../../Tests/V63NavigationAndRenderingTests.swift)

- [L10](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L10) `func testDrivingRouteDefaultsToSolidBlueAndMigratesUntouchedV62Install() {`
- [L26](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L26) `func testSelectedRouteUsesSolidBlueFillAndContinuousWalkingLine() {`
- [L56](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L56) `func testRecenterCoalescesIncomingGPSUpdatesAndManualGestureInterrupts() {`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L97) `func testCompassOrientationDefaultsAndStrictHeadingResolution() {`
- [L141](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L141) `func testHeadingFilterWraparoundAndConeRelativeAnglePreventsDoubleRotation() {`
- [L170](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L170) `func testManeuverPreviewStepsForwardBackwardAndAutoReturnsSmartly() {`
- [L235](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L235) `func testTenFastSwipesAndBoundaryInteractionKeepLatestPreview() {`
- [L267](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63NavigationAndRenderingTests.swift#L267) `func testPanelDragKeepsScrolledContentAndHorizontalCarouselIndependent() {`

### [Tests/V63PedestrianMapMatchingTests.swift](../../Tests/V63PedestrianMapMatchingTests.swift)

- [L75](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63PedestrianMapMatchingTests.swift#L75) `func testPedestrianLateralCorridorScenarios1Through5MaintainProgressWithoutFalseOffRoute() {`
- [L94](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63PedestrianMapMatchingTests.swift#L94) `func testPedestrianCrossingStreetAndObstacleDetourScenarios6And7() {`
- [L114](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63PedestrianMapMatchingTests.swift#L114) `func testPhoneRotationStationaryAndBackwardsHoldScenarios8And17NeverTriggerOffRoute() {`
- [L138](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63PedestrianMapMatchingTests.swift#L138) `func testGPSValiditySeparationScenarios9And13() {`
- [L164](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63PedestrianMapMatchingTests.swift#L164) `func testGenuineOffRouteScenarios10_11_12_14StillTriggerFastReroute() {`
- [L186](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63PedestrianMapMatchingTests.swift#L186) `func testUnderpassRecoveryAndParallelSidewalkArrivalScenarios15And16() {`
- [L211](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63PedestrianMapMatchingTests.swift#L211) `func testDrivingModeAccuracyUnaffectedByPedestrianCorridor() {`

### [Tests/V63SearchAndGlobalMatrixTests.swift](../../Tests/V63SearchAndGlobalMatrixTests.swift)

- [L55](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L55) `func testSingleTapPhotonSuggestionResolvesImmediatelyAndCategorySuggestionRunsCategory() {`
- [L90](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L90) `func testBatchPagingStepsCleanlyAcrossResults() {`
- [L105](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L105) `func testHybridSearchF006AugmentsSparseAppleResultsWithPhoton() async throws {`
- [L131](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L131) `func testPhotonCategoryURLsUseOfficialOSMTagFiltersF007() {`
- [L145](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L145) `func testDeduplicationF024PreservesDistinctBusinessesInSameBuilding() {`
- [L158](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L158) `func testGlobalRankingDoesNotSuppressExactDistantDestination() {`
- [L168](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L168) `func testGlobalVerificationMatrix16Cities() {`
- [L196](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V63SearchAndGlobalMatrixTests.swift#L196) `func testPersistenceSafetyAndEnrichmentPolicyRemainIntact() {`

### [Tests/V641GooglePlacesCompletionTests.swift](../../Tests/V641GooglePlacesCompletionTests.swift)

- [L48](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L48) `func testParserExtractsPhoneHoursDescriptionFeaturesAndPhoto() throws {`
- [L65](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L65) `func testRecordWithoutOptionalMetadataNeverInventsFields() throws {`
- [L81](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L81) `func testOpeningHoursDecidesOnlyWithReliableTimezoneAndSchedule() throws {`
- [L112](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L112) `func testPhotoParameterCarriesFeatureIDCountAndCursor() {`
- [L120](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L120) `func testPhotoResponseParsingReadsURLsDatesAndCursor() throws {`
- [L145](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L145) `func testPhotoResponseRejectsHtmlAndUnsupportedPayloads() {`
- [L154](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L154) `func testGoogleDeduplicationUsesPlaceIDAndKeepsDistinctBranches() {`
- [L165](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L165) `func testGoogleResultCarriesTypedRecordForTheDetailView() throws {`
- [L183](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L183) `func testTrafficBandsBecomeStableNativePaths() {`
- [L211](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L211) `func testTrafficBandsRenderAsNativeSeverityColoredOverlays() throws {`
- [L248](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641GooglePlacesCompletionTests.swift#L248) `func testTraveledPrefixReplacementDoesNotRecreateBandOverlays() {`

### [Tests/V641RoutingRendererRecoveryTests.swift](../../Tests/V641RoutingRendererRecoveryTests.swift)

- [L35](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641RoutingRendererRecoveryTests.swift#L35) `func testDrivingRouteWithTwoLegsCreatesOneCasingAndOneFillPerLeg() {`
- [L55](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641RoutingRendererRecoveryTests.swift#L55) `func testRepeatedRouteReplacementKeepsOverlayIdentityPerGenerationAndBoundedCount() {`
- [L77](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641RoutingRendererRecoveryTests.swift#L77) `func testWorldScaleAndDegenerateGeometryDoNotCreateCustomRenderers() {`
- [L108](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641RoutingRendererRecoveryTests.swift#L108) `func testDrivingAndWalkingStylesCoexistWithoutRendererConfusion() {`
- [L131](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V641RoutingRendererRecoveryTests.swift#L131) `func testNativeDrivingRendererIsNotAnOverlayPathSubclassThatTouchesCustomDrawing() {`

### [Tests/V642MapSearchNavigationTests.swift](../../Tests/V642MapSearchNavigationTests.swift)

- [L9](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L9) `func testUsableMapRectSubtractsTheSettledPanelAndTopChrome() {`
- [L20](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L20) `func testViewportSelectionRejectsMarkersBehindTheResultsPanel() throws {`
- [L59](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L59) `func testLabelsDoNotCompeteWithTheBottomPanel() {`
- [L82](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L82) `func testStreetNamedAfterARoundaboutIsNotARoundaboutManeuver() {`
- [L91](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L91) `func testAlternativeCzechRoundaboutSentenceIsDetected() {`
- [L100](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L100) `func testExitOrdinalsAcrossSupportedForms() {`
- [L111](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L111) `func testRoundaboutWithoutOrdinalKeepsUnknownState() throws {`
- [L129](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L129) `func testHolidayRulesDoNotAssertAFalseOpenState() throws {`
- [L138](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L138) `func testOnlyVerifiedPhotonIdentityIsEligibleForEnrichment() throws {`
- [L160](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L160) `func testNativeTrafficBandsKeepStableIdentityAndFullWidthStyle() throws {`
- [L185](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V642MapSearchNavigationTests.swift#L185) `func testCameraCorrectionPreservesTheZoomSpan() {`

### [Tests/V64CameraAndSearchRecoveryTests.swift](../../Tests/V64CameraAndSearchRecoveryTests.swift)

- [L37](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L37) `func testSantryovkaLocallyMatchedNameOverridesAmbiguityAtCountryZoom() {`
- [L62](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L62) `func testSantryovkaWithoutDiacriticsResolvesIdentically() {`
- [L79](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L79) `func testLocalChainFromCountryZoomStillFitsTheLocalBranches() {`
- [L102](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L102) `func testExplicitDistantPlaceStillFliesToTheDestination() {`
- [L116](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L116) `func testManualPanDuringLoadStillWins() {`
- [L134](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L134) `func testEdgePaddingInflationAccountsForTheResultsPanel() {`
- [L146](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L146) `func testAppliedCameraKeepsRenderedSpanInsideTheCap() throws {`
- [L179](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L179) `func testCameraAuthorityBlocksEveryStaleContext() {`
- [L197](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L197) `func testVisibleSpanMetersMatchesRegionDimensions() {`
- [L209](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64CameraAndSearchRecoveryTests.swift#L209) `func testStrongTitleMatchHandlesContainmentDiacriticsAndAbbreviations() {`

### [Tests/V64GooglePlacesTests.swift](../../Tests/V64GooglePlacesTests.swift)

- [L25](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L25) `func testParserExtractsObservedRecordShape() throws {`
- [L41](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L41) `func testParserIgnoresHtmlConsentAndMalformedPayloads() {`
- [L47](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L47) `func testParserRejectsRecordWithoutValidCoordinates() {`
- [L56](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L56) `func testParserDeduplicatesIdenticalFeatureIDs() {`
- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L64) `func testSearchParameterCarriesQueryAndCentre() {`
- [L80](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L80) `func testRecordMapsToIsolatedGooglePlaceResult() throws {`
- [L95](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L95) `func testCategoryMappingCoversCzechAndEnglishLabels() {`
- [L105](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L105) `func testSpanConversionIsBounded() {`
- [L115](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64GooglePlacesTests.swift#L115) `func testGoogleSuggestionTokenSelectsInstantly() throws {`

### [Tests/V64RoutingRecoveryTests.swift](../../Tests/V64RoutingRecoveryTests.swift)

- [L14](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L14) `func testSafeMapRectClampsAntimeridianOverflowIntoWorld() {`
- [L31](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L31) `func testSafeMapRectRejectsNonFiniteAndNegativeInput() {`
- [L45](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L45) `func testSafeMapRectHonoursExplicitMaximum() {`
- [L59](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L59) `func testDrivingOverlayPathCreatesNativeRenderersAndKeepsOverlayIdentity() throws {`
- [L102](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L102) `func testDrivingOverlayIgnoresDegenerateGeometryWithoutCrashing() {`
- [L123](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L123) `func testRouteWaypointFromEverySelectionKind() {`
- [L154](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L154) `func testRoutePlannerOpensAndClosesRepeatedlyWithoutLosingTheDraft() {`
- [L171](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L171) `func testRoutePlanningSessionCancelIsIdempotent() {`
- [L184](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L184) `func testBreadcrumbsRotateAndRecordStages() {`
- [L206](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V64RoutingRecoveryTests.swift#L206) `func testBreadcrumbsAreBoundedAndRejectOversizedStages() {`

### [Tests/V65NavigationAccuracyTests.swift](../../Tests/V65NavigationAccuracyTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V65NavigationAccuracyTests.swift#L5) `func testGPSQualitySeparatesAccuracyFromRouteMatching() {`
- [L21](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V65NavigationAccuracyTests.swift#L21) `func testImplausibleForwardJumpCannotAdvanceProgress() throws {`
- [L45](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V65NavigationAccuracyTests.swift#L45) `func testHighSpeedDeviationConfirmsAfterThreeSamples() throws {`
- [L74](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V65NavigationAccuracyTests.swift#L74) `func testArrivalAcceptsBoundedVenueRadiusOnlyWhenStopped() throws {`
- [L89](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V65NavigationAccuracyTests.swift#L89) `func testHeadingWraparoundKeepsTheShortArc() throws {`
- [L107](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V65NavigationAccuracyTests.swift#L107) `func testDeadReckoningIsDisplayOnlyAndBounded() throws {`

### [Tests/V66RoadIntelligenceTests.swift](../../Tests/V66RoadIntelligenceTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66RoadIntelligenceTests.swift#L5) `func testTypedRoadAttributesAndRestrictions() {`
- [L37](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66RoadIntelligenceTests.swift#L37) `func testConditionalAndUnsupportedValuesAreOmitted() {`
- [L54](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66RoadIntelligenceTests.swift#L54) `func testDirectionalAccessAndPrivateRestriction() {`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66RoadIntelligenceTests.swift#L73) `func testImperialLengthAndWeightConversion() {`
- [L84](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66RoadIntelligenceTests.swift#L84) `func testRoadSignModelUsesOnlyTypedRestrictions() {`
- [L92](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66RoadIntelligenceTests.swift#L92) `func testRoadFeeCatalogContainsVerifiedOfficialLinksOnly() {`

### [Tests/V66SearchRecoveryTests.swift](../../Tests/V66SearchRecoveryTests.swift)

- [L9](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L9) `func testCategorySubmissionDoesNotStartAutocompleteAndSurvivesLateCallback() async throws {`
- [L42](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L42) `func testLocalCategoryRejectsDistantResultsAndFiltersMarkers() async throws {`
- [L61](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L61) `func testBothCategoryEntryPointsProduceEquivalentBatch() async throws {`
- [L85](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L85) `func testExplicitRemoteLocalityKeepsDistantResults() async throws {`
- [L101](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L101) `func testSearchWiderAreaActuallyBypassesLocalEligibility() async throws {`
- [L120](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L120) `func testSearchThisAreaRestrictsCommittedResultsToViewport() async throws {`
- [L136](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L136) `func testPhotonCategoryURLUsesQlessIncludeFiltersAndBoundingBox() throws {`
- [L155](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L155) `func testPhotonCategoryFiltersCoverApprovedCategories() {`
- [L165](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66SearchRecoveryTests.swift#L165) `func testHybridAugmentationTriggersBelowSixLocalResults() {`

### [Tests/V66ValhallaMetadataTests.swift](../../Tests/V66ValhallaMetadataTests.swift)

- [L87](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66ValhallaMetadataTests.swift#L87) `func testValhallaStreetNamesAndSignpostsAreTypedCorrectly() throws {`
- [L132](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66ValhallaMetadataTests.swift#L132) `func testRouteValidatorPreservesTypedValhallaMetadata() throws {`
- [L146](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66ValhallaMetadataTests.swift#L146) `func testCzechAndInternationalRoadReferenceFormats() {`
- [L162](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66ValhallaMetadataTests.swift#L162) `func testBareNumericReferenceNeedsVerifiedContext() {`
- [L174](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66ValhallaMetadataTests.swift#L174) `func testStreetNameSplitSeparatesNamesReferencesAndUnverifiedNumerics() {`
- [L192](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66ValhallaMetadataTests.swift#L192) `func testDisplayLabelsNeverDuplicateThePrimaryName() {`
- [L200](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V66ValhallaMetadataTests.swift#L200) `func testSelectedValhallaPreferenceIsPreserved() throws {`

### [Tests/V67LaneGuidanceTests.swift](../../Tests/V67LaneGuidanceTests.swift)

- [L47](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L47) `func testValhallaRequestSendsTurnLanesAtTopLevel() throws {`
- [L60](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L60) `func testValhallaLaneBitmasksPreservePreferredRecommendedAndCombinedDirections() throws {`
- [L88](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L88) `func testValhallaDirectionsAloneNeverBecomeRecommendation() throws {`
- [L120](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L120) `func testOSRMLaneDecoderAcceptsStringValidAndKeepsNoneUnknown() throws {`
- [L166](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L166) `func testDirectionalTurnLanesAreReadInTravelOrderWithoutBlindReversal() {`
- [L181](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L181) `func testOneWayNegativeDoesNotBlindlyUseUnsuffixedTurnLanes() {`
- [L193](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L193) `func testLaneCountMismatchIsRejected() {`
- [L206](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L206) `func testBusAndRestrictedAccessLanesAreNotRecommended() {`
- [L231](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L231) `func testDestinationLanesAreAttachedOnlyWhenCountsAgree() {`
- [L255](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L255) `func testNoneIsUnknownAndNeverBecomesStraight() {`
- [L267](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L267) `func testSharedCenterAndConditionalLaneAccessAreRejected() {`
- [L292](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L292) `func testLayoutParseNeverFabricatesArrowsFromLaneCountAlone() {`
- [L299](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L299) `func testRoadLabelDoesNotDuplicatePrimaryReference() {`
- [L305](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L305) `func testBareNumericExitIdentifierIsNotAcceptedAsRoadReference() {`
- [L313](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L313) `func testUnparsedAlphanumericAliasDoesNotBecomePrimaryStreetName() {`
- [L325](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L325) `func testResolverAssociatesRightTurnLaneWithConnectedDeparture() throws {`
- [L357](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L357) `func testResolverKeepsMultipleStraightThroughLanesCompatible() throws {`
- [L388](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L388) `func testResolverRejectsProximityButDisconnectedDeparture() throws {`
- [L414](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L414) `func testCzechSingleLaneVoiceUsesNaturalWordingAndDoesNotRepeat() throws {`
- [L440](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L440) `func testCzechMultipleRightLaneVoiceAndMutedMode() throws {`
- [L471](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L471) `func testStraightThroughContextDoesNotBorrowMotorwayExitPrefix() throws {`
- [L500](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L500) `func testSignpostDisplayUsesVerifiedFieldsOnly() {`
- [L518](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V67LaneGuidanceTests.swift#L518) `func testUnrelatedCurrentRoadLayoutCannotAppearUnderAnotherManeuver() throws {`

### [Tests/V68ActiveItineraryTests.swift](../../Tests/V68ActiveItineraryTests.swift)

- [L8](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L8) `func testActiveScheduleIncludesVisitWaitingAndHardConflicts() throws {`
- [L30](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L30) `func testMatrixInsertionChoosesDirectedBestPosition() throws {`
- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L64) `func testRecoveryPreservesCompletedAndSkippedIdentities() throws {`
- [L87](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L87) `func testParkingDetailsOnlyUseMappedValues() {`
- [L112](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L112) `func testTripHistoryIsOptInAndDeletable() throws {`
- [L132](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L132) `func testParkedCarPersistsLocallyAndCanBeRemoved() throws {`
- [L151](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L151) `func testPresentationModeDefaultsToStandardAndPreservesToggles() throws {`
- [L165](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L165) `func testUnfinishedDraftSnapshotRoundTripsRolesAndMetadata() throws {`
- [L197](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ActiveItineraryTests.swift#L197) `func testCompletedStopSurvivesRouteReplacement() async throws {`

### [Tests/V68InsertionPlannerTests.swift](../../Tests/V68InsertionPlannerTests.swift)

- [L6](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68InsertionPlannerTests.swift#L6) `func testTapBeforeFirstRemainingStopInsertsAtFront() throws {`
- [L14](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68InsertionPlannerTests.swift#L14) `func testTapBetweenStopsInsertsBeforeTheNextOne() throws {`
- [L22](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68InsertionPlannerTests.swift#L22) `func testTapBeyondDestinationInsertsBeforeDestination() throws {`
- [L30](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68InsertionPlannerTests.swift#L30) `func testSingleRemainingTargetKeepsDestinationLast() throws {`

### [Tests/V68ManeuverPreviewRecoveryTests.swift](../../Tests/V68ManeuverPreviewRecoveryTests.swift)

- [L9](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L9) `func testGestureOwnershipKeepsManualUntilLastRecognizerEnds() {`
- [L21](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L21) `func testCancelledAndFailedRecognizersReleaseOwnershipCorrectly() {`
- [L32](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L32) `func testManualPreviewStateDoesNotResetOnOrdinaryFrames() {`
- [L69](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L69) `func testNewerPreviewGenerationWinsAndStaleGenerationIsIgnored() {`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L97) `func testManualPreviewThenNewSelectionPreservesScaleAndReframes() {`
- [L128](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L128) `func testPreviewScaleFactorIsRetainedAcrossOrdinarySwipes() {`
- [L144](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L144) `func testPreviewScaleIsClampedToAReadableRange() {`
- [L159](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L159) `func testWalkingPreviewUsesWalkingScaleBounds() {`
- [L167](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L167) `func testTransitionPolicyIsNearbyAnimatedAndFarOrReducedMotionImmediate() {`
- [L178](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L178) `func testCameraDistanceDerivesFromAltitudeAndPitch() {`
- [L189](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L189) `func testTenConsecutiveSwipesSelectLatestManeuverAndBackwardExitsCleanly() {`
- [L210](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L210) `func testPreviewValidateRejectsRouteChangeAndPassedManeuver() {`
- [L228](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L228) `func testPreviewExitClearsInteractionAndSelection() {`
- [L242](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L242) `func testPreviewIndexCachesSequenceAndCameraTargetsUntilIdentityChanges() throws {`
- [L281](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L281) `func testPreviewIndexRebuildsForRouteLegAndCurrentManeuverChanges() throws {`
- [L302](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L302) `func testLateLaneAndSignboardMetadataAppearsOnTheNextRebuild() throws {`
- [L341](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L341) `func testRoundaboutPreviewTargetUsesExistingRouteGeometry() throws {`
- [L356](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L356) `func testIndexTargetCacheStaysBounded() throws {`
- [L372](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68ManeuverPreviewRecoveryTests.swift#L372) `func testPreviewMarkerUpdatePreservesRouteOverlayIdentity() {`

### [Tests/V68TripPlannerTests.swift](../../Tests/V68TripPlannerTests.swift)

- [L8](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L8) `func testAnyWaypointCanMoveIncludingOriginAndDestination() {`
- [L26](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L26) `func testLockedStopRejectsMovesThatCrossIt() {`
- [L40](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L40) `func testReverseItinerarySwapsEndpointsAndRoles() {`
- [L50](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L50) `func testMaximumTenPositionsAndInsertionCap() {`
- [L61](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L61) `func testSetAsOriginAndDestinationUsesStableIdentities() {`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L73) `func testVisitDurationAndWindowWaitingAreIncluded() throws {`
- [L92](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L92) `func testSoftAndHardTimeWindowConflicts() {`
- [L108](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L108) `func testOpeningHoursOvernightWholeVisitAndUnknown() {`
- [L139](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L139) `func testArriveByBackwardSchedule() throws {`
- [L152](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L152) `func testDSTTransitionUsesAbsoluteElapsedTime() throws {`
- [L169](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L169) `func testOptimizerUsesDirectedAsymmetryWithoutStraightLineAssumptions() throws {`
- [L188](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L188) `func testOptimizerKeepsLockedStopAtItsPosition() throws {`
- [L205](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L205) `func testOptimizerReportsNoMeaningfulImprovement() throws {`
- [L220](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L220) `func testOptimizerRejectsMissingMatrixEntry() {`
- [L234](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L234) `func testOptimizerHonorsHardWindowByKeepingFeasibleOrder() throws {`
- [L251](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L251) `func testOptimizerUnlockedEndpointsUseBoundedHeuristic() throws {`
- [L269](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L269) `func testOptimizationConsentIsOptionalAndRevocable() {`
- [L282](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L282) `func testValhallaMatrixBodyHonorsAvoidPreferencesAndStaysBounded() throws {`
- [L297](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L297) `func testValhallaMatrixDecodingPreservesDirectedTimesAndDistances() throws {`
- [L320](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L320) `func testOSRMMatrixURLAndDecoding() throws {`
- [L341](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L341) `func testItineraryMetadataRoundTripsAndLegacyPayloadStillDecodes() throws {`
- [L378](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L378) `func testRouteLibraryFavoriteNotesAndDuplicateIdentity() throws {`
- [L397](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V68TripPlannerTests.swift#L397) `func testPlanningEngineAppliesVisitDurationsToLegDates() async throws {`

### [Tests/V69LifecycleRecoveryTests.swift](../../Tests/V69LifecycleRecoveryTests.swift)

- [L8](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L8) `func testArrivedAndStayingLifecycleRoundTripsWithStableIdentities() throws {`
- [L26](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L26) `func testLegacyStoppedRecordMigratesToArrivedAtStopWithoutSkippingNext() throws {`
- [L55](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L55) `func testCorruptNewestRecordFallsBackToPreviousValidRecord() throws {`
- [L69](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L69) `func testUnresolvedNewerRevisionNeverOverwritesValidRecord() throws {`
- [L84](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L84) `func testReviewOnlyRecordIsWrittenWhenNoPreviousValidRecordExists() throws {`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L97) `func testRetentionAndUnsupportedModes() throws {`
- [L115](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L115) `func testMatrixInsertionRejectsEveryHardConflict() throws {`
- [L131](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L131) `func testMatrixInsertionStillReturnsFeasibleCandidate() throws {`
- [L146](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LifecycleRecoveryTests.swift#L146) `func testParkingClearanceUsesOnlyVehicleHeightTags() {`

### [Tests/V69LongSessionTests.swift](../../Tests/V69LongSessionTests.swift)

- [L6](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LongSessionTests.swift#L6) `func testEventLogStaysBoundedAcrossALongSession() {`
- [L16](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LongSessionTests.swift#L16) `func testRuntimeHealthIsPrivacySafeAndCountsTransitions() {`
- [L42](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69LongSessionTests.swift#L42) `func testTrafficCacheAndPreviewTargetsAreBoundedConstants() {`

### [Tests/V69ResourcePolicyTests.swift](../../Tests/V69ResourcePolicyTests.swift)

- [L8](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L8) `func testLowPowerAppliesBatterySaverImmediately() {`
- [L16](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L16) `func testSeriousThermalPressureAppliesBatterySaverImmediately() {`
- [L22](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L22) `func testNearManeuverRaisesMaximumAccuracyAfterHysteresis() {`
- [L32](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L32) `func testRecoveryFromMaximumAccuracyUsesHysteresis() {`
- [L43](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L43) `func testWalkingKeepsNavigationAccuracyAndOnlyUsesHeadingInForeground() {`
- [L55](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L55) `func testBatterySaverNeverReducesAccuracyNearAManeuver() {`
- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L64) `func testBackgroundBatterySaverKeepsUnfilteredUpdatesForArrivalEvidence() {`
- [L71](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Tests/V69ResourcePolicyTests.swift#L71) `func testMemoryPressureSelectsBatterySaver() {`

### [UITests/ExplorerSmokeTests.swift](../../UITests/ExplorerSmokeTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ExplorerSmokeTests.swift#L5) `func testCoordinateSearchShowsPlaceAndCanOpenSettings() {`
- [L24](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ExplorerSmokeTests.swift#L24) `func testMeasurementAndReturnToDetail() {`
- [L42](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ExplorerSmokeTests.swift#L42) `func testCompactExplorerAtCurrentSize() {`
- [L66](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ExplorerSmokeTests.swift#L66) `func testDarkExplorer() {`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ExplorerSmokeTests.swift#L73) `func testFloatingLayersAndSavedPlacesCaptures() {`
- [L91](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ExplorerSmokeTests.swift#L91) `func testDarkSettingsDashboard() {`
- [L101](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ExplorerSmokeTests.swift#L101) `func testV6TrafficAndDataProvidersSettings() {`

### [UITests/InterfaceJourneyTests.swift](../../UITests/InterfaceJourneyTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/InterfaceJourneyTests.swift#L5) `func testSearchMapDetailAndFixtureRoute() {`
- [L125](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/InterfaceJourneyTests.swift#L125) `func testAreaSearchKeepsResultsUntilExplicitRefresh() {`
- [L151](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/InterfaceJourneyTests.swift#L151) `func testSearchFailureCanReturnToCompactExplorer() {`
- [L164](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/InterfaceJourneyTests.swift#L164) `func testDarkRestaurantSearch() {`
- [L175](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/InterfaceJourneyTests.swift#L175) `func testLiveAppleRestaurantSearchWhenServiceResponds() throws {`

### [UITests/NavigationSmokeTests.swift](../../UITests/NavigationSmokeTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L5) `func testSimulationCameraControlsAndReturnToMap() {`
- [L39](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L39) `func testWalkingSimulationOmitsMotorSpeed() {`
- [L51](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L51) `func testFreeDriveHasMapControlsWithoutGuidedRoute() {`
- [L71](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L71) `func testRoadLimitOverspeedAndSignalLossInLabeledSimulation() {`
- [L95](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L95) `func testRoadIntelligencePrivacySettingAndAttribution() {`
- [L118](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L118) `func testLabeledFreeDriveFixedCameraAndAverageSpeed() {`
- [L139](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L139) `func testV41NormalJunctionsAndCurrentInstructionTransition() {`
- [L154](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/NavigationSmokeTests.swift#L154) `func testDarkDrivingNavigationHUD() {`

### [UITests/RedesignJourneyTests.swift](../../UITests/RedesignJourneyTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/RedesignJourneyTests.swift#L5) `func testKeyboardDoesNotCoverSearchListAndCloseRestoresDock() {`
- [L22](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/RedesignJourneyTests.swift#L22) `func testLayersAndForegroundRoundTrip() {`
- [L40](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/RedesignJourneyTests.swift#L40) `func testTransportPickerAndActiveTravelSurfaces() {`
- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/RedesignJourneyTests.swift#L64) `func testStructuredDrivingGuidance() {`

### [UITests/ReleaseSmokeTests.swift](../../UITests/ReleaseSmokeTests.swift)

- [L8](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ReleaseSmokeTests.swift#L8) `func testReleaseLaunchCoordinateSearchAndCoreSurfaces() {`
- [L53](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/ReleaseSmokeTests.swift#L53) `func testReleaseRoutePlannerOpensAndClosesCleanly() {`

### [UITests/RoutePlannerSmokeTests.swift](../../UITests/RoutePlannerSmokeTests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/RoutePlannerSmokeTests.swift#L5) `func testWaypointEditorAndReturnToExplorer() {`

### [UITests/V62VisualVerificationTests.swift](../../UITests/V62VisualVerificationTests.swift)

- [L7](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V62VisualVerificationTests.swift#L7) `func testV62TrafficPreviewSolidWalkingAndETABubbles() {`
- [L46](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V62VisualVerificationTests.swift#L46) `func testV62RoundaboutExitInsideRingAndLanesBelowInstruction() {`
- [L72](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V62VisualVerificationTests.swift#L72) `func testV62TrafficSettingsAndAppleFallbackDisclosure() {`

### [UITests/V64DirectionsFlowUITests.swift](../../UITests/V64DirectionsFlowUITests.swift)

- [L11](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V64DirectionsFlowUITests.swift#L11) `func testDirectionsFromPlaceDetailOpensPlannerAndRoutesRepeatedly() {`
- [L60](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V64DirectionsFlowUITests.swift#L60) `func testDirectionsFromDroppedPinOpensPlanner() {`

### [UITests/V66CategorySearchUITests.swift](../../UITests/V66CategorySearchUITests.swift)

- [L5](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V66CategorySearchUITests.swift#L5) `func testRestaurantsFromMainSearchPanelCommitAndRemainAfterDelayedCallback() {`
- [L33](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V66CategorySearchUITests.swift#L33) `func testRestaurantsFromUpperStripMatchMainPanelBehavior() {`

### [UITests/V68ManeuverPreviewUITests.swift](../../UITests/V68ManeuverPreviewUITests.swift)

- [L7](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/UITests/V68ManeuverPreviewUITests.swift#L7) `func testManualZoomOutSurvivesGestureCompletionAndRecenterKeepsSelection() {`

Total matching test declarations: **447**.

## Interaction and actionable setting locations

Includes custom buttons, dismissals, menus, switches, selection controls, editable fields, gestures, drag reordering, accessibility actions and document import/export entry points. Matches can be repeated or occur in a conditional branch. Some custom function calls and callback definitions need human tracing. The companion control audit describes the inspected action outcomes.

### [Sources/Design/DesignSystem.swift](../../Sources/Design/DesignSystem.swift)

- [L406](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/DesignSystem.swift#L406) `Button(action: action) {`

### [Sources/Design/ExplorerView.swift](../../Sources/Design/ExplorerView.swift)

- [L96](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L96) `Button("Use OpenStreetMap road data") { finishRoadSetup(enable: true) }`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L97) `Button("Skip road setup", role: .cancel) { finishRoadSetup(enable: false) }`
- [L232](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L232) `showLayersOverlay.toggle()`
- [L244](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L244) `Button(action: searchVisibleArea) {`
- [L265](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L265) `.onTapGesture {`
- [L418](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L418) `Button("Open Settings") { UIApplication.shared.open(url) }`
- [L420](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L420) `Button("Done", role: .cancel) {}`
- [L434](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L434) `Button {`
- [L479](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L479) `Button {`
- [L487](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L487) `.contextMenu { Button("Discard saved trip", role: .destructive, action: navigation.dismissRecovery) }`
- [L560](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L560) `TextField("Search Maps", text: Binding(`
- [L567](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L567) `.onSubmit { submit(search.query) }`
- [L581](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L581) `NovaIconButton(title: "Clear search", icon: "xmark.circle.fill", tint: .secondary) {`
- [L594](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L594) `Button(action: cancelSearch) {`
- [L612](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L612) `Button {`
- [L658](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L658) `Button(action: action) {`
- [L693](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L693) `Button(action: closePlace) {`
- [L736](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L736) `Button("Done") { stopMeasurement() }`
- [L800](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L800) `Button {`
- [L829](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L829) `Button {`
- [L846](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L846) `Button {`
- [L1050](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ExplorerView.swift#L1050) `Button("Dismiss", systemImage: "xmark", action: closePlace).labelStyle(.iconOnly)`

### [Sources/Design/MapControls.swift](../../Sources/Design/MapControls.swift)

- [L33](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L33) `Button {`
- [L45](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L45) `.accessibilityAdjustableAction {`
- [L100](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L100) `Button(action: action) {`
- [L159](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L159) `CompassControlButton(mapHeading: heading, orientation: orientation, size: 44, action: onNorth)`
- [L162](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L162) `Button(action: onLayers) {`
- [L174](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L174) `Button(action: onPitch) {`
- [L185](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L185) `Menu {`
- [L186](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L186) `Button {`
- [L192](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L192) `Button("Follow compass heading", systemImage: "location.north.line") { onTracking(.compass) }`
- [L193](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L193) `Button("Follow direction of travel", systemImage: "location.north.line.fill") { onTracking(.course) }`
- [L243](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L243) `Button(action: onClose) {`
- [L293](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L293) `Button {`
- [L296](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L296) `isOn.wrappedValue.toggle()`
- [L332](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MapControls.swift#L332) `Button(action: action) {`

### [Sources/Design/MotorwayAssistantView.swift](../../Sources/Design/MotorwayAssistantView.swift)

- [L45](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MotorwayAssistantView.swift#L45) `Button { onServiceAreas() } label: {`
- [L51](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MotorwayAssistantView.swift#L51) `Menu {`
- [L53](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/MotorwayAssistantView.swift#L53) `Button(category.title) { onServices(category) }`

### [Sources/Design/NavigationDiagnosticsView.swift](../../Sources/Design/NavigationDiagnosticsView.swift)

- [L37](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L37) `Button("Simulate driving") { onSimulation(.driving) }`
- [L39](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L39) `Button("Simulate walking") { onSimulation(.walking) }`
- [L43](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L43) `Toggle("Demo traffic preview", isOn: $settings.debugTrafficPreview)`
- [L75](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L75) `Toggle("Record guidance diagnostics", isOn: $log.enabled)`
- [L77](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L77) `Toggle("Show live diagnostics overlay", isOn: $log.showLiveOverlay)`
- [L81](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L81) `Button("Export navigation report") {`
- [L90](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L90) `Button("Clear recorded events", role: .destructive) { log.clear() }`
- [L421](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L421) `.fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "NovaMaps-Navigation") { result in`
- [L425](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationDiagnosticsView.swift#L425) `Button("OK", role: .cancel) {}`

### [Sources/Design/NavigationPlaceActionSheet.swift](../../Sources/Design/NavigationPlaceActionSheet.swift)

- [L107](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L107) `Button("Cancel") { dismiss() }`
- [L118](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L118) `.confirmationDialog(confirmationTitle,`
- [L126](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L126) `Button("Add as next stop") {`
- [L130](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L130) `Button("Insert at best position") {`
- [L134](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L134) `Button("Keep remaining stops and set destination") {`
- [L138](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L138) `Button("Cancel", role: .cancel) { pending = nil }`
- [L142](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L142) `.confirmationDialog("Hard stop constraint",`
- [L148](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L148) `Button("Override and apply anyway", role: .destructive) {`
- [L152](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L152) `Button("Keep current route", role: .cancel) { overridePending = nil }`
- [L209](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L209) `Button {`
- [L219](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L219) `Button {`
- [L229](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationPlaceActionSheet.swift#L229) `Button {`

### [Sources/Design/NavigationRecoveryView.swift](../../Sources/Design/NavigationRecoveryView.swift)

- [L92](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationRecoveryView.swift#L92) `Button("Continue navigation", systemImage: "location.fill") {`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationRecoveryView.swift#L97) `Button("Discard saved trip", role: .destructive) {`
- [L112](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationRecoveryView.swift#L112) `Button("Close") { dismiss() }`

### [Sources/Design/NavigationScreen.swift](../../Sources/Design/NavigationScreen.swift)

- [L127](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L127) `.onTapGesture {`
- [L379](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L379) `Button("Done") { sheet = nil }`
- [L453](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L453) `Button {`
- [L462](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L462) `Button {`
- [L781](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L781) `.accessibilityAdjustableAction { direction in`
- [L840](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L840) `CompassControlButton(`
- [L850](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L850) `Button {`
- [L863](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L863) `Button {`
- [L865](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L865) `pitch.toggle()`
- [L884](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L884) `Button {`
- [L899](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L899) `Button {`
- [L1023](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1023) `Button("Navigate") {`
- [L1035](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1035) `Button { setDrawerExpanded(!drawerExpanded) } label: {`
- [L1200](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1200) `Button(role: .destructive) {`
- [L1218](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1218) `Button {`
- [L1248](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1248) `Button("Cancel change", systemImage: "xmark.circle") {`
- [L1256](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1256) `Button("Recalculate from here", systemImage: "arrow.clockwise") { session.replanFromHere() }`
- [L1289](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1289) `Button("Continue driving") { session.continueAfterStay() }`
- [L1292](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1292) `Button("Continue driving") { session.continueFromWaypoint() }`
- [L1294](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1294) `Button("Stay at stop") { session.stayAtWaypoint() }`
- [L1299](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1299) `Button("Edit remaining stops") { sheet = .waypoints }`
- [L1301](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1301) `Button("End navigation", role: .destructive) { session.end() }`
- [L1312](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1312) `Button("Resume navigation", action: session.resume)`
- [L1317](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1317) `Link("Open Settings", destination: url)`
- [L1320](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1320) `Button("Plan a walk to destination", systemImage: "figure.walk") {`
- [L1327](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1327) `Button("View trip summary", systemImage: "chart.bar.doc.horizontal") {`
- [L1366](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1366) `Button("Preview") { showOverview() }.buttonStyle(.bordered)`
- [L1367](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1367) `Button("Use route") { session.acceptOffer(); follow() }.buttonStyle(.borderedProminent)`
- [L1368](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1368) `Button("Dismiss", action: session.rejectOffer).buttonStyle(.bordered)`
- [L1417](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1417) `Menu {`
- [L1418](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1418) `Button(LocalizedStringKey(simulator.paused ? "Resume simulation" : "Pause simulation")) {`
- [L1419](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1419) `simulator.paused.toggle()`
- [L1422](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1422) `Button(scenario.title) { simulator.scenario = scenario; simulator.paused = false }`
- [L1424](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1424) `Menu("Simulation speed") {`
- [L1426](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationScreen.swift#L1426) `Button("\(rate.formatted())Ă—") { simulator.playbackRate = rate }`

### [Sources/Design/NavigationSettingsView.swift](../../Sources/Design/NavigationSettingsView.swift)

- [L15](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L15) `NavigationLink {`
- [L17](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L17) `Button {`
- [L42](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L42) `Picker("Voice language", selection: $settings.value.language) {`
- [L45](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L45) `Picker("System voice", selection: $settings.value.voiceIdentifier) {`
- [L51](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L51) `Toggle("Lower other audio during prompts", isOn: $settings.value.duckAudio)`
- [L57](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L57) `NavigationLink("Road intelligence") {`
- [L63](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L63) `Picker("Presentation", selection: Binding(`
- [L80](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L80) `Picker("Speed units", selection: $settings.value.speedUnits) {`
- [L83](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L83) `Toggle("Start in 3D", isOn: $settings.value.startsIn3D)`
- [L84](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L84) `Toggle("Automatic zoom", isOn: $settings.value.automaticZoom)`
- [L85](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L85) `Toggle("Return to navigation camera", isOn: $settings.value.resumeCamera)`
- [L87](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L87) `Stepper("Return after \(Int(settings.value.resumeSeconds)) seconds",`
- [L91](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L91) `Picker("Appearance", selection: $appearance.appearance) {`
- [L96](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L96) `Toggle("Save trip summaries", isOn: $tripHistoryEnabled)`
- [L103](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L103) `Toggle("Continue automatically at stops", isOn: $settings.value.continueAtStops)`
- [L104](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L104) `Toggle("Suggest faster routes", isOn: $settings.value.fasterRoutes)`
- [L106](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L106) `Stepper("Minimum saving \(Int(settings.value.fasterMinutes)) minutes",`
- [L108](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L108) `Stepper("Check every \(Int(settings.value.alternativeInterval / 60)) minutes",`
- [L111](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L111) `Toggle("Suggest parking near destination", isOn: $settings.value.parking)`
- [L112](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationSettingsView.swift#L112) `Toggle("Continue guidance in background", isOn: $settings.value.background)`

### [Sources/Design/NavigationStopDetailsView.swift](../../Sources/Design/NavigationStopDetailsView.swift)

- [L54](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L54) `Slider(value: $visitMinutes, in: 0...180, step: 5)`
- [L62](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L62) `Toggle("Set an arrival window", isOn: $windowEnabled)`
- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L64) `Picker("Constraint", selection: $windowKind) {`
- [L70](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L70) `DatePicker("Time", selection: $windowStart,`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L73) `DatePicker("Until", selection: $windowEnd,`
- [L76](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L76) `Toggle("Hard constraint", isOn: $windowHard)`
- [L86](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L86) `Toggle("Lock this position", isOn: $locked)`
- [L102](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L102) `Picker("Planning preference", selection: $openingRequirement) {`
- [L116](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L116) `TextField("Private note", text: $notes, axis: .vertical)`
- [L130](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L130) `Button("Cancel") { dismiss() }`
- [L133](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopDetailsView.swift#L133) `Button("Save") { save() }.fontWeight(.semibold)`

### [Sources/Design/NavigationStopEditor.swift](../../Sources/Design/NavigationStopEditor.swift)

- [L63](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L63) `.confirmationDialog("Drive to this parking?",`
- [L69](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L69) `Button("Drive to parking") {`
- [L74](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L74) `Button("Cancel", role: .cancel) { confirmParking = nil }`
- [L85](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L85) `Picker("Insert before", selection: $insertion) {`
- [L104](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L104) `Button {`
- [L118](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L118) `Button {`
- [L133](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L133) `Button("Choose another place") { selected = nil }`
- [L217](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L217) `Menu {`
- [L218](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L218) `Button("Edit visit & schedule", systemImage: "slider.horizontal.3") {`
- [L223](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L223) `Button("Move earlier", systemImage: "arrow.up") {`
- [L228](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L228) `Button("Move later", systemImage: "arrow.down") {`
- [L232](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L232) `Button("Skip stop", systemImage: "forward.end") {`
- [L235](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L235) `Button("Remove stop", systemImage: "trash", role: .destructive) {`
- [L282](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L282) `Button {`
- [L296](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L296) `Button("Cancel", action: session.cancelRemainingOptimization)`
- [L308](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L308) `Button("Allow for optimization") {`
- [L312](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L312) `Button("Not now", action: session.cancelRemainingOptimization)`
- [L343](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L343) `Button("Apply order") { session.applyRemainingOptimization(); dismiss() }`
- [L345](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L345) `Button("Cancel", action: session.cancelRemainingOptimization)`
- [L356](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L356) `Button("Dismiss", action: session.cancelRemainingOptimization)`
- [L366](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L366) `Button("Dismiss", action: session.cancelRemainingOptimization)`
- [L377](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L377) `Picker("Search area", selection: $scope) {`
- [L394](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L394) `Button {`
- [L433](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L433) `Button {`
- [L506](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L506) `Button("Drive to this parking") {`
- [L510](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L510) `Button("Add as stop") {`
- [L534](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L534) `TextField("Search places or coordinates", text: query)`
- [L538](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L538) `.onSubmit(submit)`
- [L540](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L540) `Button(action: submit) {`
- [L555](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L555) `Button {`
- [L577](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L577) `Button { pick(RouteWaypoint(place: place), at: 0) } label: {`
- [L602](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/NavigationStopEditor.swift#L602) `Button { choose(pin) } label: {`

### [Sources/Design/ParkedCarView.swift](../../Sources/Design/ParkedCarView.swift)

- [L24](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L24) `TextField("Floor or section", text: $floor)`
- [L25](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L25) `TextField("Parking note", text: $notes, axis: .vertical)`
- [L27](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L27) `Button("Save details") {`
- [L32](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L32) `Button("Update to current position", systemImage: "location.fill") {`
- [L37](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L37) `Button("Walk to parked car", systemImage: "figure.walk") {`
- [L41](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L41) `Button("Remove parked car", systemImage: "trash", role: .destructive) {`
- [L50](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L50) `Button("Save current position", systemImage: "parkingsign.circle.fill") {`
- [L65](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L65) `Button("Done") { dismiss() }`
- [L72](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L72) `.confirmationDialog("Remove the parked-car location?", isPresented: $confirmation) {`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L73) `Button("Remove parked car", role: .destructive) {`
- [L78](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ParkedCarView.swift#L78) `Button("Cancel", role: .cancel) {}`

### [Sources/Design/PlaceDetailView.swift](../../Sources/Design/PlaceDetailView.swift)

- [L169](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L169) `Button {`
- [L192](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L192) `Button {`
- [L303](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L303) `Button(action: {`
- [L323](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L323) `Button {`
- [L335](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L335) `ShareLink(item: shareURL) {`
- [L341](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L341) `Link(destination: dial) {`
- [L366](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L366) `Button {`
- [L485](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L485) `Button {`
- [L487](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L487) `hoursExpanded.toggle()`
- [L559](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L559) `Button {`
- [L561](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L561) `hoursExpanded.toggle()`
- [L689](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L689) `Button {`
- [L730](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L730) `Link(destination: dial) {`
- [L740](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L740) `Link(destination: url) {`
- [L747](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L747) `Button { sheet = .more } label: {`
- [L754](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L754) `Button {`
- [L790](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L790) `Button(action: onMeasure) {`
- [L803](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L803) `Link(destination: appleURL) {`
- [L819](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L819) `Link(destination: googleURL) {`
- [L948](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L948) `TextField("Name (optional)", text: $name)`
- [L949](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L949) `TextField("Note (optional)", text: $note, axis: .vertical)`
- [L953](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L953) `Picker("Role", selection: $role) {`
- [L961](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L961) `Picker("Collection", selection: $collectionID) {`
- [L974](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L974) `Button("Cancel") { dismiss() }`
- [L977](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L977) `Button("Save") {`
- [L1038](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L1038) `Link("Wikimedia Commons", destination: source)`
- [L1048](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L1048) `Button("Done") { dismiss() }`
- [L1090](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/PlaceDetailView.swift#L1090) `.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }`

### [Sources/Design/RoadFeeCatalogView.swift](../../Sources/Design/RoadFeeCatalogView.swift)

- [L34](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadFeeCatalogView.swift#L34) `Link("Official information", destination: url)`

### [Sources/Design/RoadIntelligenceViews.swift](../../Sources/Design/RoadIntelligenceViews.swift)

- [L241](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L241) `Link("© OpenStreetMap contributors", destination: URL(string: "https://www.openstreetmap.org/copyright")!)`
- [L255](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L255) `Toggle("Use OpenStreetMap road data", isOn: $settings.road.enabled)`
- [L261](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L261) `Toggle("Show posted speed limit", isOn: $settings.road.showLimit)`
- [L262](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L262) `Toggle("Warn when exceeding the limit", isOn: $settings.road.warnOverspeed)`
- [L264](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L264) `Stepper("Warning tolerance \(Int(settings.road.tolerance)) km/h",`
- [L266](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L266) `Toggle("Play warning sound", isOn: $settings.road.soundOverspeed)`
- [L267](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L267) `Toggle("Speak speed warning", isOn: $settings.road.speakOverspeed)`
- [L271](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L271) `Toggle("Show upcoming speed limits", isOn: $settings.road.upcomingLimit)`
- [L274](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L274) `Toggle("Fixed speed cameras", isOn: $settings.road.fixedCameras)`
- [L276](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L276) `Toggle("Red-light cameras", isOn: $settings.road.redLightCameras)`
- [L277](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L277) `Toggle("Average speed zones", isOn: $settings.road.averageSpeedZones)`
- [L278](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L278) `Toggle("Reported mobile enforcement", isOn: $settings.road.mobileCameras)`
- [L284](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L284) `Toggle("Show camera alerts", isOn: $settings.road.cameraVisual)`
- [L286](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L286) `Toggle("Show estimated average speed", isOn: $settings.road.showAverageSpeed)`
- [L288](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L288) `Toggle("Play camera warning sound", isOn: $settings.road.cameraSound)`
- [L289](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L289) `Toggle("Speak camera warnings", isOn: $settings.road.cameraVoice)`
- [L290](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L290) `Picker("Warning distance", selection: $settings.road.cameraWarningMode) {`
- [L296](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L296) `Picker("Warning lead", selection: $settings.road.cameraWarningPreference) {`
- [L304](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L304) `Stepper("Camera warning distance \(Int(settings.road.cameraDistance)) m",`
- [L311](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L311) `Toggle("Show road name or number", isOn: $settings.road.showRoadName)`
- [L312](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L312) `Toggle("Advanced lane guidance", isOn: $settings.road.showLaneGuidance)`
- [L314](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L314) `Toggle("Lane voice", isOn: $settings.road.laneVoice)`
- [L315](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L315) `Picker("Advance timing", selection: $settings.road.laneAdvanceTiming) {`
- [L320](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L320) `Toggle("Show mapped lane layout", isOn: $settings.road.showMappedLaneLayout)`
- [L322](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L322) `Toggle("Show highway signboards", isOn: $settings.road.showHighwaySignboards)`
- [L335](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L335) `Toggle("Show traffic signals", isOn: $settings.road.showTrafficSignals)`
- [L336](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L336) `Toggle("Show stop and give-way signs", isOn: $settings.road.showStopSigns)`
- [L337](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L337) `Toggle("Show railway crossings", isOn: $settings.road.showRailwayCrossings)`
- [L338](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L338) `Toggle("Show tunnels and bridges", isOn: $settings.road.showStructures)`
- [L339](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L339) `Toggle("Show toll roads", isOn: $settings.road.showToll)`
- [L340](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L340) `Toggle("Show height, weight and access restrictions", isOn: $settings.road.showRestrictions)`
- [L341](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L341) `Toggle("Show mapped camera markers", isOn: $settings.road.showCameraMarkers)`
- [L344](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L344) `NavigationLink {`
- [L359](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoadIntelligenceViews.swift#L359) `Button("Clear road data cache", role: .destructive) {`

### [Sources/Design/RouteLibraryView.swift](../../Sources/Design/RouteLibraryView.swift)

- [L59](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L59) `Toggle("Keep route history", isOn: $library.historyEnabled)`
- [L82](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L82) `Button("Clear route history", role: .destructive) { clearing = true }`
- [L89](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L89) `TextField("Route name", text: $name)`
- [L90](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L90) `Button("Cancel", role: .cancel) {}`
- [L91](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L91) `Button("Save") {`
- [L96](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L96) `.confirmationDialog("Clear route history?", isPresented: $clearing) {`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L97) `Button("Clear route history", role: .destructive) { library.clearHistory() }`
- [L98](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L98) `Button("Cancel", role: .cancel) {}`
- [L113](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L113) `Button {`
- [L127](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L127) `Button {`
- [L161](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L161) `Menu {`
- [L163](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L163) `Button(record.favorite`
- [L169](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L169) `Button("Rename itinerary", systemImage: "pencil") {`
- [L174](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L174) `Button("Duplicate itinerary", systemImage: "plus.square.on.square") {`
- [L177](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L177) `Button("Trip notes", systemImage: "note.text") {`
- [L181](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L181) `Button("Share itinerary", systemImage: "square.and.arrow.up") {`
- [L184](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L184) `Button("Delete itinerary", systemImage: "trash", role: .destructive) {`
- [L228](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L228) `Link(destination: url) { Label("Website", systemImage: "safari").frame(minHeight: 44) }`
- [L230](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteLibraryView.swift#L230) `Button(action: add) {`

### [Sources/Design/RouteOptimizationViews.swift](../../Sources/Design/RouteOptimizationViews.swift)

- [L15](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L15) `Button {`
- [L35](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L35) `Button("Cancel") { session.cancelOptimization() }`
- [L48](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L48) `Button("Try again") { session.requestOptimization() }`
- [L59](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L59) `Button("Try again") { session.requestOptimization() }`
- [L65](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L65) `Button {`
- [L121](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L121) `Button("Use Valhalla estimate") {`
- [L127](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L127) `Button("Not now") { session.cancelOptimization() }`
- [L167](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L167) `Button("Keep original") {`
- [L173](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteOptimizationViews.swift#L173) `Button("Apply") {`

### [Sources/Design/RoutePlannerPanel.swift](../../Sources/Design/RoutePlannerPanel.swift)

- [L64](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L64) `Button {`
- [L81](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L81) `DatePicker(scheduleChoice.title, selection: Binding(`
- [L108](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L108) `Button("Restore draft") { session.restoreRecoverableDraft() }`
- [L110](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L110) `Button("Discard") { session.discardRecoverableDraft() }`
- [L124](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L124) `Button {`
- [L156](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L156) `Menu {`
- [L158](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L158) `Button {`
- [L183](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L183) `Menu {`
- [L184](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L184) `Toggle("Avoid highways", isOn: preference(\.avoidHighways))`
- [L185](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L185) `Toggle("Avoid tolls", isOn: preference(\.avoidTolls))`
- [L186](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L186) `Toggle("Avoid ferries", isOn: preference(\.avoidFerries))`
- [L226](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L226) `Menu {`
- [L227](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L227) `Button("Reverse itinerary", systemImage: "arrow.up.arrow.down") {`
- [L231](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L231) `Button("Undo", systemImage: "arrow.uturn.backward") {`
- [L236](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L236) `Toggle("Keep origin fixed", isOn: Binding(`
- [L240](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L240) `Toggle("Keep destination fixed", isOn: Binding(`
- [L272](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L272) `Button {`
- [L320](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L320) `Button {`
- [L392](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L392) `Menu {`
- [L394](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L394) `Button("Set as origin", systemImage: "location.fill") {`
- [L399](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L399) `Button("Set as destination", systemImage: "mappin") {`
- [L404](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L404) `Button("Move earlier", systemImage: "arrow.up") {`
- [L409](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L409) `Button("Move later", systemImage: "arrow.down") {`
- [L413](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L413) `Button(waypoint.isLocked`
- [L419](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L419) `Button("Edit details", systemImage: "slider.horizontal.3") {`
- [L423](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L423) `Button("Remove stop", systemImage: "trash", role: .destructive) {`
- [L490](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L490) `calculateButton("Calculate route")`
- [L495](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L495) `calculateButton("Try again")`
- [L503](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L503) `Button("Cancel", role: .cancel) { session.cancel() }`
- [L519](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L519) `Button("Fit route on map", systemImage: "arrow.up.left.and.arrow.down.right") {`
- [L524](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L524) `calculateButton("Try again")`
- [L531](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L531) `calculateButton("Try again")`
- [L538](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L538) `calculateButton("Calculate route")`
- [L541](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L541) `Button("Recalculate", systemImage: "arrow.clockwise") { calculate() }`
- [L547](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L547) `private func calculateButton(_ title: LocalizedStringKey) -> some View {`
- [L548](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePlannerPanel.swift#L548) `Button(action: calculate) {`

### [Sources/Design/RoutePreviewViews.swift](../../Sources/Design/RoutePreviewViews.swift)

- [L72](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L72) `.confirmationDialog("Share your current location?", isPresented: $confirmLocationSharing, titleVisibility: .visible) {`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L73) `Button("Share without GPS coordinates") { share(includeCurrent: false) }`
- [L74](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L74) `Button("Include GPS coordinates") { share(includeCurrent: true) }`
- [L75](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L75) `Button("Cancel", role: .cancel) {}`
- [L80](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L80) `TextField("Route name", text: $routeName)`
- [L81](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L81) `Button("Cancel", role: .cancel) {}`
- [L82](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L82) `Button("Save") {`
- [L112](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L112) `// Primary full-width vivid green GO / Start navigation button (always immediately hittable)`
- [L113](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L113) `Button(action: startNavigation) {`
- [L143](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L143) `return Button {`
- [L259](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L259) `Button(action: action) {`
- [L347](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L347) `Menu {`
- [L349](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L349) `Button {`
- [L381](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L381) `Button {`
- [L399](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L399) `Button("Save itinerary", systemImage: "bookmark") {`
- [L411](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L411) `Button("Share itinerary", systemImage: "square.and.arrow.up") {`
- [L421](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L421) `Button("Open in Apple Maps", systemImage: "map") { openURL(link.url) }`
- [L439](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L439) `return AppleMapsHandoff.link(waypoints: session.resolvedWaypoints, mode: session.draft.mode,`
- [L483](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RoutePreviewViews.swift#L483) `Button { focus(step) } label: { stepLabel(step, maneuver: maneuver) }`

### [Sources/Design/RouteShareViews.swift](../../Sources/Design/RouteShareViews.swift)

- [L92](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteShareViews.swift#L92) `Toggle("Include private labels and notes", isOn: $includePrivateDetails)`
- [L118](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteShareViews.swift#L118) `Button("Done") { dismiss() }`
- [L121](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteShareViews.swift#L121) `ShareLink(item: text) {`
- [L148](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteShareViews.swift#L148) `TextField("Private notes", text: $notes, axis: .vertical)`
- [L161](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteShareViews.swift#L161) `Button("Cancel") { dismiss() }`
- [L164](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteShareViews.swift#L164) `Button("Save") {`

### [Sources/Design/RouteWaypointDetailsView.swift](../../Sources/Design/RouteWaypointDetailsView.swift)

- [L54](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L54) `Slider(value: $visitMinutes, in: 0...180, step: 5)`
- [L58](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L58) `Button(shortDuration(value)) { visitMinutes = value }`
- [L70](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L70) `Toggle("Set an arrival window", isOn: $windowEnabled)`
- [L73](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L73) `Picker("Constraint", selection: $windowKind) {`
- [L79](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L79) `DatePicker("Time", selection: $windowStart,`
- [L82](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L82) `DatePicker("Until", selection: $windowEnd,`
- [L85](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L85) `Toggle("Hard constraint", isOn: $windowHard)`
- [L95](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L95) `Toggle("Lock this position", isOn: $locked)`
- [L111](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L111) `Picker("Planning preference", selection: $openingRequirement) {`
- [L125](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L125) `TextField("Private note", text: $notes, axis: .vertical)`
- [L139](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L139) `Button("Cancel") { dismiss() }`
- [L142](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointDetailsView.swift#L142) `Button("Save") { save() }`

### [Sources/Design/RouteWaypointEditor.swift](../../Sources/Design/RouteWaypointEditor.swift)

- [L19](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L19) `Button {`
- [L42](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L42) `Button {`
- [L66](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L66) `TextField("Search places or coordinates", text: $search.query)`
- [L71](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L71) `.onSubmit(submit)`
- [L74](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L74) `NovaIconButton(title: "Clear search", icon: "xmark.circle.fill", tint: .secondary) {`
- [L86](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L86) `Button {`
- [L111](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L111) `Button {`
- [L146](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L146) `Button {`
- [L196](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L196) `Button {`
- [L206](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L206) `Button(action: submit) {`
- [L228](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L228) `Button {`
- [L247](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/RouteWaypointEditor.swift#L247) `Button("Try again", action: submit).font(.subheadline.weight(.semibold))`

### [Sources/Design/SavedPlacesView.swift](../../Sources/Design/SavedPlacesView.swift)

- [L155](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L155) `Menu {`
- [L158](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L158) `Button {`
- [L169](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L169) `Button {`
- [L176](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L176) `Button {`
- [L186](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L186) `Button {`
- [L192](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L192) `Button {`
- [L206](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L206) `Button("Done") { dismiss() }`
- [L228](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L228) `.fileExporter(isPresented: $isExporting, document: exportDocument, contentType: .json,`
- [L234](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L234) `.fileImporter(isPresented: $isImporting, allowedContentTypes: [.json]) { result in`
- [L254](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L254) `Button("OK", role: .cancel) {}`
- [L259](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L259) `Button("Cancel", role: .cancel) {}`
- [L260](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L260) `Button("Reset", role: .destructive) {`
- [L286](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L286) `Button("Restore from backup") {`
- [L293](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L293) `Button("Reset storage", role: .destructive) {`
- [L351](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L351) `TextField("Search saved places", text: $query)`
- [L354](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L354) `Button { query = "" } label: {`
- [L365](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L365) `Button {`
- [L390](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L390) `Button {`
- [L410](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L410) `Button {`
- [L428](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L428) `Button {`
- [L458](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L458) `Button {`
- [L470](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L470) `Button {`
- [L504](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L504) `Button {`
- [L535](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L535) `.onTapGesture {`
- [L564](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L564) `Button("Clear search history", role: .destructive) {`
- [L592](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L592) `Button {`
- [L678](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L678) `Button(action: onNavigate) {`
- [L689](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L689) `Menu {`
- [L690](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L690) `Button {`
- [L695](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L695) `Button(role: .destructive, action: onDelete) {`
- [L710](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L710) `.onTapGesture(perform: onSelect)`
- [L729](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L729) `TextField("Collection name", text: $name)`
- [L730](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L730) `Toggle("Show on map", isOn: $isVisibleOnMap)`
- [L737](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L737) `Button {`
- [L758](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L758) `Button {`
- [L775](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L775) `Button("Delete collection", role: .destructive) {`
- [L786](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L786) `Button("Cancel") { dismiss() }`
- [L789](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L789) `Button("Save") {`
- [L833](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L833) `TextField("Name (optional)", text: $name)`
- [L834](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L834) `TextField("Note (optional)", text: $note, axis: .vertical)`
- [L838](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L838) `Picker("Role", selection: $role) {`
- [L846](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L846) `Picker("Collection", selection: $collectionID) {`
- [L859](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L859) `Button("Cancel") { dismiss() }`
- [L862](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L862) `Button("Save") {`
- [L925](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L925) `Picker("Mode", selection: $mode) {`
- [L952](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L952) `Toggle("Import valid items only", isOn: $allowCorruptedPartial)`
- [L963](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L963) `Button("Cancel") { dismiss() }`
- [L966](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L966) `Button("Import") {`
- [L978](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L978) `Button("Cancel", role: .cancel) {}`
- [L979](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L979) `Button("Replace all", role: .destructive) {`
- [L1022](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L1022) `Button("Restore") {`
- [L1041](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SavedPlacesView.swift#L1041) `Button("Done") { dismiss() }`

### [Sources/Design/SearchContents.swift](../../Sources/Design/SearchContents.swift)

- [L65](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L65) `Button("Show all", action: onClearCluster)`
- [L79](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L79) `Button(action: onShowResults) {`
- [L123](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L123) `Button(action: onSearchWider) {`
- [L134](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L134) `Button(action: onRetry) {`
- [L150](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L150) `Button(action: onRetry) {`
- [L172](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L172) `Button {`
- [L204](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L204) `Button(action: onExpandResults) {`
- [L309](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L309) `Button { onSavedPin(pin) } label: {`
- [L336](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L336) `Button("Clear") { library.clearRecentPlaces() }`
- [L347](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L347) `Button {`
- [L374](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L374) `Button("Clear") { library.clearHistory() }`
- [L385](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L385) `Button {`
- [L413](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L413) `Button { onSavedPin(pin) } label: {`
- [L441](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L441) `categoryButton(category)`
- [L446](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L446) `Toggle("Search in this map area", isOn: $search.inVisibleRegion)`
- [L454](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L454) `private func categoryButton(_ category: PlaceCategory) -> some View {`
- [L456](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L456) `return Button { onCategory(category) } label: {`
- [L488](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SearchContents.swift#L488) `Button(action: action) {`

### [Sources/Design/ServiceAreaListView.swift](../../Sources/Design/ServiceAreaListView.swift)

- [L60](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ServiceAreaListView.swift#L60) `Button("Close") { dismiss() }`
- [L69](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/ServiceAreaListView.swift#L69) `Button {`

### [Sources/Design/SettingsView.swift](../../Sources/Design/SettingsView.swift)

- [L32](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L32) `NavigationLink {`
- [L39](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L39) `NavigationLink {`
- [L41](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L41) `Picker("Distance units", selection: $settings.units) {`
- [L51](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L51) `NavigationLink {`
- [L60](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L60) `Toggle("Haptic feedback", isOn: $settings.haptics)`
- [L68](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L68) `NavigationLink {`
- [L75](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L75) `NavigationLink {`
- [L82](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L82) `NavigationLink {`
- [L90](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L90) `NavigationLink {`
- [L92](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L92) `Toggle("Avoid highways", isOn: $routes.preferences.avoidHighways)`
- [L93](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L93) `Toggle("Avoid tolls", isOn: $routes.preferences.avoidTolls)`
- [L94](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L94) `Toggle("Avoid ferries", isOn: $routes.preferences.avoidFerries)`
- [L104](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L104) `NavigationLink {`
- [L114](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L114) `NavigationLink {`
- [L122](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L122) `NavigationLink {`
- [L149](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L149) `Toggle("Keep route history", isOn: $routes.historyEnabled)`
- [L155](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L155) `Button(role: .destructive) {`
- [L174](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L174) `NavigationLink {`
- [L183](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L183) `Button(role: .destructive) {`
- [L216](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L216) `Button("Done") { dismiss() }`
- [L224](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L224) `Button("Cancel", role: .cancel) {}`
- [L225](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L225) `Button("Reset", role: .destructive) {`
- [L289](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L289) `Button {`
- [L398](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L398) `.toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }`
- [L434](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L434) `Toggle("Traffic", isOn: $settings.traffic)`
- [L438](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L438) `Toggle("Terrain relief", isOn: $settings.terrain)`
- [L442](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L442) `Toggle("Points of Interest", isOn: $settings.showPOIs)`
- [L447](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L447) `Toggle("Muted map", isOn: $settings.mutedMap)`
- [L453](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L453) `Toggle("Show mapped camera markers", isOn: $navigation.road.showCameraMarkers)`
- [L478](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L478) `Picker("Routing provider", selection: $selectedProvider) {`
- [L510](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L510) `Toggle("Automatic fallback routing", isOn: $fallbackEnabled)`
- [L592](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L592) `Toggle("Integrate traffic into active route", isOn: $settings.integrateTrafficIntoRoute)`
- [L593](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L593) `Toggle("Apple Native Traffic fallback", isOn: $settings.appleNativeTrafficFallback)`
- [L595](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L595) `Toggle("Show traffic incidents", isOn: $settings.showTrafficIncidents)`
- [L596](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L596) `Toggle("Show traffic delays", isOn: $settings.showTrafficDelays)`
- [L603](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L603) `Toggle("Surrounding roads traffic", isOn: $settings.traffic)`
- [L627](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L627) `Toggle("Enable TomTom live traffic", isOn: $tomtomEnabled)`
- [L639](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L639) `SecureField("TomTom Developer API key", text: $tomtomKeyInput)`
- [L643](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L643) `Button("Save key") {`
- [L655](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L655) `Button("Remove key", role: .destructive) {`
- [L687](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L687) `Picker("Search provider", selection: $settings.searchProvider) {`
- [L706](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L706) `Picker("POI provider", selection: $settings.poiProvider) {`
- [L714](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L714) `Toggle("OpenStreetMap details for Photon places", isOn: $settings.externalPlaceEnrichmentEnabled)`
- [L732](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L732) `Toggle("Low-data mode", isOn: $settings.lowDataMode)`
- [L737](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L737) `Button("Reset counters", role: .destructive) {`
- [L760](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L760) `Picker("Map browsing", selection: $settings.browseOrientation) {`
- [L764](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L764) `Picker("Walking navigation", selection: $settings.walkingOrientation) {`
- [L768](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L768) `Picker("Driving navigation", selection: $settings.drivingOrientation) {`
- [L772](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L772) `Picker("Cycling navigation", selection: $settings.cyclingOrientation) {`
- [L776](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/SettingsView.swift#L776) `Picker("Free Drive", selection: $settings.freeDriveOrientation) {`

### [Sources/Design/TransitNavigationView.swift](../../Sources/Design/TransitNavigationView.swift)

- [L93](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/TransitNavigationView.swift#L93) `Button { onStep(false) } label: {`
- [L99](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/TransitNavigationView.swift#L99) `Button { onStep(true) } label: {`

### [Sources/Design/TripSummaryView.swift](../../Sources/Design/TripSummaryView.swift)

- [L82](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/TripSummaryView.swift#L82) `.onDelete { offsets in`
- [L89](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/TripSummaryView.swift#L89) `Button("Clear trip history", role: .destructive) { store.clear() }`
- [L97](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/TripSummaryView.swift#L97) `Button("Done") { dismiss() }`
- [L101](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Design/TripSummaryView.swift#L101) `Toggle("Save trip summaries", isOn: $historyEnabled)`

### [Sources/Map/MapEngine.swift](../../Sources/Map/MapEngine.swift)

- [L99](https://github.com/Brabal01/nova-maps-ios/blob/8e7f9d8e81d9edfb43d45b5f06b0ecc3f8c2f6af/Sources/Map/MapEngine.swift#L99) `isPitched.toggle()`

Total matching interaction sites: **478**.

## Per-file test signals

These lexical counts supplement the test-case inventory. Assertions count matching sites, not executed assertions. Test-double and waits columns show presence of any matching indicators. Fixed sleeps, racing fixture callbacks and long UI existence waits warrant review after a reproducible fail. A test double is useful for deterministic paths and does not establish service behavior. Empty indicators do not show that a suite lacks that property.

| Suite file | Assertions or expectations | Timing markers | Fixture, stub or double markers |
|---|---:|---:|---:|
| [Tests/CityReplayScenariosTests.swift](../../Tests/CityReplayScenariosTests.swift) | 28 | 0 | 2 |
| [Tests/ExplorerPresentationTests.swift](../../Tests/ExplorerPresentationTests.swift) | 24 | 0 | 0 |
| [Tests/GeoPointTests.swift](../../Tests/GeoPointTests.swift) | 18 | 0 | 0 |
| [Tests/GlobalTrafficAndRenderingV62Tests.swift](../../Tests/GlobalTrafficAndRenderingV62Tests.swift) | 57 | 0 | 0 |
| [Tests/LiveNavigationAccuracyTests.swift](../../Tests/LiveNavigationAccuracyTests.swift) | 9 | 1 | 3 |
| [Tests/NavigationAccuracyTests.swift](../../Tests/NavigationAccuracyTests.swift) | 75 | 0 | 4 |
| [Tests/NavigationCameraAndStreetNamesV62Tests.swift](../../Tests/NavigationCameraAndStreetNamesV62Tests.swift) | 28 | 0 | 0 |
| [Tests/NavigationEngineTests.swift](../../Tests/NavigationEngineTests.swift) | 132 | 8 | 30 |
| [Tests/NavigationEngineV5Tests.swift](../../Tests/NavigationEngineV5Tests.swift) | 30 | 0 | 5 |
| [Tests/OpenDataSearchAndLibraryTests.swift](../../Tests/OpenDataSearchAndLibraryTests.swift) | 24 | 0 | 0 |
| [Tests/POIDataSafetyTests.swift](../../Tests/POIDataSafetyTests.swift) | 18 | 3 | 6 |
| [Tests/PersistenceSafetyAndImportTests.swift](../../Tests/PersistenceSafetyAndImportTests.swift) | 75 | 0 | 0 |
| [Tests/RoadIntelligenceTests.swift](../../Tests/RoadIntelligenceTests.swift) | 89 | 0 | 4 |
| [Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift](../../Tests/RoundaboutLaneAndRoadObjectsV62Tests.swift) | 40 | 0 | 1 |
| [Tests/RouteLibraryAndSpatialTests.swift](../../Tests/RouteLibraryAndSpatialTests.swift) | 36 | 0 | 1 |
| [Tests/RoutePlanningTests.swift](../../Tests/RoutePlanningTests.swift) | 44 | 1 | 3 |
| [Tests/RouteRenderingAndPerformanceTests.swift](../../Tests/RouteRenderingAndPerformanceTests.swift) | 25 | 0 | 6 |
| [Tests/RoutingArchitectureTests.swift](../../Tests/RoutingArchitectureTests.swift) | 42 | 0 | 5 |
| [Tests/SearchEngineTests.swift](../../Tests/SearchEngineTests.swift) | 28 | 7 | 2 |
| [Tests/SettingsAndLibraryTests.swift](../../Tests/SettingsAndLibraryTests.swift) | 26 | 0 | 2 |
| [Tests/SpeedCameraTests.swift](../../Tests/SpeedCameraTests.swift) | 76 | 0 | 8 |
| [Tests/TrafficRenderingEngineTests.swift](../../Tests/TrafficRenderingEngineTests.swift) | 37 | 0 | 0 |
| [Tests/V633CrashStabilityTests.swift](../../Tests/V633CrashStabilityTests.swift) | 37 | 0 | 0 |
| [Tests/V633MapRenderingAndMarkersTests.swift](../../Tests/V633MapRenderingAndMarkersTests.swift) | 17 | 0 | 1 |
| [Tests/V633SearchEngineAndCameraTests.swift](../../Tests/V633SearchEngineAndCameraTests.swift) | 60 | 2 | 15 |
| [Tests/V63NavigationAndRenderingTests.swift](../../Tests/V63NavigationAndRenderingTests.swift) | 60 | 0 | 6 |
| [Tests/V63PedestrianMapMatchingTests.swift](../../Tests/V63PedestrianMapMatchingTests.swift) | 18 | 0 | 18 |
| [Tests/V63SearchAndGlobalMatrixTests.swift](../../Tests/V63SearchAndGlobalMatrixTests.swift) | 27 | 0 | 11 |
| [Tests/V641GooglePlacesCompletionTests.swift](../../Tests/V641GooglePlacesCompletionTests.swift) | 52 | 0 | 4 |
| [Tests/V641RoutingRendererRecoveryTests.swift](../../Tests/V641RoutingRendererRecoveryTests.swift) | 24 | 0 | 4 |
| [Tests/V642MapSearchNavigationTests.swift](../../Tests/V642MapSearchNavigationTests.swift) | 44 | 0 | 0 |
| [Tests/V64CameraAndSearchRecoveryTests.swift](../../Tests/V64CameraAndSearchRecoveryTests.swift) | 37 | 0 | 1 |
| [Tests/V64GooglePlacesTests.swift](../../Tests/V64GooglePlacesTests.swift) | 45 | 0 | 1 |
| [Tests/V64RoutingRecoveryTests.swift](../../Tests/V64RoutingRecoveryTests.swift) | 46 | 0 | 2 |
| [Tests/V65NavigationAccuracyTests.swift](../../Tests/V65NavigationAccuracyTests.swift) | 33 | 0 | 5 |
| [Tests/V66RoadIntelligenceTests.swift](../../Tests/V66RoadIntelligenceTests.swift) | 43 | 0 | 0 |
| [Tests/V66SearchRecoveryTests.swift](../../Tests/V66SearchRecoveryTests.swift) | 45 | 2 | 11 |
| [Tests/V66ValhallaMetadataTests.swift](../../Tests/V66ValhallaMetadataTests.swift) | 61 | 0 | 3 |
| [Tests/V67LaneGuidanceTests.swift](../../Tests/V67LaneGuidanceTests.swift) | 111 | 0 | 13 |
| [Tests/V68ActiveItineraryTests.swift](../../Tests/V68ActiveItineraryTests.swift) | 70 | 5 | 6 |
| [Tests/V68InsertionPlannerTests.swift](../../Tests/V68InsertionPlannerTests.swift) | 6 | 0 | 14 |
| [Tests/V68ManeuverPreviewRecoveryTests.swift](../../Tests/V68ManeuverPreviewRecoveryTests.swift) | 92 | 0 | 29 |
| [Tests/V68TripPlannerTests.swift](../../Tests/V68TripPlannerTests.swift) | 120 | 0 | 11 |
| [Tests/V69LifecycleRecoveryTests.swift](../../Tests/V69LifecycleRecoveryTests.swift) | 41 | 0 | 3 |
| [Tests/V69LongSessionTests.swift](../../Tests/V69LongSessionTests.swift) | 14 | 0 | 0 |
| [Tests/V69ResourcePolicyTests.swift](../../Tests/V69ResourcePolicyTests.swift) | 23 | 0 | 1 |
| [UITests/ExplorerSmokeTests.swift](../../UITests/ExplorerSmokeTests.swift) | 26 | 20 | 1 |
| [UITests/InterfaceJourneyTests.swift](../../UITests/InterfaceJourneyTests.swift) | 57 | 38 | 13 |
| [UITests/NavigationSmokeTests.swift](../../UITests/NavigationSmokeTests.swift) | 49 | 36 | 0 |
| [UITests/RedesignJourneyTests.swift](../../UITests/RedesignJourneyTests.swift) | 18 | 11 | 3 |
| [UITests/ReleaseSmokeTests.swift](../../UITests/ReleaseSmokeTests.swift) | 17 | 15 | 3 |
| [UITests/RoutePlannerSmokeTests.swift](../../UITests/RoutePlannerSmokeTests.swift) | 8 | 6 | 1 |
| [UITests/V62VisualVerificationTests.swift](../../UITests/V62VisualVerificationTests.swift) | 14 | 16 | 3 |
| [UITests/V64DirectionsFlowUITests.swift](../../UITests/V64DirectionsFlowUITests.swift) | 15 | 12 | 8 |
| [UITests/V66CategorySearchUITests.swift](../../UITests/V66CategorySearchUITests.swift) | 11 | 6 | 3 |
| [UITests/V68ManeuverPreviewUITests.swift](../../UITests/V68ManeuverPreviewUITests.swift) | 18 | 11 | 2 |
