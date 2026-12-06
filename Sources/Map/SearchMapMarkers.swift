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

/// Pure, testable spatial selection, screen-space collision-aware label placement,
/// and cluster-tap resolution for Search Results on Map 3.0.
enum SearchMapMarkerLayout {
    enum ClusterTapAction: Equatable {
        case zoom(MKCoordinateRegion)
        case showList

        static func == (lhs: Self, rhs: Self) -> Bool {
            switch (lhs, rhs) {
            case (.showList, .showList): return true
            case let (.zoom(a), .zoom(b)):
                return abs(a.center.latitude - b.center.latitude) < 1e-6 &&
                    abs(a.center.longitude - b.center.longitude) < 1e-6 &&
                    abs(a.span.latitudeDelta - b.span.latitudeDelta) < 1e-6 &&
                    abs(a.span.longitudeDelta - b.span.longitudeDelta) < 1e-6
            default: return false
            }
        }
    }

    struct LabelCandidate: Sendable {
        let id: UUID
        let screenPoint: CGPoint
        let priority: Int
        let isSelected: Bool
        var estimatedWidth: CGFloat = 0

        init(id: UUID, screenPoint: CGPoint, priority: Int, isSelected: Bool,
             estimatedWidth: CGFloat = 0) {
            self.id = id
            self.screenPoint = screenPoint
            self.priority = priority
            self.isSelected = isSelected
            self.estimatedWidth = estimatedWidth
        }
    }

    /// Screen-space area that is not covered by the top chrome or the bottom results panel.
    /// Kept pure so marker selection, label collision and camera correction share one definition.
    static func usableMapRect(
        viewportSize: CGSize,
        topInset: CGFloat = 12,
        bottomInset: CGFloat = 12,
        horizontalInset: CGFloat = 8
    ) -> CGRect {
        let width = max(40, viewportSize.width - horizontalInset * 2)
        let top = max(0, min(viewportSize.height - 80, topInset))
        let bottom = max(0, min(viewportSize.height - top - 80, bottomInset))
        let height = max(40, viewportSize.height - top - bottom)
        return CGRect(x: horizontalInset, y: top, width: width, height: height)
    }

    static func estimatedLabelWidth(for title: String?, viewportWidth: CGFloat) -> CGFloat {
        let maximum = min(190, max(96, viewportWidth * 0.52))
        guard let title, !title.isEmpty else { return min(118, maximum) }
        // SF body label + marker padding. Deliberately conservative so two labels never touch.
        let estimate = CGFloat(title.count) * 7.1 + 20
        return min(maximum, max(64, estimate))
    }

    /// Selects results relevant to the current usable viewport (1.25x margin for smooth panning),
    /// always preserving the selected pin even if outside the initial cap.
    ///
    /// `screenPoints` and `usableRect` are optional so the pure geometry tests keep working without
    /// an `MKMapView`. Production passes real screen-space data, which is what prevents accepted
    /// markers from being placed behind the results sheet.
    static func selectVisible(
        results: [PlaceResult],
        selectedID: UUID?,
        region: MKCoordinateRegion,
        viewportSize: CGSize,
        screenPoints: [UUID: CGPoint] = [:],
        usableRect: CGRect? = nil
    ) -> [PlaceResult] {
        guard !results.isEmpty else { return [] }
        let usable = usableRect ?? usableMapRect(viewportSize: viewportSize)
        let area = max(1, usable.width * usable.height)
        let screenFactor = min(1.35, max(0.75, area / (390.0 * 700.0)))
        let baseLimit: Int = if region.span.latitudeDelta > 1.5 {
            24
        } else if region.span.latitudeDelta > 0.35 {
            36
        } else {
            54
        }
        let maxVisible = max(10, Int((Double(baseLimit) * screenFactor).rounded()))
        let center = GeoPoint(coordinate: region.center)
        let usableCenter = CGPoint(x: usable.midX, y: usable.midY)
        let revealRect = usable.insetBy(dx: -18, dy: -18)

        // Prioritize results currently inside the visible (unobstructed) area so panning reveals
        // loaded batch results and newly revealed results outside the sheet are not ignored.
        let indexed = results.enumerated().map { (index: $0.offset, place: $0.element) }
        let inViewport = indexed.filter { entry in
            if let point = screenPoints[entry.place.id], point.x.isFinite, point.y.isFinite {
                return revealRect.contains(point)
            }
            return SearchSpatialAnalyzer.contains(entry.place.point, in: region, marginFactor: 1.25)
        }

        let chosen: [PlaceResult]
        if !inViewport.isEmpty {
            let scored = inViewport.sorted { lhs, rhs in
                if let lPoint = screenPoints[lhs.place.id], let rPoint = screenPoints[rhs.place.id] {
                    let lDist = Double(hypot(lPoint.x - usableCenter.x, lPoint.y - usableCenter.y))
                    let rDist = Double(hypot(rPoint.x - usableCenter.x, rPoint.y - usableCenter.y))
                    let lScore = Double(lhs.index) * 180.0 + lDist * 1.4
                    let rScore = Double(rhs.index) * 180.0 + rDist * 1.4
                    return lScore < rScore
                }
                let lDist = center.map { lhs.place.point.distance(to: $0) } ?? 0
                let rDist = center.map { rhs.place.point.distance(to: $0) } ?? 0
                let lScore = Double(lhs.index) * 180.0 + lDist * 0.15
                let rScore = Double(rhs.index) * 180.0 + rDist * 0.15
                return lScore < rScore
            }
            chosen = Array(scored.prefix(maxVisible).map(\.place))
        } else {
            // If user panned away from all loaded results, keep a small orientation subset.
            chosen = Array(results.prefix(min(12, maxVisible)))
        }

        var visible = chosen
        if let selectedID,
           !visible.contains(where: { $0.id == selectedID }),
           let selectedPlace = results.first(where: { $0.id == selectedID }) {
            visible.append(selectedPlace)
        }
        return visible
    }

    /// Screen-space collision-aware label placement:
    /// - The selected pin ALWAYS gets a visible label when in the usable area.
    /// - Other relevant markers get `.visible` labels whenever their estimated label box fits
    ///   without overlapping higher-priority labels or UI chrome.
    static func assignVisibleLabels(
        candidates: [LabelCandidate],
        viewportSize: CGSize,
        usableRect: CGRect? = nil
    ) -> Set<UUID> {
        guard !candidates.isEmpty, viewportSize.width > 40, viewportSize.height > 40 else {
            return Set(candidates.filter(\.isSelected).map(\.id))
        }
        let usable = usableRect ?? usableMapRect(viewportSize: viewportSize, topInset: 12, bottomInset: 12)
        let fallbackWidth: CGFloat = min(118, max(88, viewportSize.width * 0.27))
        let labelHeight: CGFloat = 30
        let ordered = candidates.sorted { lhs, rhs in
            if lhs.isSelected != rhs.isSelected { return lhs.isSelected }
            return lhs.priority < rhs.priority
        }

        var accepted: Set<UUID> = []
        var occupied: [CGRect] = []
        occupied.reserveCapacity(min(24, ordered.count))

        for item in ordered {
            guard item.screenPoint.x.isFinite, item.screenPoint.y.isFinite else { continue }
            let width = item.estimatedWidth > 0
                ? min(max(64, item.estimatedWidth), max(120, usable.width - 16))
                : fallbackWidth
            let box = CGRect(
                x: item.screenPoint.x - width * 0.5,
                y: item.screenPoint.y - labelHeight * 0.5,
                width: width,
                height: labelHeight
            )
            if item.isSelected {
                accepted.insert(item.id)
                occupied.append(box.insetBy(dx: -6, dy: -4))
                continue
            }
            guard usable.contains(item.screenPoint) else { continue }
            let collides = occupied.contains { $0.intersects(box) }
            if !collides {
                accepted.insert(item.id)
                occupied.append(box.insetBy(dx: -4, dy: -3))
            }
        }
        return accepted
    }

    /// Decides whether tapping a cluster should smoothly zoom in or show a compact list
    /// (for same-building / co-located places where further zoom will not separate members).
    static func clusterTapAction(
        memberPoints: [GeoPoint],
        currentRegion: MKCoordinateRegion
    ) -> ClusterTapAction {
        guard memberPoints.count >= 2 else { return .showList }
        var maxSpread: Double = 0
        for i in memberPoints.indices {
            for j in (i + 1)..<memberPoints.count {
                maxSpread = max(maxSpread, memberPoints[i].distance(to: memberPoints[j]))
            }
        }
        // Co-located businesses (e.g. same building / mall) or already at street zoom -> show compact list!
        if maxSpread <= 35 || currentRegion.span.latitudeDelta <= 0.0025 {
            return .showList
        }

        let lats = memberPoints.map(\.latitude)
        let lons = memberPoints.map(\.longitude)
        guard let minLat = lats.min(), let maxLat = lats.max(),
              let minLon = lons.min(), let maxLon = lons.max() else { return .showList }

        let rawLatDelta = max(0.0028, (maxLat - minLat) * 1.6)
        let rawLonDelta = max(0.0032, (maxLon - minLon) * 1.6)
        // Never zoom OUT on cluster tap!
        let targetLatDelta = min(currentRegion.span.latitudeDelta * 0.72, rawLatDelta)
        let targetLonDelta = min(currentRegion.span.longitudeDelta * 0.72, rawLonDelta)

        let center = CLLocationCoordinate2D(latitude: (minLat + maxLat) * 0.5, longitude: (minLon + maxLon) * 0.5)
        let region = MKCoordinateRegion(
            center: center,
            span: MKCoordinateSpan(latitudeDelta: max(0.0022, targetLatDelta),
                                   longitudeDelta: max(0.0026, targetLonDelta))
        )
        guard let safe = MapGeometrySafety.sanitizedRegion(region) else { return .showList }
        return .zoom(safe)
    }
}

@MainActor
final class SearchMapMarkers {
    private struct MarkerSignature: Equatable {
        let title: String
        let lat: Double
        let lon: Double
        let category: PlaceCategory?
        let isSelected: Bool
        let showTitle: Bool
    }

    private struct LayoutCacheKey: Equatable {
        let resultIDs: [UUID]
        let selected: UUID?
        let centerLatQ: Int
        let centerLonQ: Int
        let spanLatQ: Int
        let spanLonQ: Int
        let widthQ: Int
        let heightQ: Int
        let topInsetQ: Int
        let bottomInsetQ: Int
    }

    private var markers: [UUID: SearchResultAnnotation] = [:]
    private var signatures: [UUID: MarkerSignature] = [:]
    private var visibleLabelIDs: Set<UUID> = []
    private var selection: UUID?
    private var lastLayoutKey: LayoutCacheKey?
    private static let reuseID = "NovaSearchResult"
    private static let clusterReuseID = "NovaSearchCluster"

    private(set) var visibleMarkerCount: Int = 0
    private(set) var lastUsableRect: CGRect = .zero
    private(set) var layoutPasses: Int = 0

    func update(on map: MKMapView, results: [PlaceResult], selected: UUID?,
                topInset: CGFloat = 12, bottomInset: CGFloat = 12) {
        let layoutKey = LayoutCacheKey(
            resultIDs: results.map(\.id),
            selected: selected,
            centerLatQ: Int((map.region.center.latitude * 10_000).rounded()),
            centerLonQ: Int((map.region.center.longitude * 10_000).rounded()),
            spanLatQ: Int((map.region.span.latitudeDelta * 10_000).rounded()),
            spanLonQ: Int((map.region.span.longitudeDelta * 10_000).rounded()),
            widthQ: Int(map.bounds.width.rounded()),
            heightQ: Int(map.bounds.height.rounded()),
            topInsetQ: Int(topInset.rounded()),
            bottomInsetQ: Int(bottomInset.rounded())
        )
        if layoutKey == lastLayoutKey {
            return
        }
        lastLayoutKey = layoutKey
        layoutPasses += 1
        let usableRect = SearchMapMarkerLayout.usableMapRect(
            viewportSize: map.bounds.size,
            topInset: topInset,
            bottomInset: bottomInset
        )
        lastUsableRect = usableRect
        let screenPoints: [UUID: CGPoint] = map.bounds.width > 40
            ? Dictionary(results.map { ($0.id, map.convert($0.point.coordinate, toPointTo: map)) },
                         uniquingKeysWith: { first, _ in first })
            : [:]

        let visibleResults = SearchMapMarkerLayout.selectVisible(
            results: results,
            selectedID: selected,
            region: map.region,
            viewportSize: map.bounds.size,
            screenPoints: screenPoints,
            usableRect: usableRect
        )

        // Compute screen-space collision-aware label visibility using the same usable area as the
        // camera correction, so a label is never accepted behind the results sheet.
        let labelCandidates: [SearchMapMarkerLayout.LabelCandidate] = visibleResults.enumerated().map { idx, place in
            SearchMapMarkerLayout.LabelCandidate(
                id: place.id,
                screenPoint: screenPoints[place.id] ?? .zero,
                priority: idx,
                isSelected: selected == place.id,
                estimatedWidth: SearchMapMarkerLayout.estimatedLabelWidth(
                    for: place.title,
                    viewportWidth: map.bounds.width
                )
            )
        }
        visibleLabelIDs = SearchMapMarkerLayout.assignVisibleLabels(
            candidates: labelCandidates,
            viewportSize: map.bounds.size,
            usableRect: usableRect
        )

        let ids = Set(visibleResults.map(\.id))
        let removed = Set(markers.keys).subtracting(ids)
        if !removed.isEmpty {
            map.removeAnnotations(removed.compactMap { markers.removeValue(forKey: $0) })
            for id in removed { signatures.removeValue(forKey: id) }
        }

        let oldSelection = selection
        selection = selected
        if oldSelection != selected {
            for id in [oldSelection, selected].compactMap({ $0 }) {
                // Detach only selection-changed markers so MapKit re-evaluates cluster membership cleanly.
                if let marker = markers.removeValue(forKey: id) {
                    map.removeAnnotation(marker)
                    signatures.removeValue(forKey: id)
                }
            }
        }

        var toAdd: [SearchResultAnnotation] = []
        for place in visibleResults {
            let isSelected = selected == place.id
            let showTitle = isSelected || visibleLabelIDs.contains(place.id)
            let sig = MarkerSignature(
                title: place.title,
                lat: place.point.latitude,
                lon: place.point.longitude,
                category: place.category,
                isSelected: isSelected,
                showTitle: showTitle
            )
            if let existing = markers[place.id] {
                if signatures[place.id] != sig {
                    let coordsChanged = existing.place.point != place.point || existing.place.title != place.title
                    if coordsChanged {
                        map.removeAnnotation(existing)
                        let fresh = SearchResultAnnotation(place: place)
                        markers[place.id] = fresh
                        signatures[place.id] = sig
                        toAdd.append(fresh)
                    } else {
                        signatures[place.id] = sig
                        if let view = map.view(for: existing) as? MKMarkerAnnotationView {
                            configure(view, for: existing, isSelected: isSelected, showTitle: showTitle)
                        }
                    }
                }
            } else {
                let annotation = SearchResultAnnotation(place: place)
                markers[place.id] = annotation
                signatures[place.id] = sig
                toAdd.append(annotation)
            }
        }
        if !toAdd.isEmpty { map.addAnnotations(toAdd) }
        visibleMarkerCount = markers.count
    }

    /// Prominent Google-Maps-inspired crimson red tint for the actively selected place pin.
    static let selectedPinTint = UIColor(red: 0.918, green: 0.263, blue: 0.208, alpha: 1.0) // #EA4335

    func view(for annotation: SearchResultAnnotation, on map: MKMapView) -> MKMarkerAnnotationView {
        let view = map.dequeueReusableAnnotationView(withIdentifier: Self.reuseID) as? MKMarkerAnnotationView
            ?? MKMarkerAnnotationView(annotation: annotation, reuseIdentifier: Self.reuseID)
        view.annotation = annotation
        let isSelected = selection == annotation.place.id
        let showTitle = isSelected || visibleLabelIDs.contains(annotation.place.id)
        configure(view, for: annotation, isSelected: isSelected, showTitle: showTitle)
        return view
    }

    private func configure(
        _ view: MKMarkerAnnotationView,
        for annotation: SearchResultAnnotation,
        isSelected: Bool,
        showTitle: Bool
    ) {
        view.markerTintColor = isSelected
            ? Self.selectedPinTint
            : (annotation.place.category?.markerTint ?? NovaPalette.route)
        view.glyphImage = UIImage(
            systemName: annotation.place.symbol,
            withConfiguration: UIImage.SymbolConfiguration(
                pointSize: isSelected ? 20 : (showTitle ? 15 : 13),
                weight: isSelected ? .bold : .semibold
            )
        )
        view.glyphTintColor = .white
        view.displayPriority = isSelected ? .required : (showTitle ? .defaultHigh : .defaultLow)
        view.zPriority = isSelected ? .max : (showTitle ? .defaultSelected : .defaultUnselected)
        view.collisionMode = .circle
        view.clusteringIdentifier = isSelected ? nil : "nova-search"
        // Only the labels accepted by the screen-space collision pass are forced visible. MapKit may
        // still move or hide the whole marker when priorities collide, but it never adds unplanned labels.
        view.titleVisibility = isSelected || showTitle ? .visible : .hidden
        view.transform = isSelected ? CGAffineTransform(scaleX: 1.16, y: 1.16) : .identity
        view.isAccessibilityElement = true
        view.accessibilityLabel = annotation.place.title
        view.accessibilityIdentifier = isSelected ? "selectedSearchPlaceMarker" : "searchPlaceMarker"
        view.accessibilityTraits.insert(.button)
        if isSelected { view.accessibilityTraits.insert(.selected) }
        else { view.accessibilityTraits.remove(.selected) }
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

    var visibleMarkerCount: Int { markers.count }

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
