import MapKit
import SwiftUI
import UIKit
import Combine

enum NovaAppTab: String, CaseIterable, Identifiable {
    case map, search, saved, settings
    var id: String { rawValue }
}

@MainActor
struct ExplorerView: View {
    let settings: MapSettings
    @State private var map = MapEngine()
    @State private var location = LocationEngine()
    @State private var search = SearchEngine(provider: ApplePlaceSearchProvider())
    @State private var library = LocalLibrary()
    @State private var detail = PlaceDetailService()
    @State private var connectivity = Connectivity()
    @State private var routes = RouteFlow()
    @State private var navigation = NavigationSession()
    @State private var presentation = ExplorerPresentation()
    @State private var freePanelPosition: CGFloat?
    @State private var sheets = SheetCoordinator()
    @State private var selectionCoordinator = PlaceSelectionCoordinator()
    @State private var cameraCoordinator = MapCameraCoordinator()
    @State private var radar = RadarLayerStore()
    @State private var transit = TransitLayerStore()
    @State private var transitService = TransitousService()
    @State private var favoriteTransitStops = FavoriteTransitStopStore()
    @State private var searchCameraDecision: SearchCameraDecision?
    @State private var clusterPlaces: [PlaceResult]? = nil
    @State private var searchAnchor: MKCoordinateRegion?
    @State private var returnSearchViewport: MKCoordinateRegion?
    @State private var routePlannerReturnViewport: MKCoordinateRegion?
    @State private var offersAreaSearch = false
    @State private var movedWhileSearching = false
    @State private var requestedTracking: TrackingMode?
    @State private var showLocationHelp = false
    @State private var showRoadSetup = false
    @State private var pendingRoadStart: RoadStart?
    @State private var showLayersOverlay = false
    @State private var bottomPanelHeight: CGFloat = 280
    @State private var topLightSearchPanelHeight: CGFloat = 260
    @State private var homeSelectedMode: RouteMode = .driving
    @State private var activeSearchCategory: PlaceCategory? = nil
    @State private var searchSortByDistance = false
    @State private var searchOpenNowOnly = false
    @State private var searchParkingFilter: ParkingFilter = .all
    @State private var showSearchFiltersSheet = false
    /// Monotonic owner for all Explorer search/selection actions so late async callbacks never overwrite a newer action.
    @State private var searchActionGeneration = 0
    /// Guards against a second "Directions" tap restarting the planner while the first is loading.
    @State private var routePlannerOpenedAt = Date.distantPast
    #if DEBUG
    @State private var pendingSimulation: RouteMode?
    #endif
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme

    init(settings: MapSettings) {
        self.settings = settings
        _search = State(initialValue: SearchEngine(provider: HybridPlaceSearchProvider(settings: settings)))
        _routes = State(initialValue: RouteFlow(searchProvider: HybridPlaceSearchProvider(settings: settings)))
        #if DEBUG
        if InterfaceFixtures.cityViewportEnabled {
            let map = MapEngine()
            map.region = InterfaceFixtures.region
            _map = State(initialValue: map)
        }
        if InterfaceFixtures.enabled {
            _search = State(initialValue: SearchEngine(provider: InterfaceFixtures.Places()))
            _routes = State(initialValue: RouteFlow(provider: InterfaceFixtures.Routes(), defaults: InterfaceFixtures.defaults))
            let fixtureLibrary = LocalLibrary(defaults: InterfaceFixtures.defaults)
            if InterfaceFixtures.recentHistoryEnabled {
                InterfaceFixtures.seedRecentHistory(in: fixtureLibrary)
            }
            if InterfaceFixtures.favoritesEnabled {
                InterfaceFixtures.seedFavorites(in: fixtureLibrary)
            }
            _library = State(initialValue: fixtureLibrary)
        }
        if InterfaceLayerFixtures.enabled {
            let defaults = UserDefaults(suiteName: "cz.novamaps.ios.ui-layer-fixtures") ?? InterfaceFixtures.defaults
            let session = NavigationSession(defaults: defaults)
            session.settings.road.radarMapEnabled = false
            session.settings.road.radarMapConsent = false
            _navigation = State(initialValue: session)
            _radar = State(initialValue: RadarLayerStore(provider: InterfaceLayerFixtures.Radars()))
            let service = InterfaceLayerFixtures.transitService()
            _transitService = State(initialValue: service)
            _transit = State(initialValue: TransitLayerStore(service: service))
            _favoriteTransitStops = State(initialValue: FavoriteTransitStopStore(defaults: defaults))
        }
        if InterfaceFixtures.enabled && ProcessInfo.processInfo.arguments.contains("--nova-uitest-stopped-recovery") {
            _navigation = State(initialValue: InterfaceFixtures.stoppedTrip())
        }
        #endif
    }

    private enum RoadStart {
        case guided(NavigationRoute)
        case freeDrive
    }

    private var usesFixtureLocation: Bool {
        #if DEBUG
        InterfaceFixtures.enabled
        #else
        false
        #endif
    }

    private var panel: PanelHeight { presentation.height }
    private var searchPlaces: [PlaceResult] {
        !routes.isOpen && presentation.showsSearchMarkers ? search.places : []
    }

    /// True when showing Light Search Results layout (Reference 10: top-anchored results card with live map below).
    private var usesTopAnchoredLightSearch: Bool {
        colorScheme == .light
            && !routes.isOpen
            && presentation.context == .search
            && !searchFocused
    }

    /// True when showing the top Origin/Destination route bar (Reference 02).
    private var showsRouteTopEndpointsBar: Bool {
        routes.isOpen && routes.target == nil && routes.screen == .plan && routes.selectedPlace == nil && !routes.isPickingOnMap
    }

    /// True when showing the 4-mode capsule row directly above the bottom sheet (References 01 & 02).
    private var showsTransportModeRow: Bool {
        if searchFocused || routes.isPickingOnMap { return false }
        if routes.isOpen {
            return routes.target == nil && routes.screen == .plan && routes.selectedPlace == nil
        }
        return presentation.context == .browse
    }

    /// True when showing the search category strip below the top search bar (References 05, 06, 10).
    private var showsSearchCategoryStrip: Bool {
        guard !routes.isOpen, !searchFocused else { return false }
        if presentation.context == .search { return true }
        if presentation.context == .place && presentation.placeReturn == .search { return true }
        return false
    }

    var body: some View {
        Group {
            if navigation.visible {
                NavigationScreen(session: navigation, mapSettings: settings, favorites: library.pins,
                                 radar: radar,
                                 offline: connectivity.isOffline,
                                 planWalk: { openRoutePlanner(destination: $0, mode: .walking) },
                                 planDrive: { openRoutePlanner() })
            } else {
                explorer
            }
        }
        .tint(NovaPalette.accent)
        .alert("Road intelligence", isPresented: $showRoadSetup) {
            Button("Use OpenStreetMap road data") { finishRoadSetup(enable: true) }
            Button("Skip road setup", role: .cancel) { finishRoadSetup(enable: false) }
        } message: {
            Text("Show mapped traffic signals, stop signs, and railway crossings while driving. Nova Maps sends your approximate driving area to OpenStreetMap’s Overpass service. You can change this in Settings.")
        }
        .onChange(of: settings.units, initial: true) { _, value in navigation.distanceUnits = value }
        .onChange(of: settings.transitLayer) { _, enabled in
            transit.configure(enabled: enabled)
            if !navigation.visible, let viewport = radarViewport() { transit.update(viewport) }
        }
        .onChange(of: navigation.settings.road) { _, value in
            radar.configure(options: value, hasConsent: value.allowsRadarMapData)
            if !navigation.visible, let viewport = radarViewport() { radar.update(viewport) }
        }
        .onChange(of: navigation.visible) { _, active in
            guard !active, let viewport = radarViewport() else { return }
            radar.configure(options: navigation.settings.road, hasConsent: navigation.settings.road.allowsRadarMapData)
            radar.update(viewport)
            transit.configure(enabled: settings.transitLayer)
            transit.update(viewport)
        }
        .task {
            radar.configure(options: navigation.settings.road, hasConsent: navigation.settings.road.allowsRadarMapData)
            transit.configure(enabled: settings.transitLayer)
            if let viewport = radarViewport() {
                radar.update(viewport)
                transit.update(viewport)
            }
            await radar.loadCacheBytes()
        }
        .onChange(of: settings.searchProvider) { _, _ in handleSearchProviderChange() }
        .onChange(of: settings.poiProvider) { _, _ in handleSearchProviderChange() }
        .onChange(of: settings.lowDataMode) { _, _ in handleSearchProviderChange() }
        .onChange(of: routes.session.alternatives.map(\.id)) { if !navigation.visible { routes.refreshTraffic(settings: settings) } }
        .onChange(of: settings.integrateTrafficIntoRoute) { if !navigation.visible { routes.refreshTraffic(settings: settings) } }
        .onChange(of: routes.selectedTrafficSnapshot) { recordPlannerTraffic() }
        .onChange(of: settings.appleNativeTrafficFallback) { recordPlannerTraffic() }
        .task(id: routes.trafficExpiry) {
            guard let expiry = routes.trafficExpiry else { return }
            let remaining = expiry.timeIntervalSinceNow
            guard remaining.isFinite else { return }
            let clamped = min(86_400, max(0, remaining))
            do { try await Task.sleep(for: .seconds(clamped)) } catch { return }
            guard !Task.isCancelled else { return }
            routes.expireTraffic()
            recordPlannerTraffic()
        }
        .onChange(of: scenePhase) { _, value in
            navigation.setForeground(value != .background)
            location.setHeadingActive(!navigation.visible && value == .active)
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            navigation.handleMemoryPressure()
        }
        .onChange(of: connectivity.isOffline) { _, offline in
            if !offline { navigation.connectivityChanged() }
        }
        .onChange(of: navigation.visible, initial: true) { _, active in
            location.setHeadingActive(!active && scenePhase == .active)
            if active {
                routes.pauseTraffic()
            } else if routes.isOpen {
                routes.refreshTraffic(settings: settings)
            }
        }
        .onDisappear {
            detail.cancel()
            selectionCoordinator.cancel()
            search.cancelActiveWork()
        }
    }

    private func handleSearchProviderChange() {
        searchActionGeneration += 1
        selectionCoordinator.cancel()
        search.providerPreferenceChanged()
        routes.search.providerPreferenceChanged()
    }

    private var explorerTrafficSummary: String? {
        if let availability = routes.trafficAvailability(settings: settings) {
            return availability.title
        }
        if settings.traffic {
            return String(localized: "Apple Maps surrounding traffic enabled")
        }
        return nil
    }

    private func zoomInForRadar() {
        let current = map.region
        let zoomed = MKCoordinateRegion(
            center: current.center,
            span: MKCoordinateSpan(
                latitudeDelta: min(current.span.latitudeDelta * 0.45, 0.16),
                longitudeDelta: min(current.span.longitudeDelta * 0.45, 0.22)
            )
        )
        map.restoreViewport(zoomed)
    }

    private func recordPlannerTraffic() {
        guard !navigation.visible, settings.integrateTrafficIntoRoute else { return }
        navigation.log.recordTraffic(routes.selectedTrafficSnapshot,
                                     showsAppleFallback: routes.trafficState(settings: settings) == .appleCorridorFallback)
    }

    private var mapContentWithRadar: RouteMapContent {
        var content = routes.mapContent(settings: settings)
        if navigation.settings.road.radarMapEnabled {
            content = RadarMapComposer.appending(radar.visibleMarkers, to: content)
        }
        if settings.transitLayer {
            content = RadarMapComposer.appending(stops: transit.visibleStops, to: content)
        }
        return content
    }

    private var explorer: some View {
        GeometryReader { geometry in
            let safeBottom = geometry.safeAreaInsets.bottom
            let effectiveBottomInset: CGFloat = usesTopAnchoredLightSearch ? 24 : max(0, bottomPanelHeight - safeBottom)
            let effectiveTopInset: CGFloat = {
                if usesTopAnchoredLightSearch {
                    return min(geometry.size.height * 0.68, max(200, topLightSearchPanelHeight + 168))
                }
                if showsRouteTopEndpointsBar { return 146 }
                if showsSearchCategoryStrip { return 164 }
                return 112
            }()

            ZStack(alignment: .bottom) {
                MapCanvas(engine: map, settings: settings, locationEngine: location, showLocation: location.access == .allowed,
                          planningRoute: routes.isOpen, selectingRoutePoint: routes.isPickingOnMap,
                          routeContent: mapContentWithRadar, routeCamera: routes.isOpen ? routes.session.camera : nil,
                          searchCameraDecision: routes.isOpen ? nil : searchCameraDecision,
                          awaitingRoutingFix: routes.isOpen && routes.session.state == .waitingForLocation,
                          searchPlaces: searchPlaces, searchBatchID: search.batch?.id,
                          suppressSearchReveal: movedWhileSearching,
                          suppressesBasemapPOIs: !routes.isOpen && presentation.showsSearchMarkers
                              && !search.places.isEmpty,
                          onSearchPlace: selectSearchPlace,
                          onClusterSelect: { places in
                              clusterPlaces = places
                              resize(.middle)
                          },
                          onSearchMarkerCount: { count in
                              search.updateVisibleMarkerCount(count)
                              navigation.log.recordRuntimeMetrics(
                                  annotationCount: count,
                                  searchCacheEntries: search.diagnostics.cacheEntryCount
                              )
                          },
                          savedPins: library.mapVisiblePins, savedCollections: library.collections,
                          onSavedPin: openSavedPin,
                          pickingMeasurement: presentation.context == .measurement,
                          onRoutingFix: routes.session.locationBecameAvailable,
                          onDrop: handleMapDrop, onFeature: openFeature,
                          onRouteTap: { id in
                              feedback()
                              withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                  routes.selectAlternative(id)
                              }
                          },
                          onRoutePlaceTap: focusRoutePlace,
                          onRadarMarker: { sheets.present(.radarDetail($0)) },
                          onTransitStop: { sheets.present(.transitDetail($0)) },
                          onManualMapMove: mapWillMoveManually, onViewportSettled: mapViewportSettled,
                          topOverlayInset: effectiveTopInset,
                          bottomOverlayInset: effectiveBottomInset,
                          activeProvider: routes.session.selected?.providerMetadata.provider,
                          routeTrafficState: routes.trafficState(settings: settings),
                          routeTrafficSource: routes.activeTrafficSource,
                          cameraAuthority: cameraCoordinator,
                          onRenderDiagnostics: { navigation.log.recordRenderDiagnostics($0) })
                    .ignoresSafeArea()
                    .overlay {
                        if routes.isPickingOnMap {
                            Image(systemName: "plus.circle.fill")
                                .font(.title)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, NovaPalette.accent)
                                .shadow(color: .black.opacity(0.25), radius: 6, y: 2)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }

                // Soft ambient aurora veil confined to top ~20% of screen
                VStack(spacing: 0) {
                    NovaAuroraTopVeil(height: min(190, geometry.size.height * 0.22))
                    Spacer(minLength: 0)
                }
                .allowsHitTesting(false)

                // Main vertical chrome overlay
                VStack(spacing: 0) {
                    // 1. Top Brand & Primary Input Chrome
                    topChrome(availableHeight: geometry.size.height, availableWidth: geometry.size.width)

                    if searchFocused {
                        // Active search editing surface sits flush above the keyboard with zero gap
                        activeSearchEditingSurface(availableHeight: geometry.size.height)
                    } else if usesTopAnchoredLightSearch {
                        // Reference 10: Light Search Results card top-anchored below categories, live map visible below
                        lightSearchTopAnchoredArea(availableHeight: geometry.size.height, availableWidth: geometry.size.width)
                    } else {
                        // 2. Exposed Map Area (status pills + right-edge floating controls + mode pills)
                        exposedMapMiddleArea(availableHeight: geometry.size.height)

                        // 3. Bottom Draggable Sheet
                        panelContent(availableHeight: geometry.size.height, availableWidth: geometry.size.width)
                    }
                }

                // Bottom Sliding Map Layers Sheet (Krok 5)
                if showLayersOverlay {
                    Color.black.opacity(0.32)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                showLayersOverlay = false
                            }
                        }
                        .transition(.opacity)
                        .zIndex(4)

                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        FloatingLayersPanel(settings: settings, navigation: navigation.settings,
                                            radar: radar,
                                            transit: transit,
                                            trafficSummary: explorerTrafficSummary,
                                            isPitched: map.isPitched,
                                            onTogglePitch: { feedback(); map.togglePitch() },
                                            onZoomInForRadar: zoomInForRadar,
                                            onRefreshRadar: { radar.refresh() },
                                            onRefreshTransit: { transit.refresh() }) {
                            withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                showLayersOverlay = false
                            }
                        }
                        .ignoresSafeArea(.container, edges: .bottom)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(5)
                }
            }
            .frame(width: geometry.size.width, height: geometry.size.height, alignment: .bottom)
        }
        .tint(NovaPalette.accent)
        .onChange(of: location.access) { _, access in
            if access == .allowed {
                if let requestedTracking { map.tracking = requestedTracking }
                requestedTracking = nil
            } else if access != .notRequested {
                map.tracking = .off
                map.hasLocation = false
                map.locationFailed = false
                map.latestFix = nil
                if requestedTracking != nil { showLocationHelp = true }
                requestedTracking = nil
            }
        }
        .onChange(of: routes.target) { _, target in
            if routes.isOpen { resize(target == nil ? .middle : routes.isPickingOnMap ? .compact : .expanded) }
        }
        .onChange(of: routes.session.selected?.id) { _, _ in routes.routeChanged() }
        .onChange(of: routes.isOpen) { _, isOpen in
            if isOpen {
                cameraCoordinator.claim(.routePlanning, reason: "routePlannerOpen")
            } else {
                cameraCoordinator.reset(to: map.selection == nil ? .browse : .selectedPlace,
                                        reason: "routePlannerClosed")
                if presentation.context == .place, map.selection != nil {
                    map.resumeFocusingSelection()
                } else if presentation.context == .search {
                    if let viewport = routePlannerReturnViewport {
                        map.restoreViewport(viewport)
                    }
                    resize(search.batch == nil ? .expanded : .middle)
                }
                routePlannerReturnViewport = nil
            }
            recordCameraDiagnostics()
        }
        .onChange(of: cameraCoordinator.lastReason) { _, _ in recordCameraDiagnostics() }
        .onChange(of: cameraCoordinator.lastRenderedSpanMeters) { _, _ in recordCameraDiagnostics() }
        .onChange(of: routes.session.camera?.id) { _, command in
            guard command != nil else { return }
            Task { @MainActor in map.tracking = .off }
        }
        .onChange(of: search.batch?.id) { _, _ in
            guard let batch = search.batch, presentation.context == .search, !routes.isOpen else { return }
            offersAreaSearch = false
            clusterPlaces = nil
            navigation.log.recordRuntimeMetrics(searchCacheEntries: search.diagnostics.cacheEntryCount)
            if batch.inVisibleAreaSearch || movedWhileSearching {
                searchAnchor = map.region
                searchCameraDecision = nil
                resize(.middle)
                return
            }
            if let decision = batch.cameraDecision, decision.autoSelectSingleResult,
               let single = batch.places.first {
                selectSearchPlace(single)
            } else if !batch.places.isEmpty {
                // The panel stays on the compact result summary so the map keeps the results
                // in view and the full list is one tap away.
                showSearchResultsOnMap(compact: true)
            } else {
                resize(.middle)
            }
        }
        .onChange(of: panel) { _, _ in
            guard freePanelPosition == nil else { return }
            if routes.isOpen {
                if routes.session.fitsOverview && routes.target == nil {
                    routes.session.showOverview()
                }
                return
            }
            if presentation.context == .place || presentation.context == .measurement {
                map.reframeSelection()
            }
        }
        .sheet(item: Binding(
            get: { sheets.modal },
            set: { newValue in
                if newValue == nil { sheets.dismiss() }
            }
        ), onDismiss: finishSheet) { modal in
            switch modal {
            case let .sheet(sheet):
                switch sheet {
                case .settings:
                    SettingsView(settings: settings, library: library, routes: routes.session.library,
                                 navigation: navigation.settings, road: navigation.road,
                                 radar: radar,
                                 session: navigation, log: navigation.log,
                                 search: search, onSimulation: prepareSimulation,
                                 onSelectTab: handleAppTabSelection)
                case .layers:
                    LayersView(settings: settings, navigation: navigation.settings)
                case .savedPlaces:
                    LibraryExperience(
                        library: library,
                        routeLibrary: routes.session.library,
                        transitFavorites: favoriteTransitStops,
                        onSelectPin: { pin in
                            sheets.dismiss()
                            openSavedPin(pin)
                        },
                        onNavigatePin: { pin in
                            sheets.dismiss()
                            navigateToSavedPin(pin)
                        },
                        onSelectRecentPlace: { entry in
                            sheets.dismiss()
                            openRecentPlace(entry)
                        },
                        onSelectHistoryQuery: { query in
                            sheets.dismiss()
                            submit(query, entryPoint: .searchHistory)
                        },
                        onSelectTransitStop: { stop in
                            sheets.present(.transitDetail(stop))
                        },
                        onOpenRouteRecord: { record in
                            sheets.dismiss()
                            openRoutePlanner()
                            routes.openRecord(record)
                        },
                        onSelectTab: handleAppTabSelection
                    )
                    .presentationBackground(NovaPalette.cardSolid)
                }
            case let .radarDetail(marker):
                NavigationStack {
                    RadarCameraDetailView(marker: marker)
                }
                .presentationDetents([.medium, .large])
                .presentationBackground(NovaPalette.cardSolid)
            case .radarSettings:
                NavigationStack {
                    RadarSettingsView(settings: navigation.settings, road: navigation.road,
                                      radar: radar, session: navigation, units: settings.units)
                }
                .presentationBackground(NovaPalette.cardSolid)
            case let .transitDetail(stop):
                NavigationStack {
                    TransitStopDetailView(stop: stop, service: transitService, favorites: favoriteTransitStops,
                                          onDirections: { selected in
                                              sheets.dismiss()
                                              openRoutePlanner(destination: .coordinate(selected.point, title: selected.name))
                                          })
                }
                .presentationDetents([.medium, .large])
                .presentationBackground(NovaPalette.cardSolid)
            case .recovery:
                NavigationRecoveryView(
                    recovery: navigation.recovery,
                    note: navigation.recoveryNote,
                    onContinue: {
                        sheets.dismiss()
                        prepareNavigation()
                        navigation.restore()
                    },
                    onDiscard: {
                        sheets.dismiss()
                        navigation.dismissRecovery()
                    }
                )
                .presentationBackground(NovaPalette.cardSolid)
            }
        }
        .sheet(isPresented: $showSearchFiltersSheet) {
            searchFiltersSheet
        }
        .alert("Location access", isPresented: $showLocationHelp) {
            if location.access == .denied, let url = URL(string: UIApplication.openSettingsURLString) {
                Button("Open Settings") { UIApplication.shared.open(url) }
            }
            Button("Done", role: .cancel) {}
        } message: {
            Text(LocalizedStringKey(location.access == .restricted
                 ? "Location access is restricted on this device."
                 : "Allow location access in Settings to use your current position."))
        }
    }

    private func handleAppTabSelection(_ tab: NovaAppTab) {
        feedback()
        switch tab {
        case .map:
            sheets.dismiss()
        case .search:
            sheets.dismiss()
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(150))
                searchFocused = true
            }
        case .saved:
            sheets.present(.savedPlaces)
        case .settings:
            sheets.present(.settings)
        }
    }

    // MARK: - Top Brand, Search Bar, Route Endpoints & Category Strip

    private func topChrome(availableHeight: CGFloat, availableWidth: CGFloat) -> some View {
        let isCompactHeight = availableHeight < 460
        return VStack(spacing: isCompactHeight ? 6 : 8) {
            NovaBrandHeader(compact: isCompactHeight) {
                if !routes.isOpen && presentation.context == .browse && !searchFocused {
                    homeOverflowMenu
                }
            }
            .padding(.horizontal, NovaLayout.gutter)
            .padding(.top, isCompactHeight ? 4 : 6)

            if showsRouteTopEndpointsBar {
                routeTopEndpointsBar
                    .padding(.horizontal, NovaLayout.gutter)
            } else if !routes.isOpen && presentation.context != .measurement {
                if presentation.context != .place || presentation.placeReturn == .search {
                    topSearchPill
                        .padding(.horizontal, NovaLayout.gutter)
                }
            }

            if showsSearchCategoryStrip {
                if colorScheme == .light && presentation.context == .search {
                    lightCategoryTileStrip
                } else {
                    darkCategoryCapsuleStrip
                }
            }
        }
    }

    private var homeOverflowMenu: some View {
        Menu {
            Button {
                feedback()
                searchFocused = false
                showLayersOverlay = false
                sheets.present(.settings)
            } label: {
                Label("Settings", systemImage: "gearshape")
            }
            .accessibilityIdentifier("openSettings")

            Button {
                feedback()
                #if DEBUG
                if DebugRoadFixture.freeDrive {
                    beginRoadStart(.freeDrive)
                    return
                }
                #endif
                startWithRoadSetup(.freeDrive)
            } label: {
                Label("Free Drive", systemImage: "steeringwheel")
            }
            .accessibilityIdentifier("openFreeDrive")

            Button {
                feedback()
                sheets.present(.savedPlaces)
            } label: {
                Label("Saved places", systemImage: "bookmark")
            }
            .accessibilityIdentifier("menuSavedPlaces")

            if navigation.recovery != nil {
                Button {
                    feedback()
                    sheets.present(.recovery)
                } label: {
                    Label("Restore navigation", systemImage: "clock.arrow.circlepath")
                }
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.body.weight(.semibold))
                .foregroundStyle(NovaPalette.textPrimary)
                .frame(width: 44, height: 44)
                .background(
                    colorScheme == .dark ? NovaPalette.panel.opacity(0.82) : Color.white.opacity(0.86),
                    in: Circle()
                )
                .overlay(
                    Circle().strokeBorder(
                        colorScheme == .dark ? NovaPalette.cyanEdge.opacity(0.32) : NovaPalette.cardBorder,
                        lineWidth: 0.85
                    )
                )
        }
        .accessibilityLabel("More")
        .accessibilityIdentifier("openHomeMenu")
    }

    /// Top Search Capsule: clean white/navy pill on Home (Ref 01), vibrant blue-violet gradient in active search / results / detail (Refs 05, 06, 10).
    private var topSearchPill: some View {
        let isActiveSearchChrome = searchFocused || presentation.context == .search || (presentation.context == .place && presentation.placeReturn == .search)
        return HStack(spacing: 8) {
            if presentation.context == .search || searchFocused {
                Button(action: cancelSearch) {
                    Image(systemName: "chevron.backward")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .novaGlassCircle(size: 44)
                }
                .buttonStyle(NovaPressButtonStyle())
                .accessibilityLabel("Close search")
                .accessibilityIdentifier("cancelPlaceSearch")
            }

            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(isActiveSearchChrome ? Color.white : NovaPalette.textSecondary)
                    .accessibilityHidden(true)

                TextField(
                    "",
                    text: Binding(
                        get: { search.query },
                        set: { search.userEditedQuery($0, region: map.region) }
                    ),
                    prompt: Text("Search")
                        .foregroundStyle(isActiveSearchChrome ? Color.white.opacity(0.84) : NovaPalette.textSecondary)
                )
                .font(.body.weight(isActiveSearchChrome ? .semibold : .medium))
                .foregroundStyle(isActiveSearchChrome ? Color.white : NovaPalette.textPrimary)
                .tint(isActiveSearchChrome ? Color.white : NovaPalette.accent)
                .submitLabel(.search)
                .focused($searchFocused)
                .onSubmit { submit(search.query) }
                .onChange(of: searchFocused) { _, focused in
                    if focused {
                        showLayersOverlay = false
                        detail.cancel()
                        map.clearSelection()
                        offersAreaSearch = false
                        searchCameraDecision = nil
                        clusterPlaces = nil
                        transition { $0.beginSearch() }
                    }
                }
                .accessibilityIdentifier("placeSearch")

                if !search.query.isEmpty {
                    Button {
                        searchActionGeneration += 1
                        selectionCoordinator.cancel()
                        activeSearchCategory = nil
                        search.clear()
                        searchFocused = true
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(isActiveSearchChrome ? Color.white : NovaPalette.textSecondary)
                            .frame(width: 28, height: 28)
                            .background(
                                isActiveSearchChrome ? Color.white.opacity(0.22) : NovaPalette.inset,
                                in: Circle()
                            )
                            .frame(minWidth: 44, minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                    .accessibilityIdentifier("clearPlaceSearch")
                }
            }
            .padding(.leading, 16)
            .padding(.trailing, search.query.isEmpty ? 16 : 6)
            .frame(minHeight: 52)
            .background {
                if isActiveSearchChrome {
                    Capsule().fill(NovaPalette.primaryFillGradient(for: colorScheme))
                } else {
                    Capsule().fill(colorScheme == .dark ? NovaPalette.panel.opacity(0.94) : Color.white.opacity(0.98))
                }
            }
            .overlay {
                if isActiveSearchChrome && colorScheme == .dark {
                    Capsule().strokeBorder(NovaPalette.cyanEdge.opacity(0.70), lineWidth: 1.25)
                } else if !isActiveSearchChrome {
                    Capsule().strokeBorder(
                        colorScheme == .dark ? NovaPalette.cyanEdge.opacity(0.35) : NovaPalette.cardBorder,
                        lineWidth: 1
                    )
                }
            }
            .shadow(color: .black.opacity(colorScheme == .dark ? 0.36 : 0.10), radius: 12, y: 4)
        }
    }

    /// Reference 02: Floating Origin & Destination Card with circular Back on left and Swap inside right.
    private var routeTopEndpointsBar: some View {
        let startRaw = routes.session.draft.start?.title ?? ""
        let destRaw = routes.session.draft.destination?.title ?? ""
        let startText = startRaw.isEmpty ? String(localized: "From") : startRaw
        let destinationText = destRaw.isEmpty ? String(localized: "To") : destRaw

        return HStack(spacing: 8) {
            Button {
                feedback()
                routes.close()
                restoreExplorerPanel()
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .novaGlassCircle(size: 44)
            }
            .buttonStyle(NovaPressButtonStyle())
            .accessibilityLabel("Close route planner")
            .accessibilityIdentifier("closeRoutePlanner")

            HStack(spacing: 6) {
                VStack(spacing: 0) {
                    Button {
                        feedback()
                        routes.edit(.start)
                    } label: {
                        HStack(spacing: 10) {
                            ZStack {
                                Circle()
                                    .fill(NovaPalette.accent.opacity(0.22))
                                    .frame(width: 20, height: 20)
                                Circle()
                                    .fill(NovaPalette.accent)
                                    .frame(width: 10, height: 10)
                            }
                            .accessibilityHidden(true)

                            Text(startText)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(startRaw.isEmpty ? NovaPalette.textSecondary : NovaPalette.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(String(localized: "From")): \(startText)")
                    .accessibilityIdentifier("routeStart")

                    Divider()
                        .overlay(NovaPalette.cardBorder)
                        .padding(.leading, 40)

                    Button {
                        feedback()
                        routes.edit(.destination)
                    } label: {
                        HStack(spacing: 10) {
                            Image(systemName: "mappin.circle.fill")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(NovaPalette.favoritePink)
                                .frame(width: 20, height: 20)
                                .accessibilityHidden(true)

                            Text(destinationText)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(destRaw.isEmpty ? NovaPalette.textSecondary : NovaPalette.textPrimary)
                                .lineLimit(1)
                            Spacer(minLength: 4)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 40)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(String(localized: "To")): \(destinationText)")
                    .accessibilityIdentifier("routeDestination")
                }

                Button {
                    feedback()
                    routes.session.reverseItinerary()
                    routes.session.start()
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(NovaPalette.inset, in: Circle())
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Swap origin and destination")
                .accessibilityIdentifier("routeSwapEndpoints")
            }
            .padding(.trailing, 4)
            .padding(.vertical, 2)
            .novaSurface(floatingControl: true, radius: 22)
        }
    }

    // MARK: - Search Category Strips (Dark Ref 05/06 Capsules vs Light Ref 10 Large Tiles)

    private var orderedDarkCategories: [PlaceCategory] {
        let preferred: [PlaceCategory] = [.restaurants, .cafes, .fuel, .parking, .shops, .hotels, .supermarkets, .pharmacies, .sights, .atms, .hospitals]
        return preferred
    }

    private var orderedLightCategories: [PlaceCategory] {
        let preferred: [PlaceCategory] = [.cafes, .restaurants, .shops, .fuel, .hotels, .parking, .supermarkets, .pharmacies, .sights, .atms]
        return preferred
    }

    private var darkCategoryCapsuleStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(orderedDarkCategories) { category in
                    let isSelected = activeSearchCategory == category
                    Button {
                        feedback()
                        searchCategory(category, entryPoint: .upperCategoryStrip)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: category.symbol)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(isSelected ? Color.white : NovaPalette.textPrimary)
                            Text(category.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(isSelected ? Color.white : NovaPalette.textPrimary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background {
                            if isSelected {
                                Capsule().fill(NovaPalette.primaryFillGradient(for: colorScheme))
                            } else {
                                Capsule().fill(colorScheme == .dark ? NovaPalette.card.opacity(0.94) : Color.white.opacity(0.94))
                            }
                        }
                        .overlay {
                            Capsule().strokeBorder(
                                isSelected ? NovaPalette.cyanEdge : NovaPalette.cardBorder,
                                lineWidth: isSelected ? 1.5 : 1
                            )
                        }
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(NovaPressButtonStyle())
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .accessibilityIdentifier("placeCategory.\(category.id)")
                }
            }
            .padding(.horizontal, NovaLayout.gutter)
        }
    }

    private var lightCategoryTileStrip: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                    ForEach(orderedLightCategories.prefix(6)) { category in
                        lightCategoryTile(category)
                    }
                }
                .padding(.horizontal, NovaLayout.gutter)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(orderedLightCategories) { category in
                            lightCategoryTile(category)
                        }
                    }
                    .padding(.horizontal, NovaLayout.gutter)
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func lightCategoryTile(_ category: PlaceCategory) -> some View {
        let isSelected = activeSearchCategory == category
        let tint = Color(uiColor: category.markerTint)
        return Button {
            feedback()
            searchCategory(category, entryPoint: .upperCategoryStrip)
        } label: {
            VStack(spacing: 5) {
                Image(systemName: category.symbol)
                    .font(.body.weight(.bold))
                    .foregroundStyle(isSelected ? NovaPalette.accent : tint)
                    .frame(width: 28, height: 28)
                    .accessibilityHidden(true)
                Text(category.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isSelected ? NovaPalette.accent : NovaPalette.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.85)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .frame(minWidth: 68, maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : 76, minHeight: 68)
            .background(
                isSelected ? Color(red: 0.90, green: 0.94, blue: 1.00) : Color.white,
                in: RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(isSelected ? NovaPalette.accent : NovaPalette.cardBorder, lineWidth: isSelected ? 1.75 : 0.85)
            )
            .shadow(color: .black.opacity(0.07), radius: 6, y: 2)
        }
        .buttonStyle(NovaPressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("placeCategory.\(category.id)")
    }

    // MARK: - Active Search Editing Surface (Flush Above Keyboard)

    private func activeSearchEditingSurface(availableHeight: CGFloat) -> some View {
        ScrollView {
            SearchContents(search: search, library: library, map: map, units: settings.units,
                           offline: connectivity.isOffline,
                           clusterPlaces: clusterPlaces,
                           onClearCluster: { clusterPlaces = nil },
                           compactResults: false,
                           sortByDistance: searchSortByDistance,
                           openNowOnly: searchOpenNowOnly,
                           parkingFilter: searchParkingFilter,
                           onParkingFilterChange: { searchParkingFilter = $0 },
                           onOpenFilters: { showSearchFiltersSheet = true },
                           onExpandResults: { resize(.middle) },
                           onSubmit: { submit($0) },
                           onCategory: { searchCategory($0, entryPoint: .mainSearchPanel) },
                           onSuggestion: searchSuggestion, onResult: selectSearchPlace,
                           onDirections: { openRoutePlanner(destination: RouteWaypoint(place: $0)) },
                           onSavedPin: openSavedPin,
                           onDirectionsToSavedPin: navigateToSavedPin,
                           onRecentPlace: openRecentPlace,
                           onHistory: { submit($0, entryPoint: .searchHistory) },
                           onShowResults: { showSearchResultsOnMap(compact: true) },
                           onSearchWider: { searchWiderArea() },
                           onRetry: { repeatSearch(area: false) })
                .padding(.horizontal, NovaLayout.gutter)
                .padding(.top, 12)
                .padding(.bottom, 16)
        }
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("explorerPanelScroll")
        .frame(maxWidth: 620, maxHeight: .infinity, alignment: .top)
        .novaGlassSheet(topCornersOnly: true, radius: NovaLayout.panelRadius)
        .padding(.top, 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("explorerPanelViewport")
    }

    // MARK: - Light Search Results Layout (Reference 10: Top-Anchored Card + Live Map Below)

    private func lightSearchTopAnchoredArea(availableHeight: CGFloat, availableWidth: CGFloat) -> some View {
        let showCompactHistory = !library.history.isEmpty && availableHeight > 540
        let maxHistoryCount = availableHeight > 740 ? 3 : 1
        let maxTopHeight = max(160, min(availableHeight * 0.62, 520))
        let compactTopHeight = min(120, maxTopHeight)
        let middleTopHeight = min(maxTopHeight, max(compactTopHeight, min(availableHeight * 0.36, 315)))
        let topDetents: [CGFloat] = [
            compactTopHeight,
            middleTopHeight,
            maxTopHeight
        ]

        return VStack(spacing: 10) {
            if showCompactHistory {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 8) {
                        Image(systemName: "clock.fill")
                            .font(.subheadline)
                            .foregroundStyle(NovaPalette.accent)
                            .accessibilityHidden(true)
                        Text("Recent searches")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                        Spacer()
                        Button("See all") {
                            feedback()
                            sheets.present(.savedPlaces)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(NovaPalette.accent)
                        .buttonStyle(.plain)
                    }

                    ForEach(Array(library.history.prefix(maxHistoryCount)), id: \.self) { query in
                        Button {
                            submit(query, entryPoint: .searchHistory)
                        } label: {
                            HStack(spacing: 10) {
                                Image(systemName: "magnifyingglass")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(NovaPalette.textSecondary)
                                Text(query)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(NovaPalette.textPrimary)
                                    .lineLimit(1)
                                Spacer(minLength: 6)
                                Image(systemName: "arrow.up.left")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(NovaPalette.textSecondary)
                            }
                            .frame(minHeight: 34)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(NovaPalette.cardBorder, lineWidth: 0.85))
                .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
                .padding(.horizontal, NovaLayout.gutter)
            }

            // Top-anchored draggable results card with bottom handle (Reference 10)
            InteractivePanel(
                detents: topDetents,
                selection: panel.rawValue,
                freePosition: $freePanelPosition,
                allowsDrag: true,
                anchor: .top,
                scrollID: AnyHashable("light-search-results"),
                onSelection: { if let height = PanelHeight(rawValue: $0) { changePanelHeight(height) } },
                onDragCommit: { preset, position in commitPanelDrag(preset: preset, position: position) },
                onSettledHeight: { settled in
                    if abs(topLightSearchPanelHeight - settled) > 2 {
                        topLightSearchPanelHeight = settled
                    }
                }
            ) {
                PanelHandle(height: panel, onChange: changePanelHeight)
            } detail: {
                SearchContents(search: search, library: library, map: map, units: settings.units,
                               offline: connectivity.isOffline,
                               clusterPlaces: clusterPlaces,
                               onClearCluster: { clusterPlaces = nil },
                               compactResults: false,
                               sortByDistance: searchSortByDistance,
                               openNowOnly: searchOpenNowOnly,
                               parkingFilter: searchParkingFilter,
                               onParkingFilterChange: { searchParkingFilter = $0 },
                               onOpenFilters: { showSearchFiltersSheet = true },
                               onExpandResults: { resize(.middle) },
                               onSubmit: { submit($0) },
                               onCategory: { searchCategory($0, entryPoint: .mainSearchPanel) },
                               onSuggestion: searchSuggestion, onResult: selectSearchPlace,
                               onDirections: { openRoutePlanner(destination: RouteWaypoint(place: $0)) },
                               onSavedPin: openSavedPin,
                               onDirectionsToSavedPin: navigateToSavedPin,
                               onRecentPlace: openRecentPlace,
                               onHistory: { submit($0, entryPoint: .searchHistory) },
                               onShowResults: { showSearchResultsOnMap(compact: true) },
                               onSearchWider: { searchWiderArea() },
                               onRetry: { repeatSearch(area: false) })
                    .padding(.horizontal, 14)
                    .padding(.top, 12)
                    .padding(.bottom, 6)
            }
            .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).strokeBorder(NovaPalette.cardBorder, lineWidth: 0.85))
            .shadow(color: .black.opacity(0.11), radius: 14, y: 4)
            .padding(.horizontal, NovaLayout.gutter)

            Spacer(minLength: 0)

            // Live map controls over bottom exposed map
            HStack {
                if offersAreaSearch && search.canSearchArea {
                    areaSearchFloatingPill
                }
                Spacer()
                MapRightControlStack(
                    heading: map.heading,
                    orientation: settings.browseOrientation,
                    tracking: map.tracking,
                    waitingForLocation: map.tracking != .off && !map.hasLocation,
                    onNorth: handleCompassTap,
                    onLayers: toggleLayersOverlay,
                    onTracking: changeTracking
                )
            }
            .padding(.horizontal, NovaLayout.gutter)
            .padding(.bottom, 12)
        }
        .padding(.top, 8)
    }

    // MARK: - Exposed Map Area (Middle of Home / Route Preview / Dark Search / Place Detail)

    private func exposedMapMiddleArea(availableHeight: CGFloat) -> some View {
        VStack(spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    statusBanners
                    if navigation.settings.road.radarMapEnabled {
                        RadarLayerStatusPill(store: radar) { sheets.present(.radarSettings) }
                    }
                    if settings.transitLayer {
                        TransitLayerStatusPill(store: transit)
                    }
                    if let availability = routes.trafficAvailability(settings: settings) {
                        TrafficCoverageLabel(availability: availability)
                    }
                    if let attribution = routes.trafficAttribution(settings: settings) {
                        TrafficAttributionLabel(attribution: attribution)
                    }
                }
                .frame(maxWidth: 280, alignment: .leading)
                Spacer(minLength: 8)
            }
            .padding(.horizontal, NovaLayout.gutter)
            .padding(.top, 6)

            if offersAreaSearch && !routes.isOpen && presentation.context == .search && search.canSearchArea {
                areaSearchFloatingPill
            }

            Spacer(minLength: 0)

            // Right-edge floating map controls (Layers + My Location + contextual Compass)
            if !routes.isPickingOnMap {
                HStack {
                    Spacer()
                    MapRightControlStack(
                        heading: map.heading,
                        orientation: settings.browseOrientation,
                        tracking: map.tracking,
                        waitingForLocation: map.tracking != .off && !map.hasLocation,
                        onNorth: handleCompassTap,
                        onLayers: toggleLayersOverlay,
                        onTracking: changeTracking
                    )
                }
                .padding(.horizontal, NovaLayout.gutter)
                .padding(.bottom, showsTransportModeRow ? 10 : 12)
            }

            // 4-mode row directly above the bottom sheet (References 01 & 02)
            if showsTransportModeRow {
                TransportModePillRow(
                    selectedMode: routes.isOpen ? routes.session.draft.mode : homeSelectedMode
                ) { mode in
                    feedback()
                    if routes.isOpen {
                        routes.session.setMode(mode)
                    } else {
                        homeSelectedMode = mode
                        if let selection = map.selection {
                            openRoutePlanner(destination: RouteWaypoint(selection: selection), mode: mode)
                        } else {
                            openRoutePlanner(destination: nil, mode: mode)
                        }
                    }
                }
                .padding(.horizontal, NovaLayout.gutter)
                .padding(.bottom, 10)
            }
        }
    }

    private var areaSearchFloatingPill: some View {
        Button(action: searchVisibleArea) {
            Label("Search this area", systemImage: "viewfinder")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(NovaPalette.accent)
                .padding(.horizontal, 16)
                .frame(minHeight: 40)
                .novaGlassPill()
        }
        .buttonStyle(.plain)
        .disabled(connectivity.isOffline)
        .accessibilityIdentifier("mapAreaSearch")
        .transition(.scale(scale: 0.92).combined(with: .opacity))
    }

    private func toggleLayersOverlay() {
        feedback()
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.26)) {
            showLayersOverlay.toggle()
        }
    }

    private var statusBanners: some View {
        VStack(alignment: .leading, spacing: 6) {
            #if DEBUG
            if InterfaceFixtures.enabled {
                NovaNotice(title: "TEST FIXTURE", icon: "testtube.2", tone: .warning)
            }
            #endif
            if connectivity.isOffline {
                NovaNotice(title: "No internet connection", icon: "wifi.slash", tone: .warning)
            }
            if map.tracking != .off && !map.hasLocation {
                NovaNotice(title: map.locationFailed ? "Location unavailable" : "Finding your location",
                           icon: "location.slash", tone: map.locationFailed ? .warning : .information)
            }
            if !routes.isOpen, presentation.context == .browse, navigation.recovery != nil {
                Button {
                    sheets.present(.recovery)
                } label: {
                    NovaNotice(title: "Restore navigation", icon: "clock.arrow.circlepath")
                        .novaHitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("restoreNavigation")
                .contextMenu { Button("Discard saved trip", role: .destructive, action: navigation.dismissRecovery) }
            }
        }
    }

    // MARK: - Bottom Draggable Sheet

    private func panelContent(availableHeight: CGFloat, availableWidth: CGFloat) -> some View {
        // A focused search field shows the keyboard, so the panel has to stay above it.
        let isKeyboardEditing = routes.target != nil || searchFocused
        let isHome = !routes.isOpen && presentation.context == .browse
        let isPlace = !routes.isOpen && presentation.context == .place
        let isRoutePreview = routes.isOpen && routes.target == nil && routes.screen == .plan && routes.selectedPlace == nil && !routes.isPickingOnMap
        let compactPicking = routes.isPickingOnMap || (presentation.context == .measurement && !routes.isOpen)
        let showsHandle = !compactPicking
        let heights = PanelHeight.detents(
            in: availableHeight,
            editing: isKeyboardEditing,
            results: !routes.isOpen && presentation.context == .search,
            home: isHome,
            place: isPlace,
            routePreview: isRoutePreview
        )

        return InteractivePanel(
            detents: heights,
            selection: panel.rawValue,
            freePosition: $freePanelPosition,
            allowsDrag: showsHandle,
            anchor: .bottom,
            scrollID: routes.isPickingOnMap ? nil : routes.isOpen ? AnyHashable(routes.scrollSection) : AnyHashable(presentation.context),
            onSelection: { if let height = PanelHeight(rawValue: $0) { changePanelHeight(height) } },
            onDragCommit: { preset, position in commitPanelDrag(preset: preset, position: position) },
            onSettledHeight: {
                guard !isKeyboardEditing else { return }
                if abs(bottomPanelHeight - $0) > 2 { bottomPanelHeight = $0 }
            }
        ) {
            VStack(spacing: 0) {
                if showsHandle {
                    PanelHandle(height: panel, onChange: changePanelHeight)
                }

                if routes.isOpen && !showsRouteTopEndpointsBar {
                    routeHeader
                        .padding(.horizontal, NovaLayout.gutter)
                        .padding(.top, showsHandle ? 0 : 12)
                        .padding(.bottom, 8)
                } else if presentation.context == .measurement && !routes.isOpen {
                    measurementBar
                        .padding(.horizontal, NovaLayout.gutter)
                        .padding(.top, 12)
                        .padding(.bottom, 12)
                }

                if routes.isPickingOnMap {
                    panelBody.padding(.horizontal, NovaLayout.gutter).padding(.bottom, 10)
                } else if panel == .compact && isPlace && map.selection == nil {
                    detailStatus.padding(.horizontal, NovaLayout.gutter).padding(.bottom, 10)
                }
            }
        } detail: {
            if !routes.isPickingOnMap && !(presentation.context == .measurement && !routes.isOpen) {
                if panel == .compact && isHome {
                    compactHomeRow
                        .padding(.horizontal, NovaLayout.gutter)
                } else {
                    panelBody
                        .padding(.horizontal, NovaLayout.gutter)
                        .padding(.bottom, 18)
                }
            }
        }
        .frame(maxWidth: 620)
        .novaGlassSheet(topCornersOnly: true, radius: NovaLayout.panelRadius)
        .ignoresSafeArea(.container, edges: isKeyboardEditing ? [] : .bottom)
        .padding(.horizontal, availableWidth < 620 ? 0 : 12)
        .frame(maxWidth: .infinity)
    }

    private func changePanelHeight(_ height: PanelHeight) {
        feedback()
        if height == .compact { searchFocused = false }
        resize(height)
    }

    private func commitPanelDrag(preset: Int, position: CGFloat?) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            freePanelPosition = position
            if let height = PanelHeight(rawValue: preset) {
                if height == .compact && position == nil { searchFocused = false }
                presentation.height = height
            }
        }
    }

    private var measurementBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "ruler")
                .font(.body.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(NovaPalette.accentGradient, in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Measure distance").font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
                if let origin = map.measurementOrigin, let point = map.selection?.point, point != origin {
                    Text("Straight-line distance: \(settings.units.format(meters: origin.distance(to: point), locale: .current))")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(NovaPalette.accent)
                        .accessibilityIdentifier("measurementDistance")
                } else {
                    Text("Tap the map to choose a second point.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Button("Done") { stopMeasurement() }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(NovaPalette.actionForeground)
                .padding(.horizontal, 14)
                .frame(minHeight: 36)
                .background(NovaPalette.actionFill, in: Capsule())
                .accessibilityIdentifier("endMeasurement")
        }
    }

    @ViewBuilder
    private var panelBody: some View {
        if routes.isOpen {
            RoutePlannerPanel(flow: routes, map: map, favorites: library.pins, units: settings.units,
                              cachedTopology: navigation.settings.road.enabled ? navigation.road.cachedTopology : nil,
                              hideInlineModePicker: showsTransportModeRow,
                              requestLocation: requestRoutingLocation,
                              selectOnMap: {
                                  routes.session.manualMapMove()
                                  routes.startMapSelection()
                                  resize(.compact)
                              },
                              showMap: { resize(.compact) }, startNavigation: startGuidance)
        } else if presentation.context == .place, let selection = map.selection {
            PlaceDetailView(selection: selection, map: map, library: library, units: settings.units,
                            settings: settings, isOffline: connectivity.isOffline,
                            batchIndex: selectionCoordinator.activeBatchIndex,
                            batchCount: selectionCoordinator.activeBatch.count,
                            onStepResult: { delta in
                                if let next = selectionCoordinator.stepResult(delta: delta) {
                                    let needsCameraMove = !SearchSpatialAnalyzer.contains(next.point, in: map.region, marginFactor: 0.72)
                                    pick(MapSelection(point: next.point, item: next.item, searchResultID: next.id,
                                                      provider: next.provider, externalID: next.externalID),
                                         focus: needsCameraMove)
                                }
                            },
                            onRoute: { openRoutePlanner(destination: RouteWaypoint(selection: selection)) },
                            onMeasure: { beginMeasurement(at: selection.point) },
                            onClose: closePlace)
                .id(selection.id)
        } else if presentation.context == .place && (detail.status != .idle || selectionCoordinator.isResolving || selectionCoordinator.resolutionError != nil) {
            detailStatus
        } else if presentation.context == .browse {
            NovaHomeSheetContent(
                library: library,
                map: map,
                units: settings.units,
                onSeeAllFavorites: {
                    feedback()
                    sheets.present(.savedPlaces)
                },
                onOpenHistory: {
                    feedback()
                    sheets.present(.savedPlaces)
                },
                onSelectPin: openSavedPin,
                onSelectRecentPlace: openRecentPlace,
                onSelectHistoryQuery: { submit($0, entryPoint: .searchHistory) },
                onSearchThisArea: {
                    feedback()
                    if search.canSearchArea {
                        searchVisibleArea()
                    } else {
                        search.inVisibleRegion = true
                        searchFocused = true
                    }
                },
                onStartSearch: {
                    feedback()
                    searchFocused = true
                }
            )
        } else {
            SearchContents(search: search, library: library, map: map, units: settings.units,
                           offline: connectivity.isOffline,
                           clusterPlaces: clusterPlaces,
                           onClearCluster: { clusterPlaces = nil },
                           compactResults: presentation.context == .search && panel == .compact,
                           sortByDistance: searchSortByDistance,
                           openNowOnly: searchOpenNowOnly,
                           parkingFilter: searchParkingFilter,
                           onParkingFilterChange: { searchParkingFilter = $0 },
                           onOpenFilters: { showSearchFiltersSheet = true },
                           onExpandResults: { resize(.middle) },
                           onSubmit: { submit($0) },
                           onCategory: { searchCategory($0, entryPoint: .mainSearchPanel) },
                           onSuggestion: searchSuggestion, onResult: selectSearchPlace,
                           onDirections: { openRoutePlanner(destination: RouteWaypoint(place: $0)) },
                           onSavedPin: openSavedPin,
                           onDirectionsToSavedPin: navigateToSavedPin,
                           onRecentPlace: openRecentPlace,
                           onHistory: { submit($0, entryPoint: .searchHistory) },
                           onShowResults: { showSearchResultsOnMap(compact: true) },
                           onSearchWider: { searchWiderArea() },
                           onRetry: { repeatSearch(area: false) })
        }
    }

    private var searchFiltersSheet: some View {
        NavigationStack {
            List {
                Toggle("Sort by distance", isOn: $searchSortByDistance)
                Toggle("Search in visible area", isOn: Binding(
                    get: { search.inVisibleRegion },
                    set: { search.inVisibleRegion = $0 }
                ))
            }
            .navigationTitle("Filters")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { showSearchFiltersSheet = false }
                }
            }
        }
        .presentationDetents([.medium])
        .presentationBackground(NovaPalette.cardSolid)
    }

    private var routeHeader: some View {
        let isChild = routes.target != nil || routes.screen != .plan || routes.selectedPlace != nil
        return HStack(spacing: 10) {
            if isChild {
                Button {
                    feedback()
                    if routes.target != nil { routes.finishEditing() }
                    else { routes.clearPlace(); routes.screen = .plan }
                } label: {
                    Image(systemName: "chevron.left")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .frame(width: 44, height: 44)
                        .background(NovaPalette.card, in: Circle())
                        .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 0.75))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to route")
                .accessibilityIdentifier("routeBack")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(routeHeaderTitle)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if !isChild, panel == .compact, let route = routes.session.selected {
                    Text("\(RouteText.duration(route.duration, locale: .current)) · \(settings.units.navigationDistance(meters: route.distance, locale: .current))")
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(NovaPalette.accent)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                feedback()
                routes.close()
                restoreExplorerPanel()
            } label: {
                Image(systemName: "xmark")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(NovaPalette.card, in: Circle())
                    .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 0.75))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close route planner")
            .accessibilityIdentifier("closeRoutePlanner")
        }
    }

    private var routeHeaderTitle: LocalizedStringKey {
        if routes.isPickingOnMap { return "Choose on map" }
        if let target = routes.target {
            switch target {
            case .start: return "Choose start"
            case .destination: return "Choose destination"
            case .stop, .newStop: return "Choose stop"
            }
        }
        if routes.selectedPlace != nil { return "Place along route" }
        switch routes.screen {
        case .plan: return !routes.showsDraft && routes.session.selected != nil ? "Route to destination" : "Directions"
        case .steps: return "Maneuvers"
        case .library: return "Route library"
        }
    }

    /// True while a freshly opened planner has not produced a result yet.
    private var routePlannerIsWorking: Bool {
        switch routes.session.state {
        case .editing, .loading, .waitingForLocation: true
        default: false
        }
    }

    private func recordCameraDiagnostics() {
        navigation.log.recordCamera(
            authority: cameraCoordinator.authority.title,
            reason: cameraCoordinator.lastReason,
            requestedSpanMeters: cameraCoordinator.lastRequestedSpanMeters,
            renderedSpanMeters: cameraCoordinator.lastRenderedSpanMeters
        )
    }

    private func openRoutePlanner(destination: RouteWaypoint? = nil, mode: RouteMode? = nil) {
        if routes.isOpen, routePlannerIsWorking,
           Date().timeIntervalSince(routePlannerOpenedAt) < 1.5 {
            return
        }
        routePlannerOpenedAt = Date()
        if presentation.context == .search, !routes.isOpen {
            routePlannerReturnViewport = map.region
        }
        CrashBreadcrumbs.mark("route.planner.open.begin")
        cameraCoordinator.claim(.routePlanning, reason: "routePlannerOpen")
        if presentation.context == .measurement { stopMeasurement() }
        showLayersOverlay = false
        detail.cancel()
        searchFocused = false
        searchCameraDecision = nil
        clusterPlaces = nil
        map.tracking = .off
        map.stopFocusingSelection()
        routes.session.currentPosition = { [weak map, weak location] in
            #if DEBUG
            if InterfaceFixtures.enabled { return GeoPoint(coordinate: InterfaceFixtures.region.center) }
            #endif
            guard location?.access == .allowed else { return nil }
            return map?.routingLocation()
        }
        routes.session.isOffline = { [weak connectivity] in connectivity?.isOffline ?? false }
        routes.open(destination: destination)
        if let mode {
            homeSelectedMode = mode
            routes.session.setMode(mode)
        }
        resize(.middle)
        if destination != nil {
            if !usesFixtureLocation { requestRoutingLocation() }
            routes.session.start()
        }
        CrashBreadcrumbs.mark("route.planner.open.end")
    }

    private func prepareSimulation(_ mode: RouteMode) {
        #if DEBUG
        pendingSimulation = mode
        sheets.dismiss()
        #endif
    }

    private func finishSheet() {
        #if DEBUG
        guard let mode = pendingSimulation else { return }
        pendingSimulation = nil
        prepareNavigation()
        navigation.beginSimulation(NavigationSimulation.fixture(mode: mode))
        #endif
    }

    private func prepareNavigation() {
        if presentation.context == .measurement { stopMeasurement() }
        showLayersOverlay = false
        searchFocused = false
        searchCameraDecision = nil
        offersAreaSearch = false
        clusterPlaces = nil
        detail.cancel()
        routes.along.reset()
        map.tracking = .off
        navigation.offline = { [weak connectivity] in connectivity?.isOffline ?? false }
        navigation.setForeground(scenePhase == .active)
    }

    private func startGuidance() {
        let session = routes.session
        guard case let .ready(plan) = session.state, let alternative = plan.selected else { return }
        let draft = session.draft
        session.discardRecoverableDraft()
        NovaHaptics.impact(.medium, enabled: settings.haptics)
        let route = NavigationRoute(alternative: alternative, waypoints: plan.waypoints,
                                    mode: draft.mode, preferences: draft.preferences,
                                    calculatedAt: plan.calculatedAt, schedule: draft.schedule)
        #if DEBUG
        if InterfaceFixtures.enabled {
            prepareNavigation()
            navigation.beginSimulation(route)
            return
        }
        #endif
        if draft.mode == .driving {
            startWithRoadSetup(.guided(route))
        } else {
            beginRoadStart(.guided(route))
        }
    }

    private func startWithRoadSetup(_ start: RoadStart) {
        guard navigation.settings.needsRoadSetup else {
            beginRoadStart(start)
            return
        }
        pendingRoadStart = start
        showRoadSetup = true
    }

    private func finishRoadSetup(enable: Bool) {
        guard let start = pendingRoadStart else { return }
        pendingRoadStart = nil
        navigation.settings.completeRoadSetup(enable: enable)
        beginRoadStart(start)
    }

    private func beginRoadStart(_ start: RoadStart) {
        prepareNavigation()
        switch start {
        case .guided(let route): navigation.begin(route)
        case .freeDrive: navigation.beginFreeDrive()
        }
    }

    private func requestRoutingLocation() {
        switch location.access {
        case .notRequested: location.request()
        case .restricted, .denied: showLocationHelp = true
        case .allowed: break
        }
    }

    private func handleMapDrop(_ point: GeoPoint) {
        if routes.isOpen {
            if routes.isPickingOnMap { routes.pick(point) }
        } else {
            pick(MapSelection(point: point), focus: false)
        }
    }

    private func focusRoutePlace(_ id: UUID) {
        routes.focusPlace(id)
        resize(.middle)
    }

    /// Collapsed Home position. One short contextual row keeps the panel useful while the map
    /// stays the dominant surface. It replaces the full Home sheet in the compact position so
    /// the user never sees a clipped fragment of the expanded content.
    private var compactHomeRow: some View {
        HStack(spacing: 10) {
            Button {
                feedback()
                searchFocused = true
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(NovaPalette.textSecondary)
                        .accessibilityHidden(true)
                    Text("Search for a place")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("compactHomeSearch")

            Button("Favorites", systemImage: "heart") {
                feedback()
                sheets.present(.savedPlaces)
            }
            .labelStyle(.iconOnly)
            .font(.footnote.weight(.semibold))
            .foregroundStyle(NovaPalette.accent)
            .frame(width: 30, height: 30)
            .background(NovaPalette.inset, in: Circle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("openSavedPlaces")
        }
        .frame(minHeight: 28, maxHeight: 32)
    }

    @ViewBuilder
    private var detailStatus: some View {
        if detail.status == .loading || selectionCoordinator.isResolving {
            ProgressView("Loading place details").frame(maxWidth: .infinity, alignment: .leading)
        } else if detail.status == .unavailable || selectionCoordinator.resolutionError != nil {
            HStack {
                Label(selectionCoordinator.resolutionError ?? String(localized: "Place details are unavailable"),
                      systemImage: "mappin.slash")
                Spacer()
                Button("Dismiss", systemImage: "xmark", action: closePlace).labelStyle(.iconOnly)
            }
            .font(.subheadline)
            .frame(minHeight: 44)
        }
    }

    private func resize(_ height: PanelHeight) {
        guard panel != height || freePanelPosition != nil else { return }
        transition { $0.height = height }
    }

    private func transition(_ change: (inout ExplorerPresentation) -> Void) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) {
            freePanelPosition = nil
            change(&presentation)
        }
        let stateName = String(describing: presentation.context)
        navigation.log.recordScreenTransition(
            screen: stateName,
            subsystem: routes.isOpen ? "routing" : "explorer",
            event: "contextChanged"
        )
    }

    private func restoreExplorerPanel() {
        switch presentation.context {
        case .browse, .measurement: resize(.compact)
        case .place: resize(.middle)
        case .search: resize(search.batch == nil ? .expanded : .middle)
        }
    }

    private func cancelSearch() {
        searchActionGeneration += 1
        searchFocused = false
        activeSearchCategory = nil
        selectionCoordinator.cancel()
        selectionCoordinator.clearBatch()
        detail.cancel()
        search.clear()
        searchCameraDecision = nil
        clusterPlaces = nil
        searchAnchor = nil
        returnSearchViewport = nil
        routePlannerReturnViewport = nil
        offersAreaSearch = false
        map.clearSelection()
        transition { $0.cancelSearch() }
    }

    private func closePlace() {
        detail.cancel()
        selectionCoordinator.cancel()
        map.clearSelection()
        transition { $0.closePlace() }
        if presentation.context == .search, let previous = returnSearchViewport {
            map.restoreViewport(previous)
        }
        returnSearchViewport = nil
    }

    private func beginMeasurement(at point: GeoPoint) {
        map.measurementOrigin = point
        searchCameraDecision = nil
        transition { $0.startMeasurement() }
    }

    private func stopMeasurement() {
        map.measurementOrigin = nil
        transition { $0.endMeasurement(keepPlace: map.selection != nil) }
    }

    private func feedback() {
        NovaHaptics.selection(enabled: settings.haptics)
    }

    private func handleCompassTap() {
        feedback()
        let normalized = NavigationMath.angle(map.heading)
        let rotatedAway = min(normalized, 360 - normalized) > 6
        if rotatedAway && settings.browseOrientation == .northUp {
            map.faceNorth(preserveTracking: true)
            return
        }
        let next = settings.toggleOrientation(for: nil, freeDrive: false)
        if next == .northUp {
            map.faceNorth(preserveTracking: true)
        } else if location.access == .allowed {
            if map.tracking == .off {
                map.tracking = .position
            }
        }
    }

    private func changeTracking(_ mode: TrackingMode) {
        feedback()
        if routes.isOpen { routes.session.manualMapMove() }
        if mode == .off {
            requestedTracking = nil
            map.tracking = .off
            return
        }
        switch location.access {
        case .allowed:
            map.tracking = mode
            map.locationFailed = false
        case .notRequested:
            requestedTracking = mode
            location.request()
        case .restricted, .denied:
            showLocationHelp = true
        }
    }

    private func submit(_ query: String, entryPoint: SearchEntryPoint = .textField) {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchFocused = false
        library.record(query)
        prepareSubmittedSearch()
        if let point = GeoPoint.parse(query) {
            activeSearchCategory = nil
            pick(MapSelection(point: point))
        } else {
            map.clearSelection()
            search.query = query
            if let category = PlaceCategory.fromGeneralQuery(query) {
                activeSearchCategory = category
                runCategory(category, entryPoint: entryPoint == .textField ? .typedCategory : entryPoint)
            } else {
                activeSearchCategory = nil
                search.run(.text(query), region: map.region, userLocation: map.routingLocation(),
                           entryPoint: entryPoint == .textField ? .typedSearch : entryPoint,
                           action: .text)
            }
        }
    }

    private func searchCategory(_ category: PlaceCategory, entryPoint: SearchEntryPoint) {
        searchFocused = false
        activeSearchCategory = category
        map.clearSelection()
        prepareSubmittedSearch()
        runCategory(category, entryPoint: entryPoint)
    }

    private func searchSuggestion(_ suggestion: PlaceSuggestion) {
        searchActionGeneration += 1
        let actionGen = searchActionGeneration
        searchFocused = false
        detail.cancel()
        search.cancelActiveWork()
        map.clearSelection()
        search.query = suggestion.title
        library.record(suggestion.title)
        requestedTracking = nil
        map.tracking = .off
        searchCameraDecision = nil
        clusterPlaces = nil
        searchAnchor = nil
        offersAreaSearch = false
        movedWhileSearching = false

        selectionCoordinator.resolveSuggestion(
            suggestion,
            provider: search.provider,
            region: map.region,
            inVisibleRegion: search.inVisibleRegion,
            isCurrent: { searchActionGeneration == actionGen && !routes.isOpen },
            onCategory: { category in
                guard searchActionGeneration == actionGen else { return }
                activeSearchCategory = category
                prepareSubmittedSearch()
                runCategory(category, entryPoint: .categorySuggestion)
            },
            onResolved: { place in
                guard searchActionGeneration == actionGen else { return }
                search.installResolvedBatch([place], queryText: suggestion.title,
                                            region: map.region, userLocation: map.routingLocation())
                selectSearchPlace(place)
            },
            onMultiple: { places in
                guard searchActionGeneration == actionGen else { return }
                prepareSubmittedSearch()
                search.installResolvedBatch(places, queryText: suggestion.title,
                                            region: map.region, userLocation: map.routingLocation())
                showSearchResultsOnMap()
            }
        )
        if selectionCoordinator.isResolving {
            transition { $0.selectPlace() }
        }
    }

    private func showSearchResultsOnMap(compact: Bool = false) {
        guard !search.places.isEmpty else { return }
        searchFocused = false
        map.tracking = .off
        resize(compact ? .compact : .middle)
        if let decision = search.lastCameraDecision {
            searchCameraDecision = decision.strategy == .keepCurrent ? nil : decision
        } else {
            let points = SearchViewport.fitPoints(search.places.map(\.point), contextCenter: GeoPoint(coordinate: map.region.center))
            searchCameraDecision = SearchCameraDecision(
                strategy: .fitLocalCluster,
                reason: "explicitShowOnMap",
                targetPoints: points,
                minimumSpanMeters: 900,
                maximumSpanMeters: SearchSpatialAnalyzer.defaultLocalRadiusMeters
            )
        }
    }

    private func prepareSubmittedSearch() {
        searchActionGeneration += 1
        selectionCoordinator.cancel()
        detail.cancel()
        requestedTracking = nil
        map.tracking = .off
        searchCameraDecision = nil
        clusterPlaces = nil
        cameraCoordinator.reset(to: .searchResults, reason: "searchSubmitted")
        searchAnchor = nil
        offersAreaSearch = false
        movedWhileSearching = false
        transition { $0.submitSearch() }
    }

    private func runCategory(_ category: PlaceCategory, entryPoint: SearchEntryPoint) {
        let region = SearchViewport.nearby(map.region, location: nil, scoped: search.inVisibleRegion)
        search.submitCategory(category, region: region, userLocation: map.routingLocation(),
                              inVisibleRegion: search.inVisibleRegion, entryPoint: entryPoint)
    }

    private func mapWillMoveManually() {
        routes.session.manualMapMove()
        if case .loading = search.state { movedWhileSearching = true }
        if searchAnchor == nil { searchAnchor = map.region }
        searchCameraDecision = nil
    }

    private func radarViewport(_ region: MKCoordinateRegion? = nil) -> RadarViewport? {
        let region = region ?? map.region
        guard let center = GeoPoint(coordinate: region.center),
              region.span.latitudeDelta.isFinite, region.span.longitudeDelta.isFinite,
              region.span.latitudeDelta > 0, region.span.longitudeDelta > 0 else { return nil }
        return RadarViewport(center: center, latitudeSpan: region.span.latitudeDelta,
                             longitudeSpan: region.span.longitudeDelta)
    }

    private func mapViewportSettled(_ region: MKCoordinateRegion, manual: Bool) {
        if !navigation.visible, let viewport = radarViewport(region) {
            radar.update(viewport)
            transit.update(viewport)
        }
        guard presentation.context == .search, !searchFocused, !routes.isOpen, search.canSearchArea else { return }
        if manual, let searchAnchor {
            offersAreaSearch = SearchViewport.changedMeaningfully(from: searchAnchor, to: region)
        } else if searchCameraDecision != nil || searchAnchor == nil {
            searchAnchor = region
            offersAreaSearch = false
        }
    }

    private func searchVisibleArea() {
        offersAreaSearch = false
        searchCameraDecision = nil
        clusterPlaces = nil
        searchAnchor = map.region
        movedWhileSearching = false
        search.repeatLast(region: map.region, userLocation: map.routingLocation(),
                          inArea: true, entryPoint: .searchThisArea)
    }

    private func searchWiderArea() {
        prepareSubmittedSearch()
        search.searchWiderArea(from: map.region, userLocation: map.routingLocation())
    }

    private func repeatSearch(area: Bool) {
        prepareSubmittedSearch()
        search.repeatLast(region: map.region, userLocation: map.routingLocation(), inArea: area,
                          entryPoint: area ? .searchThisArea : .searchRetry)
    }

    private func selectSearchPlace(_ place: PlaceResult) {
        clusterPlaces = nil
        library.recordRecentPlace(title: place.title, subtitle: place.shortAddress, point: place.point,
                                  provider: place.provider, externalID: place.externalID)
        selectionCoordinator.bindBatch(search.places, selectedID: place.id)
        pick(MapSelection(point: place.point, item: place.item, searchResultID: place.id,
                          provider: place.provider, externalID: place.externalID))
    }

    private func openRecentPlace(_ entry: RecentPlaceEntry) {
        selectionCoordinator.clearBatch()
        pick(MapSelection(point: entry.point, name: entry.title, provider: entry.provider,
                          externalID: entry.externalID))
    }

    private func pick(_ place: MapSelection, focus: Bool = true) {
        searchActionGeneration += 1
        detail.cancel()
        selectionCoordinator.cancel()
        searchFocused = false
        showLayersOverlay = false
        if presentation.context == .search { returnSearchViewport = map.region }
        searchCameraDecision = nil
        feedback()
        map.select(place, focus: focus)
        transition { $0.selectPlace() }
    }

    private func openFeature(_ feature: MKMapFeatureAnnotation) {
        if routes.isOpen {
            if routes.isPickingOnMap { routes.resolveMapFeature(feature) }
            return
        }
        if presentation.context == .measurement, let point = GeoPoint(coordinate: feature.coordinate) {
            pick(MapSelection(point: point), focus: false)
            return
        }
        searchFocused = false
        showLayersOverlay = false
        if presentation.context == .search { returnSearchViewport = map.region }
        searchCameraDecision = nil
        map.clearSelection()
        transition { $0.selectPlace() }
        detail.resolve(MKMapItemRequest(mapFeatureAnnotation: feature)) { pick($0) }
    }

    private func openSavedPin(_ pin: SavedPin) {
        switch pin.reference {
        case let .coordinate(point):
            pick(MapSelection(point: point, name: pin.name))
        case let .openPlace(provider, id, point):
            pick(MapSelection(point: point, name: pin.name, provider: provider,
                              externalID: PlaceIdentifier(provider: provider, rawValue: id)))
        case let .apple(rawID):
            guard let identifier = MKMapItem.Identifier(rawValue: rawID) else { return }
            detail.resolve(MKMapItemRequest(mapItemIdentifier: identifier)) { selection in
                var selection = selection
                selection.name = pin.name
                pick(selection)
            }
        }
    }

    private func navigateToSavedPin(_ pin: SavedPin) {
        switch pin.reference {
        case let .coordinate(point):
            let title = pin.name.isEmpty ? nil : pin.name
            openRoutePlanner(destination: .coordinate(point, title: title))
        case let .openPlace(_, _, point):
            let title = pin.name.isEmpty ? nil : pin.name
            openRoutePlanner(destination: .coordinate(point, title: title))
        case let .apple(rawID):
            guard let identifier = MKMapItem.Identifier(rawValue: rawID) else { return }
            detail.resolve(MKMapItemRequest(mapItemIdentifier: identifier)) { selection in
                var selection = selection
                selection.name = pin.name
                openRoutePlanner(destination: RouteWaypoint(selection: selection))
            }
        }
    }
}
