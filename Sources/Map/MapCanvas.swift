import MapKit
import OSLog
import SwiftUI

struct MapCanvas: UIViewRepresentable {
    let engine: MapEngine
    let settings: MapSettings
    let showLocation: Bool
    var onDrop: (GeoPoint) -> Void
    var onFeature: (MKMapFeatureAnnotation) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsCompass = false
        map.selectableMapFeatures = [.pointsOfInterest]
        map.setRegion(engine.region, animated: false)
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
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self

        let terrain = settings.terrain || engine.isPitched
        if coordinator.lastStyle != settings.style || coordinator.lastTerrain != terrain {
            coordinator.lastStyle = settings.style
            coordinator.lastTerrain = terrain
            let elevation: MKMapConfiguration.ElevationStyle = terrain ? .realistic : .flat
            switch settings.style {
            case .standard: map.preferredConfiguration = MKStandardMapConfiguration(elevationStyle: elevation)
            case .satellite: map.preferredConfiguration = MKImageryMapConfiguration(elevationStyle: elevation)
            case .hybrid: map.preferredConfiguration = MKHybridMapConfiguration(elevationStyle: elevation)
            }
        }
        if map.showsTraffic != settings.traffic { map.showsTraffic = settings.traffic }
        if map.showsUserLocation != showLocation { map.showsUserLocation = showLocation }
        if map.isPitchEnabled != engine.isPitched { map.isPitchEnabled = engine.isPitched }

        let nativeMode = showLocation ? engine.tracking.nativeMode : .none
        if map.userTrackingMode != nativeMode { map.setUserTrackingMode(nativeMode, animated: true) }

        if let command = engine.command, coordinator.lastCommand != command.id {
            coordinator.lastCommand = command.id
            let camera = map.camera
            switch command.action {
            case .north:
                camera.heading = 0
            case let .focus(point):
                camera.centerCoordinate = point.coordinate
                camera.centerCoordinateDistance = 1_500
            case let .pitch(enabled):
                if enabled { camera.centerCoordinateDistance = min(camera.centerCoordinateDistance, 4_000) }
                camera.pitch = enabled ? 55 : 0
            }
            map.setCamera(camera, animated: !UIAccessibility.isReduceMotionEnabled)
        }

        coordinator.updateSelection(on: map, selection: engine.selection, origin: engine.measurementOrigin)
    }

    @MainActor
    final class Coordinator: NSObject, MKMapViewDelegate, UIGestureRecognizerDelegate {
        var parent: MapCanvas
        var lastStyle: MapStyle?
        var lastTerrain: Bool?
        var lastCommand: UUID?
        private var selectionID: UUID?
        private var selectionPin: MKPointAnnotation?
        private var originPoint: GeoPoint?
        private var originPin: MKPointAnnotation?
        private var measurementLine: MKGeodesicPolyline?
        private var previousCourseTimestamp: Date?
        private var pendingCameraUpdate = false

        init(_ parent: MapCanvas) { self.parent = parent }

        @objc func dropPin(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let map = gesture.view as? MKMapView else { return }
            let coordinate = map.convert(gesture.location(in: map), toCoordinateFrom: map)
            if let point = GeoPoint(coordinate: coordinate) { parent.onDrop(point) }
        }

        @objc func manualPan(_ gesture: UIPanGestureRecognizer) {
            if gesture.state == .began, parent.engine.tracking != .off {
                parent.engine.tracking = .off
            }
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool { true }

        func mapViewDidChangeVisibleRegion(_ mapView: MKMapView) {
            parent.engine.region = mapView.region
            guard !pendingCameraUpdate else { return }
            pendingCameraUpdate = true
            Task { @MainActor [weak self, weak mapView] in
                guard let self else { return }
                self.pendingCameraUpdate = false
                if let mapView { self.parent.engine.updateHeading(mapView.camera.heading) }
            }
        }

        func mapView(_ mapView: MKMapView, didSelect annotation: any MKAnnotation) {
            guard let feature = annotation as? MKMapFeatureAnnotation else { return }
            mapView.deselectAnnotation(feature, animated: false)
            parent.onFeature(feature)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: any MKAnnotation) -> MKAnnotationView? {
            guard annotation is MKPointAnnotation else { return nil }
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: "NovaPin", for: annotation)
            if let marker = view as? MKMarkerAnnotationView {
                marker.markerTintColor = UIColor(red: 0.02, green: 0.38, blue: 0.36, alpha: 1)
                marker.glyphImage = (annotation as AnyObject) === originPin ? UIImage(systemName: "ruler") : nil
                marker.titleVisibility = .adaptive
            }
            return view
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: any MKOverlay) -> MKOverlayRenderer {
            guard let line = overlay as? MKGeodesicPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let renderer = MKPolylineRenderer(polyline: line)
            renderer.strokeColor = UIColor(red: 0.02, green: 0.38, blue: 0.36, alpha: 1)
            renderer.lineWidth = 3
            renderer.lineDashPattern = [8, 5]
            return renderer
        }

        func mapView(_ mapView: MKMapView, didUpdate userLocation: MKUserLocation) {
            guard let fix = userLocation.location, fix.horizontalAccuracy >= 0,
                  abs(fix.timestamp.timeIntervalSinceNow) < 20 else { return }
            let shouldUpdate = !parent.engine.hasLocation || parent.engine.locationFailed
            if shouldUpdate {
                Task { @MainActor [weak self] in
                    guard let self, self.parent.showLocation else { return }
                    self.parent.engine.hasLocation = true
                    self.parent.engine.locationFailed = false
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
            Diagnostics.location.debug("Location unavailable, error code \((error as NSError).code, privacy: .public)")
            Task { @MainActor [weak self] in
                guard let self, self.parent.showLocation else { return }
                self.parent.engine.hasLocation = false
                self.parent.engine.locationFailed = true
            }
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
