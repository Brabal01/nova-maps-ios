import Foundation

/// Verified parking metadata parsed only from an exact OpenStreetMap identity. Unknown values stay
/// absent; mapped capacity is never presented as live occupancy and a mapped fee is never a price.
struct ParkingDetails: Equatable, Sendable {
    let fee: String?
    let charge: String?
    let maximumHeight: String?
    let capacity: String?
    let access: String?
    let parkingType: String?
    let openingHours: ParsedOpeningHours?

    init(tags: [String: String]) {
        func value(_ keys: String...) -> String? {
            for key in keys {
                if let raw = tags[key]?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !raw.isEmpty {
                    return String(raw.prefix(120))
                }
            }
            return nil
        }
        fee = value("fee", "parking:fee")
        charge = value("charge", "parking:charge")
        // Only an explicit vehicle-clearance tag is a height restriction. The generic `height`
        // tag describes a building/structure and is never promoted to a clearance limit.
        maximumHeight = value("maxheight", "parking:maxheight")
        capacity = value("capacity")
        access = value("access", "parking:access")
        parkingType = value("parking")
        openingHours = value("opening_hours").flatMap { OpeningHoursParser.parse($0) }
    }

    var hasVerifiedDetails: Bool {
        fee != nil || charge != nil || maximumHeight != nil || capacity != nil ||
            access != nil || parkingType != nil || openingHours != nil
    }

    var parkingTypeTitle: String? {
        guard let parkingType else { return nil }
        switch parkingType.lowercased() {
        case "surface": return String(localized: "Surface parking")
        case "multi-storey", "multi_storey": return String(localized: "Parking garage")
        case "underground": return String(localized: "Underground parking")
        case "street_side": return String(localized: "Street-side parking")
        case "lane": return String(localized: "Parking lane")
        case "carports": return String(localized: "Carports")
        case "garage", "garages": return String(localized: "Garage")
        case "rooftop": return String(localized: "Rooftop parking")
        case "park_and_ride": return String(localized: "Park and ride")
        default: return parkingType
        }
    }
}

struct ParkingSuggestion: Identifiable, Equatable {
    let place: PlaceResult
    let source: PlaceProviderKind
    /// Straight-line distance to the destination. The UI labels it as approximate, never as a
    /// calculated pedestrian route.
    let walkingDistance: Double
    /// Distance from the accepted route geometry to the parking point. This is a local approach
    /// signal, not a fabricated driving time.
    let approachDistance: Double?
    let details: ParkingDetails

    var id: UUID { place.id }
    var title: String { place.title }
    var hasVerifiedDetails: Bool { details.hasVerifiedDetails }

    static func == (lhs: ParkingSuggestion, rhs: ParkingSuggestion) -> Bool {
        lhs.id == rhs.id && lhs.source == rhs.source &&
            lhs.walkingDistance == rhs.walkingDistance &&
            lhs.approachDistance == rhs.approachDistance && lhs.details == rhs.details
    }
}

enum ParkingSuggestionBuilder {
    static func make(place: PlaceResult, destination: GeoPoint,
                     route: RouteAlternative? = nil) -> ParkingSuggestion {
        ParkingSuggestion(
            place: place,
            source: place.provider,
            walkingDistance: place.point.distance(to: destination),
            approachDistance: route.flatMap { RouteSpatial.nearest(to: place.point, on: $0)?.distance },
            details: ParkingDetails(tags: place.osmTags ?? [:])
        )
    }

    static func rank(_ suggestions: [ParkingSuggestion]) -> [ParkingSuggestion] {
        var seen = Set<UUID>()
        return suggestions
            .filter { seen.insert($0.id).inserted }
            .sorted { lhs, rhs in
                if let left = lhs.approachDistance, let right = rhs.approachDistance,
                   abs(left - right) > 60 {
                    return left < right
                }
                if abs(lhs.walkingDistance - rhs.walkingDistance) > 25 {
                    return lhs.walkingDistance < rhs.walkingDistance
                }
                if lhs.hasVerifiedDetails != rhs.hasVerifiedDetails {
                    return lhs.hasVerifiedDetails
                }
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            .prefix(6)
            .map { $0 }
    }
}
