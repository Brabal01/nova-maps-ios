import MapKit
import UIKit

final class SearchResultAnnotation: NSObject, MKAnnotation {
    let place: PlaceResult
    var coordinate: CLLocationCoordinate2D { place.point.coordinate }
    var title: String? { place.title }

    init(place: PlaceResult) { self.place = place }
}

@MainActor
final class SearchMapMarkers {
    private var markers: [UUID: SearchResultAnnotation] = [:]
    private var selection: UUID?
    private static let reuseID = "NovaSearchResult"

    func update(on map: MKMapView, results: [PlaceResult], selected: UUID?) {
        let ids = Set(results.map(\.id))
        let removed = Set(markers.keys).subtracting(ids)
        if !removed.isEmpty { map.removeAnnotations(removed.compactMap { markers.removeValue(forKey: $0) }) }

        let oldSelection = selection
        selection = selected
        if oldSelection != selected {
            for id in [oldSelection, selected].compactMap({ $0 }) {
                // Detach changed markers so MapKit can reevaluate their cluster membership.
                if let marker = markers.removeValue(forKey: id) { map.removeAnnotation(marker) }
            }
        }

        let added = results.filter { markers[$0.id] == nil }.map { place in
            let annotation = SearchResultAnnotation(place: place)
            markers[place.id] = annotation
            return annotation
        }
        if !added.isEmpty { map.addAnnotations(added) }
    }

    func view(for annotation: SearchResultAnnotation, on map: MKMapView) -> MKMarkerAnnotationView {
        let view = map.dequeueReusableAnnotationView(withIdentifier: Self.reuseID) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: Self.reuseID)
        view.annotation = annotation
        let isSelected = selection == annotation.place.id
        view.markerTintColor = annotation.place.category?.markerTint ?? (isSelected ? NovaPalette.route : .systemGray)
        view.glyphImage = UIImage(systemName: annotation.place.symbol)
        view.displayPriority = isSelected ? .required : .defaultHigh
        view.collisionMode = .circle
        view.clusteringIdentifier = isSelected ? nil : "nova-search"
        view.titleVisibility = isSelected ? .visible : .adaptive
        view.isAccessibilityElement = true
        view.accessibilityLabel = annotation.place.title
        view.accessibilityIdentifier = "searchPlaceMarker"
        view.accessibilityTraits.insert(.button)
        if isSelected { view.accessibilityTraits.insert(.selected) }
        else { view.accessibilityTraits.remove(.selected) }
        return view
    }
}
