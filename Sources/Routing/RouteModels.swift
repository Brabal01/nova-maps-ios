import Foundation

enum RouteMode: String, CaseIterable, Codable, Hashable, Sendable {
    case driving, walking, cycling

    var supportsDrivingPreferences: Bool { self == .driving }

    static var supported: [Self] {
        if #available(iOS 26, *) { return allCases }
        return [.driving, .walking]
    }

    var title: String {
        switch self {
        case .driving: String(localized: "Driving")
        case .walking: String(localized: "Walking")
        case .cycling: String(localized: "Cycling")
        }
    }
}

struct RoutePreferences: Codable, Equatable, Sendable {
    var avoidHighways = false
    var avoidTolls = false
}

enum RouteSchedule: Codable, Equatable, Sendable {
    case now, depart(Date), arrive(Date)

    var date: Date? {
        switch self {
        case .now: nil
        case let .depart(date), let .arrive(date): date
        }
    }

    var isArriveBy: Bool {
        if case .arrive = self { return true }
        return false
    }
}

enum RouteReference: Codable, Equatable, Sendable {
    case currentLocation
    case coordinate(GeoPoint)
    case applePlace(String)
}

struct RouteWaypoint: Identifiable, Equatable, Sendable {
    var id = UUID()
    var reference: RouteReference?
    var point: GeoPoint?
    var title: String
    var customName: String?
    var isParking = false

    static func coordinate(_ point: GeoPoint, title: String? = nil, customName: String? = nil) -> Self {
        Self(reference: .coordinate(point), point: point, title: title ?? point.copyText, customName: customName)
    }
}

struct RouteDraft: Equatable, Sendable {
    static let maxStops = 5

    var start: RouteWaypoint?
    var destination: RouteWaypoint?
    var stops: [RouteWaypoint] = []
    var mode: RouteMode = .driving
    var preferences = RoutePreferences()
    var schedule: RouteSchedule = .now

    var ordered: [RouteWaypoint] {
        [start].compactMap { $0 } + stops + [destination].compactMap { $0 }
    }

    mutating func insert(_ waypoint: RouteWaypoint, beforeStop index: Int) {
        guard stops.count < Self.maxStops else { return }
        stops.insert(waypoint, at: min(max(index, 0), stops.count))
    }

    mutating func moveStop(from: Int, to: Int) {
        guard stops.indices.contains(from), stops.indices.contains(to), from != to else { return }
        stops.insert(stops.remove(at: from), at: to)
    }
}

struct RouteItinerary: Codable, Equatable, Sendable {
    struct Waypoint: Codable, Equatable, Sendable {
        let reference: RouteReference
        let customName: String?
    }

    let waypoints: [Waypoint]
    let mode: RouteMode
    let preferences: RoutePreferences
    let schedule: RouteSchedule

    init?(draft: RouteDraft) {
        guard draft.start != nil, draft.destination != nil else { return nil }
        let points = draft.ordered.compactMap { waypoint in
            waypoint.reference.map { Waypoint(reference: $0, customName: waypoint.customName) }
        }
        guard points.count == draft.ordered.count else { return nil }
        waypoints = points
        mode = draft.mode
        preferences = draft.preferences
        schedule = draft.schedule
    }

    func matchesTrip(_ other: RouteItinerary) -> Bool {
        waypoints.map(\.reference) == other.waypoints.map(\.reference) &&
            mode == other.mode && preferences == other.preferences && schedule == other.schedule
    }
}

enum RouteFact: Equatable, Sendable {
    case present, absent, unavailable

    init(appleValue: Bool) { self = appleValue ? .present : .absent }

    static func combine(_ facts: [Self]) -> Self {
        if facts.contains(.present) { return .present }
        if facts.isEmpty || facts.contains(.unavailable) { return .unavailable }
        return .absent
    }
}

struct LaneGuidance: Equatable, Sendable {
    enum Direction: String, Sendable {
        case left, slightLeft, straight, slightRight, right, uTurn, mergeLeft, mergeRight
    }

    struct Lane: Equatable, Sendable {
        let allowed: [Direction]
        let recommended: Bool
    }

    let lanesInTravelOrder: [Lane]
    let approachBearingDegrees: Double?
    let appliesBeforeMeters: Double?
    let source: String
    let confidence: Double?
}

struct RouteManeuver: Identifiable, Equatable, Sendable {
    enum Source: String, Sendable { case appleDirections, fixture }

    let id = UUID()
    let instruction: String
    let notice: String?
    let distance: Double
    let geometry: [GeoPoint]
    var lanes: LaneGuidance?
    var source: Source = .fixture

    var hasInstruction: Bool { !instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var presentationInstruction: String { NavigationValueFormatter.instruction(instruction) }
}

struct LegOption: Equatable, Sendable {
    let name: String
    let distance: Double
    let duration: TimeInterval
    let geometry: [GeoPoint]
    let steps: [RouteManeuver]
    let notices: [String]
    let tolls: RouteFact
    let highways: RouteFact
}

struct RouteLeg: Identifiable, Equatable, Sendable {
    let index: Int
    let option: LegOption
    let departure: Date
    let arrival: Date

    var id: Int { index }
}

struct RouteAlternative: Identifiable, Equatable, Sendable {
    let id = UUID()
    let legs: [RouteLeg]

    var distance: Double { legs.reduce(0) { $0 + $1.option.distance } }
    var duration: TimeInterval { legs.reduce(0) { $0 + $1.option.duration } }
    var departure: Date? { legs.first?.departure }
    var arrival: Date? { legs.last?.arrival }
    var tolls: RouteFact { .combine(legs.map(\.option.tolls)) }
    var highways: RouteFact { .combine(legs.map(\.option.highways)) }

    var notices: [String] {
        var seen = Set<String>()
        return legs.flatMap(\.option.notices).filter { seen.insert($0).inserted }
    }
}

struct RoutePlan: Equatable, Sendable {
    let calculatedAt: Date
    let waypoints: [RouteWaypoint]
    var alternatives: [RouteAlternative]
    var selectedID: RouteAlternative.ID

    var selected: RouteAlternative? { alternatives.first { $0.id == selectedID } }
    var alternativeSearchLimited = false

    mutating func select(_ id: RouteAlternative.ID) {
        if alternatives.contains(where: { $0.id == id }) { selectedID = id }
    }
}

enum RoutingIssue: Error, Equatable, Sendable {
    case offline, noRoute, throttled, unavailable, identicalPoints, invalidSchedule, pointUnavailable, unsupportedMode
}

struct RouteFailure: Error, Equatable, Sendable {
    let legIndex: Int
    let issue: RoutingIssue
    let completedLegs: [RouteLeg]
}

enum RoutePlanningState: Equatable, Sendable {
    case editing, waitingForLocation, loading, ready(RoutePlan)
    case partial(RouteFailure), legFailed(RouteFailure), failed(RoutingIssue), cancelled
}
