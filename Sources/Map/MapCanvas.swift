import MapKit
import OSLog
import SwiftUI

struct MapCanvas: UIViewRepresentable {
    let engine: MapEngine
    let settings: MapSettings
    var locationEngine: LocationEngine? = nil
    let showLocation: Bool
    let planningRoute: Bool
    let selectingRoutePoint: Bool
    let routeContent: RouteMapContent
    let routeCamera: RouteCameraRequest?
    var searchCameraDecision: SearchCameraDecision? = nil
    let awaitingRoutingFix: Bool
    var searchPlaces: [PlaceResult] = []
    var searchBatchID: UUID? = nil
    /// The user panned/zoomed while results were loading; automated reveal/correction must not
    /// pull the camera back to the batch.
    var suppressSearchReveal = false
    /// Temporarily excludes Apple basemap POIs while the application search layer is visible.
    /// The stored `showPOIs` preference is never changed.
    var suppressesBasemapPOIs = false
    var onSearchPlace: ((PlaceResult) -> Void)?
    var onClusterSelect: (([PlaceResult]) -> Void)? = nil
    var onSearchMarkerCount: ((Int) -> Void)? = nil
    var savedPins: [SavedPin] = []
    var savedCollections: [SavedCollection] = []
    var onSavedPin: ((SavedPin) -> Void)? = nil
    var pickingMeasurement = false
    var onRoutingFix: () -> Void
    var onDrop: (GeoPoint) -> Void
    var onFeature: (MKMapFeatureAnnotation) -> Void
    var onRouteTap: (UUID) -> Void
    var onRoutePlaceTap: (UUID) -> Void
    var onRadarMarker: ((RadarEnforcementMarker) -> Void)? = nil
    var onTransitStop: ((TransitStopSummary) -> Void)? = nil
    var onManualMapMove: () -> Void
    var onViewportSettled: ((MKCoordinateRegion, Bool) -> Void)?
    var navigationActive = false
    var forceTraffic = true
    var navigationFrame: NavigationCameraFrame?
    var onNavigationGesture: ((Bool) -> Void)?
    var onRecenterCompleted: (() -> Void)? = nil
    var onNavigationHeadingChange: ((Double) -> Void)? = nil
    /// Reports the visible map span during navigation so diagnostics can prove that a manual
    /// preview zoom survived gesture completion.
    var onNavigationViewportChange: ((Double) -> Void)? = nil
    var topOverlayInset: CGFloat = 0
    var bottomOverlayInset: CGFloat = 0
    var activeProvider: RoutingProviderKind? = nil
    var routeTrafficState: TrafficRenderState = .disabled
    var routeTrafficSource: TrafficDataSource = .none
    var cameraAuthority: MapCameraCoordinator? = nil
    var onRenderDiagnostics: ((RouteRenderDiagnostics) -> Void)? = nil

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = ViewportMapView()
        map.accessibilityIdentifier = "liveMap"
        map.onResize = { [weak coordinator = context.coordinator] map in
            coordinator?.viewportChanged(on: map)
        }
        map.delegate = context.coordinator
        map.showsCompass = false
        map.selectableMapFeatures = [.pointsOfInterest]
        if let safeRegion = MapGeometrySafety.sanitizedRegion(engine.region) {
            map.setRegion(safeRegion, animated: false)
        }
        map.register(MKMarkerAnnotationView.self, forAnnotationViewWithReuseIdentifier: "NovaPin")

        let drop = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.dropPin(_:)))
        drop.minimumPressDuration = 0.5
        drop.delegate = context.coordinator
        map.addGestureRecognizer(drop)

        // A simultaneous recognizer observes manual pans without interfering with MapKit's own gestures.
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.manualPan(_:)))
        pan.delegate = context.coordinator
        pan.cancelsTouchesInView = false
        map.addGestureRecognizer(pan)

        let routeTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.tapRoute(_:)))
        routeTap.delegate = context.coordinator
        routeTap.cancelsTouchesInView = false
        context.coordinator.routeTap = routeTap
        map.addGestureRecognizer(routeTap)

        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.changeRouteViewport(_:)))
        let rotation = UIRotationGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.changeRouteViewport(_:)))
        for gesture in [pinch, rotation] as [UIGestureRecognizer] {
            gesture.delegate = context.coordinator
            gesture.cancelsTouchesInView = false
            map.addGestureRecognizer(gesture)
        }
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        coordinator.bindHeadingSource(locationEngine, on: map)
        let features: MKMapFeatureOptions = navigationActive || (planningRoute && !selectingRoutePoint) ? [] : [.pointsOfInterest]
        if map.selectableMapFeatures != features { map.selectableMapFeatures = features }
        coordinator.routeTap?.isEnabled = planningRoute && !selectingRoutePoint || pickingMeasurement

        let pitched = navigationFrame?.pitch ?? engine.isPitched
        let terrain = settings.terrain || pitched
        let muted = settings.mutedMap
        let pois = settings.showPOIs && !suppressesBasemapPOIs
        let configChanged = coordinator.lastStyle != settings.style || coordinator.lastTerrain != terrain ||
            coordinator.lastPOIs != pois || coordinator.lastMuted != muted
        if configChanged {
            coordinator.lastStyle = settings.style
            coordinator.lastTerrain = terrain
            coordinator.lastPOIs = pois
            coordinator.lastMuted = muted
            let elevation: MKMapConfiguration.ElevationStyle = terrain ? .realistic : .flat
            let poiFilter: MKPointOfInterestFilter = pois ? .includingAll : .excludingAll
            switch settings.style {
            case .standard:
                let emphasis: MKStandardMapConfiguration.EmphasisStyle = muted ? .muted : .default
                let configuration = MKStandardMapConfiguration(elevationStyle: elevation, emphasisStyle: emphasis)
                configuration.pointOfInterestFilter = poiFilter
                map.preferredConfiguration = configuration
            case .satellite:
                map.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: elevation)
            case .hybrid:
                let configuration = MKHybridMapConfiguration(elevationStyle: elevation)
                configuration.pointOfInterestFilter = poiFilter
                map.preferredConfiguration = configuration
            }
        }
        let targetMargins = UIEdgeInsets(top: max(0, topOverlayInset), left: 0,
                                         bottom: max(0, bottomOverlayInset), right: 0)
        if abs(map.layoutMargins.top - targetMargins.top) > 1 ||
            abs(map.layoutMargins.bottom - targetMargins.bottom) > 1 {
            map.layoutMargins = targetMargins
        }
        // Surrounding-road traffic (`settings.traffic`) is strictly independent when structured segments are active.
        // Only enable MapKit's native map-wide traffic layer when surrounding-road traffic is ON, or when the
        // explicit Apple Native Traffic corridor fallback toggle is ON and no structured segments cover the route.
        let traffic = routeTrafficState.showsNativeTraffic(surrounding: settings.traffic)
        if map.showsTraffic != traffic { map.showsTraffic = traffic }
        if map.showsUserLocation != showLocation { map.showsUserLocation = showLocation }
        if map.isPitchEnabled != pitched { map.isPitchEnabled = pitched }

        let nativeMode = showLocation ? engine.tracking.nativeMode : .none
        if map.userTrackingMode != nativeMode { map.setUserTrackingMode(nativeMode, animated: true) }

        if !navigationActive, let command = engine.command, coordinator.lastCommand != command.id {
            coordinator.lastCommand = command.id
            // A stale one-shot command must never outrank the active camera context.
            let permitted = command.action.authority.map { cameraAuthority?.permits($0) ?? true } ?? true
            if permitted {
                let camera = map.camera
                switch command.action {
                case .north:
                    camera.heading = 0
                    map.setCamera(camera, animated: !UIAccessibility.isReduceMotionEnabled)
                case let .focus(point):
                    RouteCameraController.focus(point, on: map)
                case let .pitch(enabled):
                    if enabled { camera.centerCoordinateDistance = min(camera.centerCoordinateDistance, 4_000) }
                    camera.pitch = enabled ? 55 : 0
                    map.setCamera(camera, animated: !UIAccessibility.isReduceMotionEnabled)
                case let .viewport(region):
                    if !searchPlaces.isEmpty {
                        // A deliberate viewport restore (for example returning from the planner)
                        // must not be pulled back by a stale search reveal.
                        coordinator.noteSearchCameraInteraction()
                    }
                    if let safeRegion = MapGeometrySafety.sanitizedRegion(region) {
                        map.setRegion(safeRegion, animated: !UIAccessibility.isReduceMotionEnabled)
                    }
                }
            }
        }

        coordinator.syncSearchBatch(searchBatchID)
        let searchSelection = !navigationActive && !planningRoute && searchPlaces.contains {
            $0.id == engine.selection?.searchResultID
        }
        let selectedSearchID = searchSelection ? engine.selection?.searchResultID : nil
        coordinator.searchMarkers.update(
            on: map,
            results: searchPlaces,
            selected: selectedSearchID,
            topInset: map.layoutMargins.top + map.safeAreaInsets.top + 8,
            bottomInset: map.layoutMargins.bottom + map.safeAreaInsets.bottom + 8
        )
        let markerCount = coordinator.searchMarkers.visibleMarkerCount
        if coordinator.lastReportedSearchMarkerCount != markerCount {
            coordinator.lastReportedSearchMarkerCount = markerCount
            if let onSearchMarkerCount {
                Task { @MainActor in onSearchMarkerCount(markerCount) }
            }
        }
        // Saved locations stay available in browse and search. Route planning/navigation owns the
        // map surface and keeps its own route-specific annotations.
        coordinator.savedMarkers.update(on: map, pins: savedPins, collections: savedCollections,
                                        visible: !navigationActive && !planningRoute)
        coordinator.updateSelection(on: map, selection: navigationActive || planningRoute || searchSelection ? nil : engine.selection,
                                    origin: navigationActive ? nil : engine.measurementOrigin)
        coordinator.routeOverlays.update(on: map, content: routeContent, mapStyle: settings.style,
                                         provider: activeProvider,
                                         trafficState: routeTrafficState,
                                         trafficSource: routeTrafficSource)
        if configChanged {
            coordinator.routeOverlays.verifySynchronization(on: map)
        }
        let summary = coordinator.routeOverlays.overlayAccessibilitySummary
        if map.accessibilityValue != summary {
            map.accessibilityValue = summary
        }
        if let onRenderDiagnostics {
            let snapshot = coordinator.routeOverlays.diagnostics
            if coordinator.lastReportedDiagnostics != snapshot {
                coordinator.lastReportedDiagnostics = snapshot
                Task { @MainActor in onRenderDiagnostics(snapshot) }
            }
        }
        coordinator.navigationCamera.onRecenterCompleted = { [weak coordinator] in
            coordinator?.parent.onRecenterCompleted?()
        }
        coordinator.updateRouteCamera(on: map, request: navigationActive && navigationFrame?.cameraState != .routeOverview ? nil : routeCamera)
        coordinator.updateSearchCamera(on: map, decision: navigationActive || planningRoute ? nil : searchCameraDecision)
        if !navigationActive && !planningRoute, !suppressSearchReveal, engine.selection == nil,
           searchCameraDecision == nil || searchCameraDecision?.strategy == .keepCurrent {
            coordinator.revealSearchResultsIfNeeded(
                on: map,
                points: searchPlaces.map(\.point),
                selected: nil,
                authority: cameraAuthority
            )
        }
        coordinator.navigationCamera.update(on: map, frame: navigationFrame)
    }

    static func dismantleUIView(_ map: MKMapView, coordinator: Coordinator) {
        coordinator.teardown(on: map)
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var parent: MapCanvas
        var lastStyle: MapStyle?
        var lastTerrain: Bool?
        var lastPOIs: Bool?
        var lastMuted: Bool?
        var lastCommand: UUID?
        var lastReportedDiagnostics: RouteRenderDiagnostics?
        var lastReportedSearchMarkerCount: Int?
        var routeTap: UITapGestureRecognizer?
        let routeOverlays = RouteOverlayManager()
        let searchMarkers = SearchMapMarkers()
        let savedMarkers = SavedMapMarkers()
        let navigationCamera = NavigationCameraController()
        private var viewportTask: Task<Void, Never>?
        private var routeCameraTask: Task<Void, Never>?
        private var searchCameraTask: Task<Void, Never>?
        private var manualViewportPending = false
        private var navigationGestures = NavigationGestureOwnership<ObjectIdentifier>()
        private var lastNavigationSpan: Double?
        private var lastRouteCamera: UUID?
        private var lastSearchCamera: UUID?
        private var lastSearchCameraLayout: String?
        private var searchLayoutRefitsRemaining = 0
        private var searchCameraUserMoved = false
        private var lastSearchRevealLayout: String?
        private var lastSearchBatchID: UUID?
        private var selectionID: UUID?
        private var selectionPin: MKPointAnnotation?
        private var originPoint: GeoPoint?
        private var originPin: MKPointAnnotation?
        private var measurementLine: MKGeodesicPolyline?
        private var previousCourseTimestamp: Date?
        private var pendingCameraUpdate = false
        private weak var userLocationView: UserLocationConeAnnotationView?
        private weak var boundLocationEngine: LocationEngine?
        private var lastBrowseHeadingApplied: Double?

        init(_ parent: MapCanvas) { self.parent = parent }

        func teardown(on map: MKMapView) {
            viewportTask?.cancel()
            viewportTask = nil
            routeCameraTask?.cancel()
            routeCameraTask = nil
            searchCameraTask?.cancel()
            searchCameraTask = nil
            boundLocationEngine?.onHeadingUpdate = nil
            boundLocationEngine = nil
            navigationCamera.reset()
            map.delegate = nil
        }

        func bindHeadingSource(_ locationEngine: LocationEngine?, on map: MKMapView) {
            guard boundLocationEngine !== locationEngine else { return }
            boundLocationEngine?.onHeadingUpdate = nil
            boundLocationEngine = locationEngine
            locationEngine?.onHeadingUpdate = { [weak self, weak map] reading in
                guard let self, let map, !self.parent.navigationActive else { return }
                self.userLocationView?.updateHeading(reading, mapHeading: map.camera.heading)
                // In Browse Heading Up mode, smoothly rotate the map only on reliable heading with deadband.
                if self.parent.settings.browseOrientation == .headingUp,
                   self.parent.engine.tracking != .off,
                   let reading, reading.quality == .reliable {
                    let prev = self.lastBrowseHeadingApplied ?? map.camera.heading
                    if abs(NavigationMath.delta(prev, reading.degrees)) >= 3.0 {
                        self.lastBrowseHeadingApplied = reading.degrees
                        let camera = map.camera
                        camera.heading = reading.degrees
                        map.setCamera(camera, animated: !UIAccessibility.isReduceMotionEnabled)
                    }
                }
            }
        }

        @objc func dropPin(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let map = gesture.view as? MKMapView else { return }
            let coordinate = map.convert(gesture.location(in: map), toCoordinateFrom: map)
            if let point = GeoPoint(coordinate: coordinate) { parent.onDrop(point) }
        }

        @objc func manualPan(_ gesture: UIPanGestureRecognizer) {
            if parent.navigationActive {
                handleNavigationGesture(gesture)
                return
            }
            guard gesture.state == .began else { return }
            if parent.engine.tracking != .off { parent.engine.tracking = .off }
            manualMove()
        }

        @objc func changeRouteViewport(_ gesture: UIGestureRecognizer) {
            if parent.navigationActive {
                handleNavigationGesture(gesture)
                return
            }
            if gesture.state == .began { manualMove() }
        }

        private func manualMove() {
            manualViewportPending = true
            viewportTask?.cancel()
            // Once the user takes control of the map, stale automated search corrections must
            // never pull the viewport back, including while a result batch is still loading.
            searchCameraUserMoved = true
            searchCameraTask?.cancel()
            parent.engine.markManualInteraction()
            parent.onManualMapMove()
        }

        private var pendingViewportRegionGesture = false

        func mapView(_ mapView: MKMapView, regionWillChangeAnimated animated: Bool) {
            guard parent.navigationActive else { return }
            if mapViewHasActiveUserGesture(mapView) {
                pendingViewportRegionGesture = true
                if !navigationGestures.isManual {
                    navigationCamera.interruptForManualGesture()
                    parent.onNavigationGesture?(true)
                }
            }
        }

        private func mapViewHasActiveUserGesture(_ mapView: MKMapView) -> Bool {
            func hasActiveGesture(in view: UIView) -> Bool {
                if let recognizers = view.gestureRecognizers {
                    for recognizer in recognizers {
                        if recognizer.state == .began || recognizer.state == .changed {
                            if recognizer is UIPanGestureRecognizer ||
                                recognizer is UIPinchGestureRecognizer ||
                                recognizer is UIRotationGestureRecognizer {
                                return true
                            }
                        }
                    }
                }
                return view.subviews.contains { hasActiveGesture(in: $0) }
            }
            return hasActiveGesture(in: mapView)
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            if parent.navigationActive && pendingViewportRegionGesture {
                pendingViewportRegionGesture = false
                if !navigationGestures.isManual {
                    parent.onNavigationGesture?(false)
                }
            }
            if !parent.navigationActive && !parent.planningRoute && !parent.searchPlaces.isEmpty {
                let selectedID = parent.searchPlaces.contains(where: { $0.id == parent.engine.selection?.searchResultID })
                    ? parent.engine.selection?.searchResultID : nil
                searchMarkers.update(
                    on: mapView,
                    results: parent.searchPlaces,
                    selected: selectedID,
                    topInset: mapView.layoutMargins.top + mapView.safeAreaInsets.top + 8,
                    bottomInset: mapView.layoutMargins.bottom + mapView.safeAreaInsets.bottom + 8
                )
                let count = searchMarkers.visibleMarkerCount
                if lastReportedSearchMarkerCount != count {
                    lastReportedSearchMarkerCount = count
                    if let report = parent.onSearchMarkerCount {
                        Task { @MainActor in report(count) }
                    }
                }
            }
            guard !parent.navigationActive, let settled = parent.onViewportSettled else { return }
            let manual = manualViewportPending
            manualViewportPending = false
            let region = mapView.region
            Task { @MainActor in settled(region, manual) }
        }

        func viewportChanged(on map: MKMapView) {
            viewportTask?.cancel()
            guard !parent.navigationActive || parent.routeCamera != nil else { return }
            viewportTask = Task { @MainActor [weak self, weak map] in
                do { try await Task.sleep(for: .milliseconds(210)) } catch { return }
                guard let self, let map else { return }
                let authority = self.parent.cameraAuthority
                if let request = self.parent.routeCamera,
                   authority?.permits(.routePlanning) ?? true {
                    RouteCameraController.apply(request, to: map, animated: false)
                } else if self.parent.engine.followsSelection, let point = self.parent.engine.selection?.point,
                          authority?.permits(.selectedPlace) ?? true {
                    RouteCameraController.focus(point, on: map, animated: false)
                }
            }
        }

        private func handleNavigationGesture(_ gesture: UIGestureRecognizer) {
            let id = ObjectIdentifier(gesture)
            switch gesture.state {
            case .began, .changed:
                if navigationGestures.begin(id) {
                    navigationCamera.interruptForManualGesture()
                    parent.onNavigationGesture?(true)
                }
            case .ended, .cancelled, .failed:
                if navigationGestures.end(id) {
                    parent.onNavigationGesture?(false)
                }
            default: break
            }
        }

        @objc func tapRoute(_ gesture: UITapGestureRecognizer) {
            guard gesture.state == .ended, let map = gesture.view as? MKMapView else { return }
            let location = gesture.location(in: map)
            if parent.pickingMeasurement, let point = GeoPoint(coordinate: map.convert(location, toCoordinateFrom: map)) {
                parent.onDrop(point)
            } else if let route = routeOverlays.alternate(at: location, in: map) {
                parent.onRouteTap(route)
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard gestureRecognizer === routeTap else { return true }
            var view = touch.view
            while let current = view {
                if current is MKAnnotationView { return false }
                view = current.superview
            }
            return true
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool { true }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            parent.engine.region = mapView.region
            if parent.navigationActive {
                navigationCamera.rotate(on: mapView)
                if let report = parent.onNavigationViewportChange {
                    let span = MapCameraCoordinator.visibleSpanMeters(of: mapView.region)
                    if span.isFinite, span > 0 {
                        let changed: Bool
                        if let lastNavigationSpan, lastNavigationSpan > 0 {
                            changed = abs(span - lastNavigationSpan) / lastNavigationSpan > 0.01
                        } else {
                            changed = true
                        }
                        if changed {
                            lastNavigationSpan = span
                            Task { @MainActor in report(span) }
                        }
                    }
                }
                if let onHeading = parent.onNavigationHeadingChange {
                    let heading = mapView.camera.heading
                    guard !pendingCameraUpdate else { return }
                    pendingCameraUpdate = true
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.pendingCameraUpdate = false
                        onHeading(heading)
                    }
                }
                return
            }
            guard !pendingCameraUpdate else { return }
            pendingCameraUpdate = true
            userLocationView?.updateHeading(parent.locationEngine?.latestHeading, mapHeading: mapView.camera.heading)
            userLocationView?.updateLocation(mapView.userLocation.location, mapView: mapView)
            Task { @MainActor [weak self, weak mapView] in
                guard let self else { return }
                self.pendingCameraUpdate = false
                if let mapView { self.parent.engine.updateHeading(mapView.camera.heading) }
            }
        }

        func mapView(_ mapView: MKMapView, didSelect annotation: any MKAnnotation) {
            if let result = annotation as? SearchResultAnnotation {
                mapView.deselectAnnotation(result, animated: false)
                parent.onSearchPlace?(result.place)
                return
            }
            if let saved = annotation as? SavedPinAnnotation {
                mapView.deselectAnnotation(saved, animated: false)
                parent.onSavedPin?(saved.pin)
                return
            }
            if let cluster = annotation as? MKClusterAnnotation {
                mapView.deselectAnnotation(cluster, animated: false)
                let memberPlaces = cluster.memberAnnotations.compactMap { ($0 as? SearchResultAnnotation)?.place }
                if memberPlaces.isEmpty,
                   cluster.memberAnnotations.contains(where: { ($0 as? RouteMarkerAnnotation)?.descriptor.kind.isRadar == true }) {
                    mapView.showAnnotations(cluster.memberAnnotations, animated: !UIAccessibility.isReduceMotionEnabled)
                    return
                }
                if memberPlaces.isEmpty,
                   cluster.memberAnnotations.contains(where: { ($0 as? RouteMarkerAnnotation)?.descriptor.kind.isTransitPlace == true }) {
                    mapView.showAnnotations(cluster.memberAnnotations, animated: !UIAccessibility.isReduceMotionEnabled)
                    return
                }
                let points = cluster.memberAnnotations.compactMap { GeoPoint(coordinate: $0.coordinate) }
                switch SearchMapMarkerLayout.clusterTapAction(memberPoints: points, currentRegion: mapView.region) {
                case let .zoom(targetRegion):
                    mapView.setRegion(targetRegion, animated: !UIAccessibility.isReduceMotionEnabled)
                case .showList:
                    if !memberPlaces.isEmpty {
                        parent.onClusterSelect?(memberPlaces)
                    } else if let first = points.first {
                        RouteCameraController.focus(first, on: mapView, animated: !UIAccessibility.isReduceMotionEnabled)
                    }
                }
                return
            }
            if let marker = annotation as? RouteMarkerAnnotation {
                switch marker.descriptor.kind {
                case let .nearby(id):
                    mapView.deselectAnnotation(marker, animated: false)
                    parent.onRoutePlaceTap(id)
                case let .routeBubble(routeID, _, _, _):
                    mapView.deselectAnnotation(marker, animated: false)
                    parent.onRouteTap(routeID)
                case let .radar(radar):
                    mapView.deselectAnnotation(marker, animated: false)
                    parent.onRadarMarker?(radar)
                case let .transitPlace(stop):
                    mapView.deselectAnnotation(marker, animated: false)
                    parent.onTransitStop?(stop)
                default:
                    break
                }
                return
            }
            guard let feature = annotation as? MKMapFeatureAnnotation else { return }
            mapView.deselectAnnotation(feature, animated: false)
            parent.onFeature(feature)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
            if annotation is MKUserLocation {
                guard !parent.navigationActive else { return nil }
                let view = mapView.dequeueReusableAnnotationView(withIdentifier: UserLocationConeAnnotationView.reuseIdentifier)
                    as? UserLocationConeAnnotationView
                    ?? UserLocationConeAnnotationView(annotation: annotation,
                                                      reuseIdentifier: UserLocationConeAnnotationView.reuseIdentifier)
                view.annotation = annotation
                userLocationView = view
                view.updateLocation(mapView.userLocation.location, mapView: mapView)
                view.updateHeading(parent.locationEngine?.latestHeading, mapHeading: mapView.camera.heading)
                return view
            }
            if let navPin = annotation as? NavigationMapPin {
                let view = NavigationMapPinView(annotation: navPin, reuseIdentifier: nil)
                view.rotate(relativeHeading: NavigationMath.delta(mapView.camera.heading, navPin.bearing))
                return view
            }
            if let result = annotation as? SearchResultAnnotation {
                return searchMarkers.view(for: result, on: mapView)
            }
            if let saved = annotation as? SavedPinAnnotation {
                return savedMarkers.view(for: saved, on: mapView)
            }
            if let cluster = annotation as? MKClusterAnnotation {
                if let radarView = routeOverlays.view(for: cluster, in: mapView) { return radarView }
                return searchMarkers.view(for: cluster, on: mapView)
            }
            if let marker = annotation as? RouteMarkerAnnotation { return routeOverlays.view(for: marker, in: mapView) }
            guard annotation is MKPointAnnotation else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "NovaPin", for: annotation)
            if let marker = view as? MKMarkerAnnotationView {
                let isOrigin = (annotation as AnyObject) === originPin
                marker.markerTintColor = isOrigin ? NovaPalette.route : SearchMapMarkers.selectedPinTint
                marker.glyphImage = isOrigin
                    ? UIImage(systemName: "ruler")
                    : UIImage(systemName: "mappin", withConfiguration: UIImage.SymbolConfiguration(pointSize: 19, weight: .bold))
                marker.glyphTintColor = .white
                marker.displayPriority = .required
                marker.zPriority = .max
                marker.titleVisibility = isOrigin ? .adaptive : .visible
            }
            return view
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
            if let route = routeOverlays.renderer(for: overlay) { return route }
            guard let line = overlay as? MKGeodesicPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let renderer = MKPolylineRenderer(polyline: line)
            renderer.strokeColor = NovaPalette.route
            renderer.lineWidth = 3
            renderer.lineDashPattern = [8, 5]
            return renderer
        }

        func mapView(_ mapView: MKMapView, didUpdate userLocation: MKUserLocation) {
            userLocationView?.updateLocation(userLocation.location, mapView: mapView)
            guard let fix = userLocation.location, fix.horizontalAccuracy >= 0,
                  abs(fix.timestamp.timeIntervalSinceNow) < 20 else { return }
            if parent.showLocation {
                parent.engine.latestFix = fix
                if parent.awaitingRoutingFix && parent.engine.routingLocation() != nil {
                    Task { @MainActor [weak self] in self?.parent.onRoutingFix() }
                }
            }
            let shouldUpdate = !parent.engine.hasLocation || parent.engine.locationFailed
            if shouldUpdate {
                Task { @MainActor [weak self] in
                    guard let self, self.parent.showLocation else { return }
                    self.parent.engine.hasLocation = true
                    self.parent.engine.locationFailed = false
                    if !self.parent.navigationActive && !self.parent.planningRoute,
                       let point = GeoPoint(coordinate: fix.coordinate) {
                        self.parent.engine.centerOnInitialLocationIfNeeded(point)
                    }
                }
            }

            guard parent.engine.tracking == .course, fix.horizontalAccuracy <= 100,
                  fix.timestamp != previousCourseTimestamp else { return }
            previousCourseTimestamp = fix.timestamp
            let camera = mapView.camera
            camera.centerCoordinate = fix.coordinate
            if fix.speed >= 2, fix.course >= 0 {
                camera.heading = fix.course
            }
            let distance = min(3_500, max(620, 620 + max(0, fix.speed) * 55))
            if abs(camera.centerCoordinateDistance - distance) > 90 {
                camera.centerCoordinateDistance = distance
            }
            mapView.setCamera(camera, animated: !UIAccessibility.isReduceMotionEnabled)
        }

        func mapView(_ mapView: MKMapView, didFailToLocateUserWithError error: any Error) {
            userLocationView?.updateLocation(nil, mapView: mapView)
            Diagnostics.location.debug("Location unavailable, error code \((error as NSError).code, privacy: .public)")
            Task { @MainActor [weak self] in
                guard let self, self.parent.showLocation else { return }
                self.parent.engine.hasLocation = false
                self.parent.engine.locationFailed = true
                self.parent.engine.latestFix = nil
            }
        }

        func updateRouteCamera(on map: MKMapView, request: RouteCameraRequest?) {
            guard let request, lastRouteCamera != request.id else { return }
            lastRouteCamera = request.id
            routeCameraTask?.cancel()
            routeCameraTask = Task { @MainActor [weak self, weak map] in
                guard let self, let map, !Task.isCancelled, self.parent.routeCamera?.id == request.id else { return }
                guard self.parent.cameraAuthority?.permits(.routePlanning) ?? true else { return }
                map.layoutIfNeeded()
                RouteCameraController.apply(request, to: map)
            }
        }

        func noteSearchCameraInteraction() {
            searchCameraUserMoved = true
            searchCameraTask?.cancel()
        }

        func syncSearchBatch(_ batchID: UUID?) {
            guard lastSearchBatchID != batchID else { return }
            lastSearchBatchID = batchID
            lastSearchCamera = nil
            lastSearchCameraLayout = nil
            lastSearchRevealLayout = nil
            searchLayoutRefitsRemaining = 0
            searchCameraUserMoved = false
        }

        func updateSearchCamera(on map: MKMapView, decision: SearchCameraDecision?) {
            guard let decision else {
                if parent.searchPlaces.isEmpty {
                    lastSearchCamera = nil
                    lastSearchCameraLayout = nil
                    lastSearchRevealLayout = nil
                    searchLayoutRefitsRemaining = 0
                    searchCameraUserMoved = false
                }
                searchCameraTask?.cancel()
                return
            }
            let layout = "\(Int(map.layoutMargins.top.rounded()))|\(Int(map.layoutMargins.bottom.rounded()))|\(Int(map.safeAreaInsets.top.rounded()))|\(Int(map.safeAreaInsets.bottom.rounded()))"
            let isNewDecision = lastSearchCamera != decision.id
            if isNewDecision {
                lastSearchCamera = decision.id
                lastSearchCameraLayout = layout
                searchLayoutRefitsRemaining = 1
                searchCameraUserMoved = false
                lastSearchRevealLayout = nil
            } else if lastSearchCameraLayout != layout {
                // The panel settled after the first write. Re-apply the same bounded decision once
                // with the final unobstructed area; this is the only layout-driven camera correction.
                lastSearchCameraLayout = layout
                guard searchLayoutRefitsRemaining > 0, !searchCameraUserMoved else { return }
                searchLayoutRefitsRemaining -= 1
            } else {
                return
            }
            searchCameraTask?.cancel()
            guard decision.strategy != .keepCurrent else { return }
            let token = parent.cameraAuthority?.token()
            let animated = isNewDecision && !UIAccessibility.isReduceMotionEnabled
            searchCameraTask = Task { @MainActor [weak self, weak map] in
                guard let self, let map, !Task.isCancelled, !self.searchCameraUserMoved,
                      self.parent.searchCameraDecision?.id == decision.id else { return }
                if let authority = self.parent.cameraAuthority {
                    guard authority.isCurrent(token ?? UUID(), for: .searchResults) else { return }
                }
                map.layoutIfNeeded()
                SearchCameraController.apply(decision, to: map, animated: animated)
                self.verifyRenderedSpan(decision: decision, token: token, on: map)
            }
        }

        /// Pan-only, one-shot correction for the `.keepCurrent` search decisions: if every result is
        /// behind the sheet, move the map just enough to expose the highest-priority result without
        /// changing zoom. New search decisions and manual gestures reset the guard.
        func revealSearchResultsIfNeeded(
            on map: MKMapView,
            points: [GeoPoint],
            selected: GeoPoint?,
            authority: MapCameraCoordinator?
        ) {
            guard !points.isEmpty, !searchCameraUserMoved else { return }
            guard authority?.permits(.searchResults) ?? true else { return }
            let layout = "\(lastSearchBatchID?.uuidString ?? "none")|\(Int(map.layoutMargins.top.rounded()))|\(Int(map.layoutMargins.bottom.rounded()))"
            guard lastSearchRevealLayout != layout else { return }
            lastSearchRevealLayout = layout
            let token = authority?.token()
            Task { @MainActor [weak self, weak map] in
                guard let self, let map, !self.searchCameraUserMoved else { return }
                if let authority = self.parent.cameraAuthority {
                    guard authority.isCurrent(token ?? UUID(), for: .searchResults) else { return }
                }
                map.layoutIfNeeded()
                _ = SearchCameraController.revealSearchResults(
                    points: points,
                    selected: selected,
                    on: map,
                    animated: !UIAccessibility.isReduceMotionEnabled
                )
            }
        }

        /// Q4: the camera cap must apply to what the user actually sees. The pre-compensated
        /// `SearchCameraController.apply` normally lands inside the band; this reads the resulting
        /// region and performs at most one corrective move if MapKit still produced a wider view.
        private func verifyRenderedSpan(decision: SearchCameraDecision, token: UUID?, on map: MKMapView) {
            guard let maximum = decision.maximumSpanMeters else { return }
            guard let authority = parent.cameraAuthority else { return }
            let rendered = MapCameraCoordinator.visibleSpanMeters(of: map.region)
            authority.recordRenderedSpan(rendered, requested: maximum)
            guard rendered > maximum * 1.08 else { return }
            guard authority.isCurrent(token ?? UUID(), for: .searchResults) else { return }
            searchCameraTask?.cancel()
            SearchCameraController.apply(decision, to: map,
                                         animated: false,
                                         maximumSpanOverrideMeters: maximum)
        }

        func updateSelection(on map: MKMapView, selection: MapSelection?, origin: GeoPoint?) {
            guard selectionID != selection?.id || originPoint != origin else { return }
            if let selectionPin { map.removeAnnotation(selectionPin) }
            if let originPin { map.removeAnnotation(originPin) }
            if let measurementLine { map.removeOverlay(measurementLine) }
            selectionPin = nil
            originPin = nil
            measurementLine = nil
            selectionID = selection?.id
            originPoint = origin

            if let selection, selection.point != origin {
                let pin = MKPointAnnotation()
                pin.coordinate = selection.point.coordinate
                pin.title = selection.title
                selectionPin = pin
                map.addAnnotation(pin)
            }
            if let origin {
                let pin = MKPointAnnotation()
                pin.coordinate = origin.coordinate
                pin.title = String(localized: "Measurement start")
                originPin = pin
                map.addAnnotation(pin)
            }
            if let origin, let target = selection?.point, origin != target {
                let coordinates = [origin.coordinate, target.coordinate]
                let line = MKGeodesicPolyline(coordinates: coordinates, count: coordinates.count)
                measurementLine = line
                map.addOverlay(line, level: .aboveRoads)
            }
        }
    }
}

private final class ViewportMapView: MKMapView {
    var onResize: ((MKMapView) -> Void)?
    private var previousSize = CGSize.zero

    override func layoutSubviews() {
        super.layoutSubviews()
        let size = bounds.size
        guard abs(size.width - previousSize.width) > 4 || abs(size.height - previousSize.height) > 4 else { return }
        previousSize = size
        onResize?(self)
    }
}
