import MapKit
import SwiftUI

/// The map of one concrete trip.
///
/// It draws the exact path of the trip in the line colour, the stops as small markers and
/// the selected boarding stop as the highlighted one. When the provider does not publish the
/// exact path, only the verified stop points are shown and the missing geometry is stated
/// instead of drawing a guessed straight line.
struct TransitTripRouteMap: View {
    let detail: TransitTripDetails
    let departure: TransitDeparture
    let lineColor: UIColor

    @State private var showsWholeRoute = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TransitTripRouteCanvas(detail: detail, departure: departure,
                                   lineColor: lineColor, fitWholeRoute: showsWholeRoute)
                .frame(height: 220)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .accessibilityIdentifier("transitTripRouteMap")

            Button {
                showsWholeRoute.toggle()
            } label: {
                Label(showsWholeRoute ? LocalizedStringKey("Show the selected part")
                                     : LocalizedStringKey("Show the whole route"),
                      systemImage: "arrow.up.left.and.arrow.down.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NovaPalette.accent)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("transitTripWholeRoute")

            if !detail.hasExactGeometry {
                Label("The exact route is not available", systemImage: "map")
                    .font(.footnote)
                    .foregroundStyle(NovaPalette.textSecondary)
                    .accessibilityIdentifier("transitTripGeometryMissing")
            }
        }
    }
}

/// The map canvas of one concrete trip.
private struct TransitTripRouteCanvas: UIViewRepresentable {
    let detail: TransitTripDetails
    let departure: TransitDeparture
    let lineColor: UIColor
    let fitWholeRoute: Bool

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.isRotateEnabled = false
        map.showsCompass = false
        map.pointOfInterestFilter = .excludingAll
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.apply(detail: detail, departure: departure, lineColor: lineColor,
                                  fitWholeRoute: fitWholeRoute, to: map)
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        private var fingerprint = -1
        private var hasFitted = false
        private var lastFitWholeRoute = false
        private var lineColor: UIColor = .systemBlue

        func apply(detail: TransitTripDetails, departure: TransitDeparture, lineColor: UIColor,
                   fitWholeRoute: Bool, to map: MKMapView) {
            self.lineColor = lineColor
            let newFingerprint = detail.segments.count * 1_000_003
                + detail.stopCalls.count * 101
                + detail.routeGeometry.count
            let changed = newFingerprint != fingerprint
            let fitChanged = fitWholeRoute != lastFitWholeRoute
            lastFitWholeRoute = fitWholeRoute

            if changed {
                fingerprint = newFingerprint
                map.removeOverlays(map.overlays)
                map.removeAnnotations(map.annotations)
                let route = detail.routeGeometry
                if route.count >= 2 {
                    map.addOverlay(MKPolyline(coordinates: route.map(\.coordinate), count: route.count))
                }
                for call in detail.stopCalls {
                    guard let point = call.point else { continue }
                    let annotation = TransitStopAnnotation()
                    annotation.coordinate = point.coordinate
                    annotation.title = call.name
                    annotation.isSelected = Self.isSelected(call, departure: departure)
                    map.addAnnotation(annotation)
                }
            }

            // The camera is only fitted once and on an explicit request, so a manual pan of
            // the user is preserved.
            if changed || !hasFitted || fitChanged {
                fit(map: map, detail: detail, departure: departure, whole: fitWholeRoute)
                hasFitted = true
            }
        }

        /// The boarding stop is identified by the stop identity and the planned time, so a
        /// circular line is not confused with another ride.
        static func isSelected(_ call: TransitTripCall, departure: TransitDeparture) -> Bool {
            guard call.stopID == departure.stopID else { return false }
            if let scheduled = call.scheduledDeparture, scheduled == departure.scheduled { return true }
            if let scheduled = call.scheduledArrival, scheduled == departure.scheduled { return true }
            return false
        }

        private func fit(map: MKMapView, detail: TransitTripDetails,
                         departure: TransitDeparture, whole: Bool) {
            if whole, let polyline = map.overlays.first as? MKPolyline {
                map.setVisibleMapRect(polyline.boundingMapRect,
                                      edgePadding: UIEdgeInsets(top: 48, left: 48, bottom: 48, right: 48),
                                      animated: false)
                return
            }
            let annotations = map.annotations.compactMap { $0 as? TransitStopAnnotation }
            let selected = annotations.first { $0.isSelected }
            let tail: [TransitStopAnnotation]
            if whole {
                tail = annotations
            } else if let selected, let index = annotations.firstIndex(of: selected) {
                tail = Array(annotations[index...])
            } else {
                tail = annotations
            }
            if tail.isEmpty {
                map.showAnnotations(map.annotations, animated: false)
            } else {
                map.showAnnotations(tail, animated: false)
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let polyline = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let renderer = MKPolylineRenderer(polyline: polyline)
            renderer.strokeColor = lineColor
            renderer.lineWidth = 5
            renderer.lineCap = .round
            renderer.lineJoin = .round
            return renderer
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let stop = annotation as? TransitStopAnnotation else { return nil }
            let identifier = "transitTripStop"
            let view = (mapView.dequeueReusableAnnotationView(withIdentifier: identifier) as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: stop, reuseIdentifier: identifier)
            view.annotation = stop
            view.canShowCallout = true
            view.glyphImage = UIImage(systemName: "circle.fill")
            view.markerTintColor = stop.isSelected ? lineColor : .systemGray
            return view
        }
    }
}

/// A stop of one concrete trip on the trip map.
private final class TransitStopAnnotation: MKPointAnnotation {
    var isSelected = false
}
