import Foundation

enum RouteMode: String, CaseIterable, Codable, Hashable, Sendable {
    case driving, walking, cycling, transit

    var supportsDrivingPreferences: Bool { self == .driving }
    var supportsIntermediateStops: Bool { self != .transit }
    var supportsTurnByTurnGuidance: Bool { true }

    static var supported: [Self] {
        [.driving, .walking, .cycling, .transit]
    }

    var title: String {
        switch self {
        case .driving: String(localized: "Driving")
        case .walking: String(localized: "Walking")
        case .cycling: String(localized: "Cycling")
        case .transit: String(localized: "Transit")
        }
    }

    var symbol: String {
        switch self {
        case .driving: "car.fill"
        case .walking: "figure.walk"
        case .cycling: "bicycle"
        case .transit: "tram.fill"
        }
    }
}

enum RoutingProviderKind: String, CaseIterable, Codable, Hashable, Sendable {
    case automatic, apple, valhalla, osrm, transitous

    static var selectableForNavigation: [Self] {
        [.automatic, .apple, .valhalla, .osrm]
    }

    var title: String {
        switch self {
        case .automatic: String(localized: "Automatic (Recommended)")
        case .apple: String(localized: "Apple Maps")
        case .valhalla: String(localized: "Valhalla (OpenStreetMap)")
        case .osrm: String(localized: "OSRM (OpenStreetMap)")
        case .transitous: String(localized: "Transitous (Public Transit)")
        }
    }

    var shortName: String {
        switch self {
        case .automatic: "Auto"
        case .apple: "Apple Maps"
        case .valhalla: "Valhalla"
        case .osrm: "OSRM"
        case .transitous: "Transitous"
        }
    }

    var attribution: String {
        switch self {
        case .automatic, .apple: "Apple Maps"
        case .valhalla: "Valhalla / © OpenStreetMap contributors"
        case .osrm: "OSRM / © OpenStreetMap contributors"
        case .transitous: "Transitous (MOTIS) / © OpenStreetMap contributors"
        }
    }

    var capabilities: RoutingProviderCapabilities {
        switch self {
        case .automatic:
            return RoutingProviderCapabilities(
                supportedModes: [.driving, .walking, .cycling, .transit],
                structuredManeuvers: true,
                laneGuidance: true,
                signposts: true,
                roundaboutExitCounts: true,
                alternatives: true,
                waypoints: true,
                trafficAwareETA: true,
                headingAwareReroute: true
            )
        case .apple:
            var modes: Set<RouteMode> = [.driving, .walking]
            if #available(iOS 26, *) { modes.insert(.cycling) }
            return RoutingProviderCapabilities(
                supportedModes: modes,
                structuredManeuvers: false,
                laneGuidance: false,
                signposts: false,
                roundaboutExitCounts: false,
                alternatives: true,
                waypoints: true,
                trafficAwareETA: true,
                headingAwareReroute: false
            )
        case .valhalla:
            return RoutingProviderCapabilities(
                supportedModes: [.driving, .walking, .cycling],
                structuredManeuvers: true,
                laneGuidance: false,
                signposts: true,
                roundaboutExitCounts: true,
                alternatives: true,
                waypoints: true,
                trafficAwareETA: false,
                headingAwareReroute: true
            )
        case .osrm:
            return RoutingProviderCapabilities(
                supportedModes: [.driving, .walking, .cycling],
                structuredManeuvers: true,
                laneGuidance: true,
                signposts: true,
                roundaboutExitCounts: true,
                alternatives: true,
                waypoints: true,
                trafficAwareETA: false,
                headingAwareReroute: true
            )
        case .transitous:
            return RoutingProviderCapabilities(
                supportedModes: [.transit],
                structuredManeuvers: true,
                laneGuidance: false,
                signposts: false,
                roundaboutExitCounts: false,
                alternatives: true,
                waypoints: false,
                trafficAwareETA: true,
                headingAwareReroute: false
            )
        }
    }
}

struct RoutingProviderCapabilities: Equatable, Sendable {
    let supportedModes: Set<RouteMode>
    let structuredManeuvers: Bool
    let laneGuidance: Bool
    let signposts: Bool
    let roundaboutExitCounts: Bool
    let alternatives: Bool
    let waypoints: Bool
    let trafficAwareETA: Bool
    let headingAwareReroute: Bool
}

enum RouteDataQuality: String, Codable, Equatable, Sendable {
    case structured, textInferred, transitLive, transitScheduled, fixture
}

enum TollSystemKind: String, Codable, Equatable, Hashable, Sendable {
    case electronicVignette
    case physicalVignette
    case tollBooth
    case electronicToll
    case urbanCongestionCharge
    case tollBridge
    case tollTunnel
    case regionalRestriction
    case unknown
}

struct RouteProviderMetadata: Equatable, Sendable {
    let provider: RoutingProviderKind
    let fallbackFrom: RoutingProviderKind?
    let dataQuality: RouteDataQuality
    let attribution: String
    var unhonoredPreferences: [String] = []
    var tollSystems: [TollSystemKind] = []

    static let apple = Self(provider: .apple, fallbackFrom: nil, dataQuality: .textInferred, attribution: RoutingProviderKind.apple.attribution)
    static let fixture = Self(provider: .apple, fallbackFrom: nil, dataQuality: .fixture, attribution: "Test Fixture")
}

struct RoutePreferences: Codable, Equatable, Sendable {
    var avoidHighways = false
    var avoidTolls = false
    var avoidFerries = false

    init(avoidHighways: Bool = false, avoidTolls: Bool = false, avoidFerries: Bool = false) {
        self.avoidHighways = avoidHighways
        self.avoidTolls = avoidTolls
        self.avoidFerries = avoidFerries
    }

    private enum CodingKeys: String, CodingKey {
        case avoidHighways, avoidTolls, avoidFerries
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        avoidHighways = try container.decodeIfPresent(Bool.self, forKey: .avoidHighways) ?? false
        avoidTolls = try container.decodeIfPresent(Bool.self, forKey: .avoidTolls) ?? false
        avoidFerries = try container.decodeIfPresent(Bool.self, forKey: .avoidFerries) ?? false
    }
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
        [start].compactMap { $0 } + (mode.supportsIntermediateStops ? stops : []) + [destination].compactMap { $0 }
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
        case left, slightLeft, sharpLeft, straight, slightRight, right, sharpRight, uTurn, mergeLeft, mergeRight
    }

    struct Lane: Equatable, Sendable {
        let allowed: [Direction]
        let recommended: Bool
        var isPreferred: Bool = false
        var isRestricted: Bool = false

        init(allowed: [Direction], recommended: Bool, isPreferred: Bool = false, isRestricted: Bool = false) {
            self.allowed = allowed
            self.recommended = recommended
            self.isPreferred = isPreferred
            self.isRestricted = isRestricted
        }
    }

    let lanesInTravelOrder: [Lane]
    let approachBearingDegrees: Double?
    let appliesBeforeMeters: Double?
    let source: String
    let confidence: Double?
}

enum StructuredManeuverKind: String, Codable, Hashable, Sendable {
    case unknown, depart, straight, left, right, slightLeft, slightRight, sharpLeft, sharpRight
    case keepLeft, keepRight, merge, rampOn, rampOff, exit, uTurn
    case roundaboutEnter, roundaboutExit, ferry, waypoint, destination
}

struct RouteSignpost: Equatable, Sendable {
    let exitNumber: String?
    let branchNames: [String]
    let towardNames: [String]
    /// Verified road references only. Interchange names must never be stored here.
    let roadNumbers: [String]
    /// Interchange identifiers such as `Brno-západ`; never displayed as road numbers.
    var interchangeNames: [String] = []
    /// All provider exit identifiers (normally one value).
    var exitNumbers: [String] = []
    /// Typed references found in exit branch elements.
    var roadReferences: [RoadReference] = []

    var primaryLabel: String? {
        if let toward = towardNames.first, !toward.isEmpty { return toward }
        if let branch = branchNames.first, !branch.isEmpty { return branch }
        return nil
    }

    var primaryInterchangeName: String? {
        interchangeNames.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

struct RouteManeuver: Identifiable, Equatable, Sendable {
    enum Source: String, Encodable, Sendable { case appleDirections, valhalla, osrm, transitous, fixture }

    let id = UUID()
    let instruction: String
    let notice: String?
    let distance: Double
    let geometry: [GeoPoint]
    var lanes: LaneGuidance?
    var source: Source = .fixture
    var structuredKind: StructuredManeuverKind? = nil
    var maneuverPoint: GeoPoint? = nil
    var shapeIndex: Int? = nil
    var exitNumber: Int? = nil
    var roadName: String? = nil
    var roadRef: String? = nil
    var signpost: RouteSignpost? = nil
    var duration: TimeInterval? = nil
    var roadAliases: [String] = []
    var roadReferences: [RoadReference] = []
    var beginRoadName: String? = nil
    var beginRoadRef: String? = nil
    var beginRoadReference: RoadReference? = nil
    var isHighway: Bool? = nil
    var isToll: Bool? = nil

    var hasInstruction: Bool { !instruction.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    var presentationInstruction: String { NavigationValueFormatter.instruction(instruction) }

    /// Human name first; a verified reference only when no human name exists.
    var primaryRoadLabel: String? { RoadLabel.primary(name: roadName, ref: roadRef) }
    /// A reference badge that is not a duplicate of the primary name.
    var secondaryRoadRef: String? { RoadLabel.secondaryRef(name: roadName, ref: roadRef) }
}

enum TransitVehicleKind: String, Codable, Hashable, Sendable {
    case walk, bus, tram, subway, rail, ferry, trolleybus, funicular, other

    var symbol: String {
        switch self {
        case .walk: "figure.walk"
        case .bus, .trolleybus: "bus.fill"
        case .tram: "tram.fill"
        case .subway: "tram.fill.tunnel"
        case .rail: "train.side.front.car"
        case .ferry: "ferry.fill"
        case .funicular: "cablecar.fill"
        case .other: "tram.fill"
        }
    }

    var title: String {
        switch self {
        case .walk: String(localized: "Walk")
        case .bus: String(localized: "Bus")
        case .tram: String(localized: "Tram")
        case .subway: String(localized: "Metro")
        case .rail: String(localized: "Train")
        case .ferry: String(localized: "Ferry")
        case .trolleybus: String(localized: "Trolleybus")
        case .funicular: String(localized: "Funicular")
        case .other: String(localized: "Transit")
        }
    }
}

struct TransitStop: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let point: GeoPoint
    let scheduledArrival: Date?
    let arrival: Date?
    let scheduledDeparture: Date?
    let departure: Date?
    let platform: String?

    var effectiveTime: Date? { departure ?? arrival ?? scheduledDeparture ?? scheduledArrival }
}

struct TransitLegDetails: Identifiable, Equatable, Sendable {
    let id = UUID()
    let kind: TransitVehicleKind
    let lineName: String?
    let shortName: String?
    let headsign: String?
    let agencyName: String?
    let colorHex: String?
    let textColorHex: String?
    let boardingStop: TransitStop
    let alightStop: TransitStop
    let intermediateStops: [TransitStop]
    let scheduledStart: Date
    let start: Date
    let scheduledEnd: Date
    let end: Date
    let distance: Double
    let duration: TimeInterval
    let isRealTime: Bool
    let geometry: [GeoPoint]

    var isTransitVehicle: Bool { kind != .walk }
    var delaySeconds: TimeInterval { start.timeIntervalSince(scheduledStart) }
    var delayMinutes: Int { Int((delaySeconds / 60).rounded()) }
    var stopCount: Int { isTransitVehicle ? intermediateStops.count + 1 : 0 }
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
    var providerMetadata: RouteProviderMetadata = .apple
    var transitLegs: [TransitLegDetails] = []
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
    var providerMetadata: RouteProviderMetadata { legs.first?.option.providerMetadata ?? .apple }
    var transitLegs: [TransitLegDetails] { legs.flatMap(\.option.transitLegs) }
    var isTransit: Bool { !transitLegs.isEmpty }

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
