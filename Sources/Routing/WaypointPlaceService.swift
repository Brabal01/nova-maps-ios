import Contacts
import MapKit

extension RouteWaypoint {
    @MainActor
    init(selection: MapSelection) {
        let reference: RouteReference?
        switch selection.reference {
        case let .apple(id): reference = .applePlace(id)
        case let .coordinate(point): reference = .coordinate(point)
        case let .openPlace(_, _, point): reference = .coordinate(point)
        case nil: reference = nil
        }
        self.init(reference: reference, point: selection.point, title: selection.title, customName: selection.name,
                  isParking: selection.item?.pointOfInterestCategory == .parking,
                  verifiedOpeningHours: VerifiedPlaceHoursStore.hours(for: selection))
    }

    @MainActor
    init(place: PlaceResult, customName: String? = nil) {
        self.init(reference: place.item.identifier.map { .applePlace($0.rawValue) },
                  point: place.point, title: place.title, customName: customName,
                  isParking: place.item.pointOfInterestCategory == .parking,
                  verifiedOpeningHours: VerifiedPlaceHoursStore.hours(for: place))
    }
}

@MainActor
enum WaypointPlaceService {
    static func resolve(_ waypoint: RouteItinerary.Waypoint) async -> RouteWaypoint {
        switch waypoint.reference {
        case .currentLocation:
            return RoutePlanningSession.currentWaypoint()
        case let .coordinate(point):
            let base = RouteWaypoint.coordinate(point,
                                                title: waypoint.publicTitle ?? waypoint.customName,
                                                customName: waypoint.customName)
            return applyingMetadata(waypoint, to: base)
        case let .applePlace(rawID):
            var result = applyingMetadata(waypoint, to: RouteWaypoint(
                reference: waypoint.reference,
                title: waypoint.publicTitle ?? waypoint.customName
                    ?? String(localized: "Saved Apple Maps place"),
                customName: waypoint.customName
            ))
            guard !Task.isCancelled, let identifier = MKMapItem.Identifier(rawValue: rawID) else { return result }
            let request = MKMapItemRequest(mapItemIdentifier: identifier)
            do {
                let item = try await withTaskCancellationHandler {
                    try await request.mapItem
                } onCancel: {
                    Task { @MainActor in request.cancel() }
                }
                if !Task.isCancelled {
                    result.point = GeoPoint(coordinate: item.placemark.coordinate)
                    result.title = waypoint.publicTitle ?? waypoint.customName ?? item.name ?? result.title
                    result.isParking = item.pointOfInterestCategory == .parking
                }
            } catch {
                // Keep the unresolved reference editable and never replace it with a made-up coordinate.
            }
            return result
        }
    }

    private static func applyingMetadata(_ source: RouteItinerary.Waypoint,
                                         to waypoint: RouteWaypoint) -> RouteWaypoint {
        var copy = waypoint
        copy.plannedVisitSeconds = source.plannedVisitSeconds
        copy.timeWindow = source.timeWindow
        copy.isLocked = source.locked
        copy.notes = source.notes
        copy.openingHoursRequirement = source.openingHoursRequirement ?? .none
        copy.verifiedOpeningHours = source.verifiedOpeningHours
        return copy
    }

    static func address(at point: GeoPoint) async -> String? {
        let location = CLLocation(latitude: point.latitude, longitude: point.longitude)
        let geocoder = CLGeocoder()
        do {
            let places = try await withTaskCancellationHandler {
                try await geocoder.reverseGeocodeLocation(location)
            } onCancel: {
                Task { @MainActor in geocoder.cancelGeocode() }
            }
            guard !Task.isCancelled, let place = places.first else { return nil }
            let street = [place.thoroughfare, place.subThoroughfare].compactMap { $0 }.joined(separator: " ")
            let address = [street, place.locality ?? ""].filter { !$0.isEmpty }.joined(separator: ", ")
            return address.isEmpty ? nil : address
        } catch {
            return nil
        }
    }
}
