import MapKit
import UIKit

final class SearchResultAnnotation: NSObject, MKAnnotation {
    let place: PlaceResult
    var coordinate: CLLocationCoordinate2D { place.point.coordinate }
    var title: String? { place.title }

    init(place: PlaceResult) { self.place = place }
}

final class SavedPinAnnotation: NSObject, MKAnnotation {
    let pin: SavedPin
    let colorHex: String
    let icon: String
    let coordinate: CLLocationCoordinate2D
    var title: String? { pin.name.isEmpty ? nil : pin.name }

    init(pin: SavedPin, coordinate: GeoPoint, colorHex: String, icon: String) {
        self.pin = pin
        self.coordinate = coordinate.coordinate
        self.colorHex = colorHex
        self.icon = icon
        super.init()
    }
}

@MainActor
final class SearchMapMarkers {
    private var markers: [UUID: SearchResultAnnotation] = [:]
    private var selection: UUID?
    private static let reuseID = "NovaSearchResult"
    private static let clusterReuseID = "NovaSearchCluster"

    func update(on map: MKMapView, results: [PlaceResult], selected: UUID?) {
        // Adaptive POI density based on map zoom span while always retaining the selected POI.
        let maxVisible = Self.adaptiveLimit(for: map.region.span.latitudeDelta)
        var visibleResults = Array(results.prefix(maxVisible))
        if let selected,
           !visibleResults.contains(where: { $0.id == selected }),
           let selectedPlace = results.first(where: { $0.id == selected }) {
            visibleResults.append(selectedPlace)
        }

        let ids = Set(visibleResults.map(\.id))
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

        let added = visibleResults.filter { markers[$0.id] == nil }.map { place in
            let annotation = SearchResultAnnotation(place: place)
            markers[place.id] = annotation
            return annotation
        }
        if !added.isEmpty { map.addAnnotations(added) }
    }

    private static func adaptiveLimit(for latitudeDelta: CLLocationDegrees) -> Int {
        if latitudeDelta > 1.5 { return 12 }
        if latitudeDelta > 0.35 { return 20 }
        return 40
    }

    /// Prominent Google-Maps-inspired crimson red tint for the actively selected place pin.
    static let selectedPinTint = UIColor(red: 0.918, green: 0.263, blue: 0.208, alpha: 1.0) // #EA4335

    func view(for annotation: SearchResultAnnotation, on map: MKMapView) -> MKMarkerAnnotationView {
        let view = map.dequeueReusableAnnotationView(withIdentifier: Self.reuseID) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: Self.reuseID)
        view.annotation = annotation
        let isSelected = selection == annotation.place.id
        view.markerTintColor = isSelected
            ? Self.selectedPinTint
            : (annotation.place.category?.markerTint ?? .systemGray)
        view.glyphImage = UIImage(systemName: annotation.place.symbol,
                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: isSelected ? 20 : 14,
                                                                                 weight: isSelected ? .bold : .semibold))
        view.glyphTintColor = .white
        view.displayPriority = isSelected ? .required : .defaultHigh
        view.zPriority = isSelected ? .max : .defaultUnselected
        view.collisionMode = .circle
        view.clusteringIdentifier = isSelected ? nil : "nova-search"
        view.titleVisibility = isSelected ? .visible : .adaptive
        view.transform = isSelected ? CGAffineTransform(scaleX: 1.16, y: 1.16) : .identity
        view.isAccessibilityElement = true
        view.accessibilityLabel = annotation.place.title
        view.accessibilityIdentifier = isSelected ? "selectedSearchPlaceMarker" : "searchPlaceMarker"
        view.accessibilityTraits.insert(.button)
        if isSelected { view.accessibilityTraits.insert(.selected) }
        else { view.accessibilityTraits.remove(.selected) }
        return view
    }

    func view(for cluster: MKClusterAnnotation, on map: MKMapView) -> MKMarkerAnnotationView {
        let view = map.dequeueReusableAnnotationView(withIdentifier: Self.clusterReuseID) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: cluster, reuseIdentifier: Self.clusterReuseID)
        view.annotation = cluster
        let places = cluster.memberAnnotations.compactMap { ($0 as? SearchResultAnnotation)?.place }
        if !places.isEmpty {
            let category = places.first?.category
            let sharedCategory = places.allSatisfy { $0.category == category } ? category : nil
            view.markerTintColor = sharedCategory?.markerTint ?? NovaPalette.route
        } else {
            let saved = cluster.memberAnnotations.compactMap { $0 as? SavedPinAnnotation }
            let sharedHex = saved.first?.colorHex
            let sameColor = sharedHex != nil && saved.allSatisfy { $0.colorHex == sharedHex }
            view.markerTintColor = (sameColor ? sharedHex.flatMap(RouteOverlayManager.color(fromHex:)) : nil) ?? .systemOrange
        }
        view.glyphText = cluster.memberAnnotations.count.formatted()
        view.displayPriority = .required
        view.collisionMode = .circle
        view.titleVisibility = .hidden
        view.isAccessibilityElement = true
        view.accessibilityLabel = String(localized: "Group of \(cluster.memberAnnotations.count) places")
        view.accessibilityTraits.insert(.button)
        return view
    }
}

@MainActor
final class SavedMapMarkers {
    private var markers: [UUID: SavedPinAnnotation] = [:]
    private var signatures: [UUID: String] = [:]
    private static let reuseID = "NovaSavedPin"

    func update(on map: MKMapView, pins: [SavedPin], collections: [SavedCollection], visible: Bool) {
        guard visible else {
            if !markers.isEmpty {
                map.removeAnnotations(Array(markers.values))
                markers.removeAll()
                signatures.removeAll()
            }
            return
        }

        let collectionsByID = Dictionary(collections.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var desired: [(SavedPin, GeoPoint, String, String, String)] = []
        for pin in pins {
            guard let point = pin.resolvedCoordinate else { continue }
            let colorHex: String
            let icon: String
            if let collectionID = pin.collectionID, let collection = collectionsByID[collectionID] {
                guard collection.isVisibleOnMap else { continue }
                colorHex = collection.colorHex
                icon = collection.icon
            } else if pin.role == .home {
                colorHex = "0A84FF"
                icon = "house.fill"
            } else if pin.role == .work {
                colorHex = "AF52DE"
                icon = "briefcase.fill"
            } else {
                continue
            }
            let sig = "\(pin.name)|\(colorHex)|\(icon)|\(point.latitude)|\(point.longitude)"
            desired.append((pin, point, colorHex, icon, sig))
        }

        let desiredIDs = Set(desired.map(\.0.id))
        let removedIDs = Set(markers.keys).subtracting(desiredIDs)
        if !removedIDs.isEmpty {
            map.removeAnnotations(removedIDs.compactMap { markers.removeValue(forKey: $0) })
            for id in removedIDs { signatures.removeValue(forKey: id) }
        }

        var toAdd: [SavedPinAnnotation] = []
        for (pin, point, colorHex, icon, sig) in desired {
            if signatures[pin.id] == sig, markers[pin.id] != nil { continue }
            if let existing = markers.removeValue(forKey: pin.id) {
                map.removeAnnotation(existing)
            }
            let annotation = SavedPinAnnotation(pin: pin, coordinate: point, colorHex: colorHex, icon: icon)
            markers[pin.id] = annotation
            signatures[pin.id] = sig
            toAdd.append(annotation)
        }
        if !toAdd.isEmpty { map.addAnnotations(toAdd) }
    }

    func view(for annotation: SavedPinAnnotation, on map: MKMapView) -> MKMarkerAnnotationView {
        let view = map.dequeueReusableAnnotationView(withIdentifier: Self.reuseID) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: Self.reuseID)
        view.annotation = annotation
        view.markerTintColor = RouteOverlayManager.color(fromHex: annotation.colorHex) ?? NovaPalette.route
        view.glyphImage = UIImage(systemName: annotation.icon,
                                  withConfiguration: UIImage.SymbolConfiguration(pointSize: 14, weight: .semibold))
        view.displayPriority = .defaultLow
        view.collisionMode = .circle
        view.clusteringIdentifier = "nova-saved"
        view.titleVisibility = .adaptive
        view.isAccessibilityElement = true
        view.accessibilityLabel = annotation.pin.name
        view.accessibilityIdentifier = "savedPlaceMarker"
        view.accessibilityTraits.insert(.button)
        return view
    }
}
