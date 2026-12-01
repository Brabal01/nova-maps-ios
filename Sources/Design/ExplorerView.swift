import MapKit
import SwiftUI
import UIKit

@MainActor
struct ExplorerView: View {
    private enum Sheet: String, Identifiable {
        case settings, layers
        var id: String { rawValue }
    }

    let settings: MapSettings
    @State private var map = MapEngine()
    @State private var location = LocationEngine()
    @State private var search = SearchEngine(provider: ApplePlaceSearchProvider())
    @State private var library = LocalLibrary()
    @State private var detail = PlaceDetailService()
    @State private var connectivity = Connectivity()
    @State private var routes = RouteFlow()
    @State private var navigation = NavigationSession()
    @State private var panel = PanelHeight.middle
    @State private var requestedTracking: TrackingMode?
    @State private var sheet: Sheet?
    @State private var showLocationHelp = false
    @FocusState private var searchFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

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
        .onChange(of: scenePhase) { _, value in navigation.setForeground(value != .background) }
    }

    private var explorer: some View {
        GeometryReader { geometry in
            ZStack(alignment: .topTrailing) {
                MapCanvas(engine: map, settings: settings, showLocation: location.access == .allowed,
                          planningRoute: routes.isOpen, selectingRoutePoint: routes.isPickingOnMap,
                          routeContent: routes.mapContent, routeCamera: routes.isOpen ? routes.session.camera : nil,
                          awaitingRoutingFix: routes.isOpen && routes.session.state == .waitingForLocation,
                          onRoutingFix: routes.session.locationBecameAvailable,
                          onDrop: handleMapDrop, onFeature: openFeature,
                          onRouteTap: routes.selectAlternative, onRoutePlaceTap: focusRoutePlace,
                          onManualMapMove: routes.session.manualMapMove)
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

                MapControls(heading: map.heading, pitched: map.isPitched, tracking: map.tracking,
                            horizontal: geometry.size.height < 500,
                            onNorth: { feedback(); map.faceNorth() },
                            onPitch: { feedback(); map.togglePitch() },
                            onLayers: { sheet = .layers }, onTracking: changeTracking)
                    .padding(.top, 10)
                    .padding(.trailing, 14)

                statusBanners
                    .frame(maxWidth: 250, alignment: .leading)
                    .padding(.top, 10)
                    .padding(.leading, 14)
                    .padding(.trailing, 76)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                panelContent(availableHeight: geometry.size.height)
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
            if routes.isOpen { resize(target == nil ? .middle : .expanded) }
        }
        .onChange(of: routes.session.selected?.id) { _, _ in routes.routeChanged() }
        .onChange(of: routes.session.camera?.id) { _, command in
            if command != nil { map.tracking = .off }
        }
        .onChange(of: panel) { _, _ in
            if routes.isOpen && routes.session.fitsOverview && routes.target == nil {
                routes.session.showOverview()
            }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .settings: SettingsView(settings: settings, library: library, navigation: navigation.settings)
            case .layers: LayersView(settings: settings)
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

    private var statusBanners: some View {
        VStack(alignment: .leading, spacing: 6) {
            if connectivity.isOffline {
                status("No internet connection", systemImage: "wifi.slash")
            }
            if map.tracking != .off && !map.hasLocation {
                status(map.locationFailed ? "Location unavailable" : "Finding your location",
                       systemImage: map.locationFailed ? "location.slash" : "location")
            }
            if !routes.isOpen {
                Button {
                    prepareNavigation()
                    navigation.beginFreeDrive()
                } label: {
                    status("Free Drive", systemImage: "car.fill")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("openFreeDrive")
                if navigation.recovery != nil {
                    Button {
                        prepareNavigation()
                        navigation.restore()
                    } label: {
                        status("Restore navigation", systemImage: "clock.arrow.circlepath")
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("restoreNavigation")
                    .contextMenu { Button("Discard saved trip", role: .destructive, action: navigation.dismissRecovery) }
                }
                #if DEBUG
                Button {
                    prepareNavigation()
                    navigation.beginSimulation(NavigationSimulation.fixture())
                } label: {
                    status("Navigation simulation", systemImage: "testtube.2")
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("openNavigationSimulation")
                #endif
            }
        }
    }

    private func status(_ title: LocalizedStringKey, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.footnote.weight(.semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private func panelContent(availableHeight: CGFloat) -> some View {
        VStack(spacing: 0) {
            PanelHandle(height: panel) { newHeight in
                if newHeight == .compact { searchFocused = false }
                resize(newHeight)
            }

            Group {
                if routes.isOpen { routeHeader } else { searchBar }
            }
            .padding(.horizontal, 15).padding(.bottom, 10)

            if panel != .compact {
                ScrollView {
                    panelBody.padding(.horizontal, 16).padding(.bottom, 14)
                }
                .scrollDismissesKeyboard(.interactively)
                .defaultScrollAnchor(.top)
                .frame(idealHeight: min(availableHeight * panel.fraction, panel == .middle ? 290 : 560),
                       maxHeight: min(availableHeight * panel.fraction, panel == .middle ? 290 : 560))
                .id(routes.scrollSection)
            } else if !routes.isOpen && (detail.status == .loading || detail.status == .unavailable) {
                detailStatus.padding(.horizontal, 16).padding(.bottom, 8)
            }
        }
        .frame(maxWidth: 630)
        .frame(maxWidth: .infinity)
        .background {
            RoundedRectangle(cornerRadius: 27)
                .fill(.regularMaterial)
                .ignoresSafeArea(edges: .bottom)
        }
        .overlay(alignment: .top) {
            RoundedRectangle(cornerRadius: 27)
                .strokeBorder(.primary.opacity(0.10))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private var searchBar: some View {
        @Bindable var search = search
        return HStack(spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(NovaPalette.accent)
                    .accessibilityHidden(true)
                TextField("Search places or coordinates", text: $search.query)
                    .submitLabel(.search)
                    .focused($searchFocused)
                    .onSubmit { submit(search.query) }
                    .onChange(of: searchFocused) { _, focused in
                        if focused {
                            detail.cancel()
                            map.clearSelection()
                            resize(.expanded)
                        }
                    }
                    .onChange(of: search.query) { _, _ in
                        if searchFocused { search.queryChanged(region: map.region) }
                    }
                    .accessibilityIdentifier("placeSearch")
                if !search.query.isEmpty {
                    Button {
                        search.clear()
                        searchFocused = true
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.secondary)
                            .frame(minWidth: 44, minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear search")
                }
            }
            .padding(.leading, 12)
            .padding(.trailing, search.query.isEmpty ? 12 : 0)
            .frame(minHeight: 46)
            .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))

            Button { openRoutePlanner() } label: {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.body.weight(.semibold))
                    .frame(width: 46, height: 46)
                    .background(NovaPalette.accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .foregroundStyle(NovaPalette.accent)
            .accessibilityLabel("Plan a route")
            .accessibilityIdentifier("openRoutePlanner")

            Button {
                searchFocused = false
                sheet = .settings
            } label: {
                Image(systemName: "gearshape")
                    .font(.body.weight(.semibold))
                    .frame(width: 46, height: 46)
                    .background(NovaPalette.accent.opacity(0.11), in: RoundedRectangle(cornerRadius: 14))
            }
            .buttonStyle(.plain)
            .foregroundStyle(NovaPalette.accent)
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("openSettings")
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
                                  resize(.middle)
                              },
                              showMap: { resize(.middle) }, startNavigation: startGuidance)
        } else if let selection = map.selection {
            PlaceDetailView(selection: selection, map: map, library: library, units: settings.units,
                            onRoute: { openRoutePlanner(destination: RouteWaypoint(selection: selection)) },
                            onClose: { map.clearSelection(); resize(.middle) })
                .id(selection.id)
        } else if detail.status != .idle {
            detailStatus
        } else {
            SearchContents(search: search, library: library, map: map,
                           onSubmit: submit, onCategory: searchCategory,
                           onSuggestion: searchSuggestion, onResult: { pick(MapSelection(point: $0.point, item: $0.item)) },
                           onSavedPin: openSavedPin)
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
                resize(.middle)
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
        case .plan: return "Route planner"
        case .steps: return "Maneuvers"
        case .library: return "Route library"
        }
    }

    private func openRoutePlanner(destination: RouteWaypoint? = nil, mode: RouteMode? = nil) {
        detail.cancel()
        searchFocused = false
        map.tracking = .off
        routes.open(destination: destination)
        if let mode { routes.session.setMode(mode) }
        routes.session.currentPosition = { [weak map, weak location] in
            guard location?.access == .allowed else { return nil }
            return map?.routingLocation()
        }
        routes.session.isOffline = { [weak connectivity] in connectivity?.isOffline ?? false }
        resize(.middle)
        if destination != nil {
            requestRoutingLocation()
            routes.session.start()
        }
    }

    private func prepareNavigation() {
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
        navigation.begin(NavigationRoute(alternative: alternative, waypoints: plan.waypoints,
                                         mode: draft.mode, preferences: draft.preferences,
                                         calculatedAt: plan.calculatedAt, schedule: draft.schedule))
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
                Button("Dismiss", systemImage: "xmark") { detail.cancel() }.labelStyle(.iconOnly)
            }
            .font(.subheadline)
            .frame(minHeight: 44)
        }
    }

    private func resize(_ height: PanelHeight) {
        guard panel != height else { return }
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) { panel = height }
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
        if let point = GeoPoint.parse(query) {
            pick(MapSelection(point: point))
        } else {
            search.query = query
            search.run(.text(query), region: map.region)
            resize(.expanded)
        }
    }

    private func searchCategory(_ category: PlaceCategory) {
        searchFocused = false
        search.clear()
        search.run(.category(category), region: map.region)
        resize(.expanded)
    }

    private func searchSuggestion(_ suggestion: PlaceSuggestion) {
        searchFocused = false
        search.run(.suggestion(suggestion), region: map.region)
        resize(.expanded)
    }

    private func pick(_ place: MapSelection, focus: Bool = true) {
        detail.cancel()
        searchFocused = false
        feedback()
        map.select(place, focus: focus)
        resize(.middle)
    }

    private func openFeature(_ feature: MKMapFeatureAnnotation) {
        if routes.isOpen {
            if routes.isPickingOnMap { routes.resolveMapFeature(feature) }
            return
        }
        searchFocused = false
        map.clearSelection()
        resize(.middle)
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
