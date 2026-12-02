import MapKit
import SwiftUI
import UIKit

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
    @State private var searchCamera: RouteCameraRequest?
    @State private var searchAnchor: MKCoordinateRegion?
    @State private var returnSearchViewport: MKCoordinateRegion?
    @State private var offersAreaSearch = false
    @State private var movedWhileSearching = false
    @State private var requestedTracking: TrackingMode?
    @State private var showLocationHelp = false
    #if DEBUG
    @State private var pendingSimulation: RouteMode?
    #endif
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    init(settings: MapSettings) {
        self.settings = settings
        #if DEBUG
        if InterfaceFixtures.cityViewportEnabled {
            let map = MapEngine()
            map.region = InterfaceFixtures.region
            _map = State(initialValue: map)
        }
        if InterfaceFixtures.enabled {
            _search = State(initialValue: SearchEngine(provider: InterfaceFixtures.Places()))
            _routes = State(initialValue: RouteFlow(provider: InterfaceFixtures.Routes(), defaults: InterfaceFixtures.defaults))
            _library = State(initialValue: LocalLibrary(defaults: InterfaceFixtures.defaults))
        }
        #endif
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

    var body: some View {
        Group {
            if navigation.visible {
                NavigationScreen(session: navigation, mapSettings: settings, favorites: library.pins,
                                 offline: connectivity.isOffline,
                                 planWalk: { openRoutePlanner(destination: $0, mode: .walking) })
            } else {
                explorer
            }
        }
        .tint(NovaPalette.accent)
        .onChange(of: settings.units, initial: true) { _, value in navigation.distanceUnits = value }
        .onChange(of: scenePhase) { _, value in navigation.setForeground(value != .background) }
    }

    private var uiState: AppUIState {
        presentation.resolvedState(searchFocused: searchFocused, routeOpen: routes.isOpen,
                                   hasSelectedRoute: routes.session.selected != nil && !routes.showsDraft,
                                   transit: routes.session.draft.mode == .transit)
    }

    private var explorer: some View {
        GeometryReader { geometry in
            let landscape = geometry.size.width > geometry.size.height && geometry.size.width >= 580
            let layout = landscape ? AnyLayout(HStackLayout(alignment: .bottom, spacing: 0))
                                   : AnyLayout(VStackLayout(spacing: 0))
            layout {
                mapViewport(landscape: landscape)
                panelContent(availableHeight: geometry.size.height, landscape: landscape)
                    .frame(width: landscape ? min(geometry.size.width * 0.43, 400) : nil)
            }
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
        .onChange(of: routes.session.camera?.id) { _, command in
            if command != nil { map.tracking = .off }
        }
        .onChange(of: search.batch?.id) { _, _ in
            guard search.batch != nil, presentation.context == .search, !routes.isOpen else { return }
            offersAreaSearch = false
            if !movedWhileSearching && !search.places.isEmpty {
                showSearchResultsOnMap()
            }
        }
        .onChange(of: panel) { _, _ in
            if routes.isOpen && routes.session.fitsOverview && routes.target == nil {
                routes.session.showOverview()
            } else if presentation.context == .place || presentation.context == .measurement {
                map.reframeSelection()
            }
        }
        .sheet(item: $presentation.sheet, onDismiss: finishSheet) { sheet in
            switch sheet {
            case .settings:
                SettingsView(settings: settings, library: library, routes: routes.session.library,
                             navigation: navigation.settings, road: navigation.road, log: navigation.log, onSimulation: prepareSimulation)
            case .layers: LayersView(settings: settings, navigation: navigation.settings)
            case .savedPlaces: SavedPlacesSheet(library: library, onSelect: { pin in
                presentation.sheet = nil
                openSavedPin(pin)
            })
            }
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


    private func mapViewport(landscape: Bool) -> some View {
        MapCanvas(engine: map, settings: settings, showLocation: location.access == .allowed,
                          planningRoute: routes.isOpen, selectingRoutePoint: routes.isPickingOnMap,
                          routeContent: routes.mapContent, routeCamera: routes.isOpen ? routes.session.camera : searchCamera,
                          awaitingRoutingFix: routes.isOpen && routes.session.state == .waitingForLocation,
                          searchPlaces: searchPlaces, onSearchPlace: selectSearchPlace,
                          pickingMeasurement: presentation.context == .measurement,
                          onRoutingFix: routes.session.locationBecameAvailable,
                          onDrop: handleMapDrop, onFeature: openFeature,
                          onRouteTap: routes.selectAlternative, onRoutePlaceTap: focusRoutePlace,
                          onManualMapMove: mapWillMoveManually, onViewportSettled: mapViewportSettled)
                    .ignoresSafeArea(.container, edges: [.top, .horizontal])
                    .overlay {
                        if routes.isPickingOnMap {
                            Image(systemName: "plus.circle.fill")
                                .font(.title2)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .blue)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .overlay(alignment: .bottom) {
                        if offersAreaSearch && !routes.isOpen && presentation.context == .search &&
                            !searchFocused && search.canSearchArea {
                            Button(action: searchVisibleArea) {
                                Label("Search this area", systemImage: "viewfinder")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 15)
                                    .novaHitTarget()
                                    .novaSurface(floatingControl: true, radius: 25)
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(NovaPalette.accent)
                            .disabled(connectivity.isOffline)
                            .padding(.bottom, 14)
                            .accessibilityIdentifier("mapAreaSearch")
                        }
                    }
            .overlay(alignment: .top) {
                HStack(alignment: .top, spacing: NovaLayout.spacing) {
                    statusBanners
                    Spacer(minLength: 0)
                    if uiState.showsExplorerMapControls && !routes.isPickingOnMap && panel != .expanded {
                        MapControls(heading: map.heading, pitched: map.isPitched, tracking: map.tracking,
                                horizontal: landscape,
                                compassRelevant: min(abs(map.heading), abs(360 - map.heading)) > 8,
                                onNorth: { feedback(); map.faceNorth() },
                                onPitch: { feedback(); map.togglePitch() },
                                onLayers: { presentation.sheet = .layers }, onTracking: changeTracking)
                    }
                }
                .padding(.horizontal, NovaLayout.gutter)
                .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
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
                    prepareNavigation()
                    navigation.restore()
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

    private func panelContent(availableHeight: CGFloat, landscape: Bool) -> some View {
        let compactPicking = routes.isPickingOnMap || presentation.context == .measurement && !routes.isOpen
        let showsHandle = !compactPicking && uiState != .browse
        return VStack(spacing: 0) {
            HStack(spacing: 4) {
                if showsHandle {
                    PanelHandle(height: panel) { newHeight in
                        if newHeight == .compact { searchFocused = false }
                        resize(newHeight)
                    }
                }
                if routes.isOpen { routeHeader }
                else if presentation.context == .measurement { measurementBar }
                else if presentation.context == .place { placeBar }
                else { searchBar }
            }
            .padding(.horizontal, NovaLayout.spacing)
            .padding(.top, 4)
            .padding(.bottom, 8)

            if !routes.isOpen, presentation.context == .browse, !searchFocused {
                quickActions
                    .padding(.horizontal, NovaLayout.spacing)
                    .padding(.bottom, 7)
            }

            if routes.isOpen && routes.screen == .plan && routes.target == nil && routes.selectedPlace == nil {
                RouteTravelModes(session: routes.session)
                    .padding(.horizontal, NovaLayout.gutter)
                    .padding(.bottom, 4)
            }

            if routes.isPickingOnMap {
                panelBody.padding(.horizontal, NovaLayout.gutter).padding(.bottom, 8)
            } else if panel != .compact {
                ScrollView {
                    panelBody.padding(.horizontal, NovaLayout.gutter).padding(.bottom, 14)
                }
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.top)
                .id(routes.isOpen ? AnyHashable(routes.scrollSection) : AnyHashable(presentation.context))
                .accessibilityIdentifier("explorerPanelScroll")
            } else if !routes.isOpen, presentation.context == .place, map.selection == nil {
                detailStatus.padding(.horizontal, NovaLayout.gutter).padding(.bottom, 8)
            }
        }
        .frame(maxHeight: panel == .compact || compactPicking ? nil :
                availableHeight * (landscape ? 0.98 : panel == .middle ? 0.44 : searchFocused ? 0.90 : 0.78))
        .padding(.vertical, 4)
        .novaSurface(radius: NovaLayout.panelRadius)
        .padding(.horizontal, landscape ? 4 : 8)
        .padding(.bottom, 4)
    }

    private var searchBar: some View {
        @Bindable var search = search
        return HStack(spacing: 4) {
            HStack(spacing: 9) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                TextField("Search Maps", text: $search.query)
                    .submitLabel(.search)
                    .focused($searchFocused)
                    .onSubmit { submit(search.query) }
                    .onChange(of: searchFocused) { _, focused in
                        if focused {
                            detail.cancel()
                            map.clearSelection()
                            offersAreaSearch = false
                            searchCamera = nil
                            transition { $0.beginSearch() }
                        }
                    }
                    .onChange(of: search.query) { _, _ in
                        if searchFocused { search.queryChanged(region: map.region) }
                    }
                    .accessibilityIdentifier("placeSearch")
                if !search.query.isEmpty {
                    NovaIconButton(title: "Clear search", icon: "xmark.circle.fill", tint: .secondary) {
                        search.clear()
                        searchFocused = true
                    }
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, search.query.isEmpty ? 8 : 0)
            .frame(minHeight: 46)
            .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: NovaLayout.radius))

            if presentation.context == .search {
                NovaIconButton(title: "Close search", icon: "xmark", action: cancelSearch)
                    .background(NovaPalette.inset, in: Circle())
                    .padding(.leading, 3)
                    .accessibilityIdentifier("cancelPlaceSearch")
            } else {
                settingsControl
            }
        }
    }

    private var settingsControl: some View {
        NovaIconButton(title: "Settings", icon: "gearshape") {
            searchFocused = false
            presentation.sheet = .settings
        }
        .accessibilityIdentifier("openSettings")
    }

    private var quickActions: some View {
        HStack(spacing: 4) {
            quickAction("Routes", icon: "point.topleft.down.to.point.bottomright.curvepath",
                        id: "openRoutePlanner") { openRoutePlanner() }
            quickAction("Saved places", icon: "bookmark", id: "openSavedPlaces") {
                presentation.sheet = .savedPlaces
            }
            quickAction("Free Drive", icon: "steeringwheel", id: "openFreeDrive") {
                prepareNavigation()
                navigation.beginFreeDrive()
            }
        }
    }

    private func quickAction(_ title: LocalizedStringKey, icon: String, id: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon)
                Text(title).font(.caption.weight(.medium)).multilineTextAlignment(.center)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(NovaPalette.accent)
            .frame(maxWidth: .infinity, minHeight: NovaLayout.tap)
            .padding(.horizontal, 4)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
        .accessibilityIdentifier(id)
    }

    private var placeBar: some View {
        HStack(spacing: 8) {
            Button(action: closePlace) {
                Label(LocalizedStringKey(presentation.placeReturn == .search ? "Back to results" : "Close place"),
                      systemImage: presentation.placeReturn == .search ? "chevron.left" : "xmark")
                    .font(.subheadline.weight(.semibold))
                    .novaHitTarget()
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("closePlaceDetail")
            Spacer()
            settingsControl
        }
    }

    private var measurementBar: some View {
        HStack(spacing: 10) {
            Image(systemName: "ruler").foregroundStyle(NovaPalette.accent).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Measure distance").font(.subheadline.bold()).accessibilityAddTraits(.isHeader)
                if let origin = map.measurementOrigin, let point = map.selection?.point, point != origin {
                    Text("Straight-line distance: \(settings.units.format(meters: origin.distance(to: point), locale: .current))")
                        .font(.subheadline.monospacedDigit())
                        .accessibilityIdentifier("measurementDistance")
                } else {
                    Text("Tap the map to choose a second point.").font(.footnote).foregroundStyle(.secondary)
                }
            }
            Spacer(minLength: 0)
            Button("Done") { stopMeasurement() }
                .font(.subheadline.weight(.semibold))
                .novaHitTarget()
                .accessibilityIdentifier("endMeasurement")
        }
    }

    @ViewBuilder
    private var panelBody: some View {
        if routes.isOpen {
            RoutePlannerPanel(flow: routes, map: map, favorites: library.pins, units: settings.units,
                              requestLocation: requestRoutingLocation,
                              selectOnMap: {
                                  routes.session.manualMapMove()
                                  routes.startMapSelection()
                                  resize(.compact)
                              },
                              showMap: { resize(.compact) }, startNavigation: startGuidance)
        } else if presentation.context == .place, let selection = map.selection {
            PlaceDetailView(selection: selection, map: map, library: library, units: settings.units,
                            onRoute: { openRoutePlanner(destination: RouteWaypoint(selection: selection)) },
                            onMeasure: { beginMeasurement(at: selection.point) })
                .id(selection.id)
        } else if presentation.context == .place && detail.status != .idle {
            detailStatus
        } else {
            SearchContents(search: search, library: library, map: map, units: settings.units,
                           offline: connectivity.isOffline, onSubmit: submit, onCategory: searchCategory,
                           onSuggestion: searchSuggestion, onResult: selectSearchPlace, onSavedPin: openSavedPin,
                           onShowResults: showSearchResultsOnMap,
                           onRetry: { repeatSearch(area: false) })
        }
    }

    private var routeHeader: some View {
        let isChild = routes.target != nil || routes.screen != .plan || routes.selectedPlace != nil
        return HStack(spacing: 8) {
            if isChild {
                Button("Back to route", systemImage: "chevron.left") {
                    if routes.target != nil { routes.finishEditing() }
                    else { routes.clearPlace(); routes.screen = .plan }
                }
                .labelStyle(.iconOnly)
                .frame(minWidth: 40, minHeight: 44)
                .accessibilityIdentifier("routeBack")
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(routeHeaderTitle).font(.headline).accessibilityAddTraits(.isHeader)
                if !isChild, panel == .compact, let route = routes.session.selected {
                    Text(RouteText.duration(route.duration, locale: .current)).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if !isChild {
                Button("Route library", systemImage: "bookmark.circle") {
                    routes.screen = .library
                    resize(.expanded)
                }
                .labelStyle(.iconOnly)
                .frame(minWidth: 40, minHeight: 44)
                .accessibilityIdentifier("openRouteLibrary")
            }
            Button("Close route planner", systemImage: "xmark.circle.fill") {
                routes.close()
                restoreExplorerPanel()
            }
            .labelStyle(.iconOnly)
            .frame(minWidth: 44, minHeight: 44)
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
        case .plan: return !routes.showsDraft && routes.session.selected != nil ? "Route preview" : "Route planner"
        case .steps: return "Maneuvers"
        case .library: return "Route library"
        }
    }

    private func openRoutePlanner(destination: RouteWaypoint? = nil, mode: RouteMode? = nil) {
        if presentation.context == .measurement { stopMeasurement() }
        detail.cancel()
        searchFocused = false
        searchCamera = nil
        map.tracking = .off
        routes.open(destination: destination)
        if let mode { routes.session.setMode(mode) }
        routes.session.currentPosition = { [weak map, weak location] in
            #if DEBUG
            if InterfaceFixtures.enabled { return GeoPoint(coordinate: InterfaceFixtures.region.center) }
            #endif
            guard location?.access == .allowed else { return nil }
            return map?.routingLocation()
        }
        routes.session.isOffline = { [weak connectivity] in connectivity?.isOffline ?? false }
        resize(.middle)
        if destination != nil {
            if !usesFixtureLocation { requestRoutingLocation() }
            routes.session.start()
        }
    }

    private func prepareSimulation(_ mode: RouteMode) {
        #if DEBUG
        pendingSimulation = mode
        presentation.sheet = nil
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
        searchFocused = false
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
        prepareNavigation()
        let route = NavigationRoute(alternative: alternative, waypoints: plan.waypoints,
                                    mode: draft.mode, preferences: draft.preferences,
                                    calculatedAt: plan.calculatedAt, schedule: draft.schedule)
        #if DEBUG
        if InterfaceFixtures.enabled {
            navigation.beginSimulation(route)
            return
        }
        #endif
        navigation.begin(route)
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

    @ViewBuilder
    private var detailStatus: some View {
        if detail.status == .loading {
            ProgressView("Loading place details").frame(maxWidth: .infinity, alignment: .leading)
        } else if detail.status == .unavailable {
            HStack {
                Label("Place details are unavailable", systemImage: "mappin.slash")
                Spacer()
                Button("Dismiss", systemImage: "xmark", action: closePlace).labelStyle(.iconOnly)
            }
            .font(.subheadline)
            .frame(minHeight: 44)
        }
    }


    private func resize(_ height: PanelHeight) {
        guard panel != height else { return }
        transition { $0.height = height }
    }

    private func transition(_ change: (inout ExplorerPresentation) -> Void) {
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.26)) { change(&presentation) }
    }

    private func restoreExplorerPanel() {
        switch presentation.context {
        case .browse, .measurement: resize(.compact)
        case .place: resize(.middle)
        case .search: resize(search.batch == nil ? .expanded : .middle)
        }
    }

    private func cancelSearch() {
        searchFocused = false
        search.clear()
        searchCamera = nil
        searchAnchor = nil
        returnSearchViewport = nil
        offersAreaSearch = false
        map.clearSelection()
        transition { $0.cancelSearch() }
    }

    private func closePlace() {
        detail.cancel()
        map.clearSelection()
        transition { $0.closePlace() }
        if presentation.context == .search, let previous = returnSearchViewport {
            map.restoreViewport(previous)
        }
        returnSearchViewport = nil
    }

    private func beginMeasurement(at point: GeoPoint) {
        map.measurementOrigin = point
        searchCamera = nil
        transition { $0.startMeasurement() }
    }

    private func stopMeasurement() {
        map.measurementOrigin = nil
        transition { $0.endMeasurement(keepPlace: map.selection != nil) }
    }

    private func feedback() {
        if settings.haptics { UISelectionFeedbackGenerator().selectionChanged() }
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


    private func submit(_ query: String) {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchFocused = false
        library.record(query)
        prepareSubmittedSearch()
        if let point = GeoPoint.parse(query) {
            pick(MapSelection(point: point))
        } else {
            map.clearSelection()
            search.query = query
            if let category = PlaceCategory.fromGeneralQuery(query) {
                runCategory(category)
            } else {
                search.run(.text(query), region: map.region)
            }
        }
    }

    private func searchCategory(_ category: PlaceCategory) {
        searchFocused = false
        search.clear()
        search.query = category.displayTitle
        map.clearSelection()
        prepareSubmittedSearch()
        runCategory(category)
    }

    private func searchSuggestion(_ suggestion: PlaceSuggestion) {
        searchFocused = false
        map.clearSelection()
        search.query = suggestion.title
        library.record(suggestion.title)
        prepareSubmittedSearch()
        search.run(.suggestion(suggestion), region: map.region)
    }

    private func showSearchResultsOnMap() {
        guard !search.places.isEmpty else { return }
        searchFocused = false
        map.tracking = .off
        resize(.middle)
        searchCamera = RouteCameraRequest(points: SearchViewport.fitPoints(search.places.map(\.point)))
    }

    private func prepareSubmittedSearch() {
        requestedTracking = nil
        map.tracking = .off
        searchCamera = nil
        searchAnchor = nil
        offersAreaSearch = false
        movedWhileSearching = false
        transition { $0.submitSearch() }
    }

    private func runCategory(_ category: PlaceCategory) {
        let region = SearchViewport.nearby(map.region, location: map.routingLocation(), scoped: search.inVisibleRegion)
        search.run(.category(category), region: region)
    }

    private func mapWillMoveManually() {
        routes.session.manualMapMove()
        if case .loading = search.state { movedWhileSearching = true }
        if searchAnchor == nil { searchAnchor = map.region }
        searchCamera = nil
    }

    private func mapViewportSettled(_ region: MKCoordinateRegion, manual: Bool) {
        guard presentation.context == .search, !searchFocused, !routes.isOpen, search.canSearchArea else { return }
        if manual, let searchAnchor {
            offersAreaSearch = SearchViewport.changedMeaningfully(from: searchAnchor, to: region)
        } else if searchCamera != nil || searchAnchor == nil {
            searchAnchor = region
            offersAreaSearch = false
        }
    }

    private func searchVisibleArea() { repeatSearch(area: true) }

    private func repeatSearch(area: Bool) {
        prepareSubmittedSearch()
        search.repeatLast(region: map.region, inArea: area)
    }

    private func selectSearchPlace(_ place: PlaceResult) {
        pick(MapSelection(point: place.point, item: place.item, searchResultID: place.id))
    }

    private func pick(_ place: MapSelection, focus: Bool = true) {
        detail.cancel()
        searchFocused = false
        if presentation.context == .search { returnSearchViewport = map.region }
        searchCamera = nil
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
        if presentation.context == .search { returnSearchViewport = map.region }
        searchCamera = nil
        map.clearSelection()
        transition { $0.selectPlace() }
        detail.resolve(MKMapItemRequest(mapFeatureAnnotation: feature)) { pick($0) }
    }

    private func openSavedPin(_ pin: SavedPin) {
        switch pin.reference {
        case let .coordinate(point):
            pick(MapSelection(point: point, name: pin.name))
        case let .apple(rawID):
            guard let identifier = MKMapItem.Identifier(rawValue: rawID) else { return }
            detail.resolve(MKMapItemRequest(mapItemIdentifier: identifier)) { selection in
                var selection = selection
                selection.name = pin.name
                pick(selection)
            }
        }
    }
}
