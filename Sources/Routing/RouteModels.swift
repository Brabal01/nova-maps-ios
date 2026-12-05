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
                // The route request supports native lanes; a deployment or an individual route may
                // still return no lanes. The settings and diagnostics explain that distinction.
                laneGuidance: true,
                signposts: true,
                roundaboutExitCounts: true,
                alternatives: true,
                waypoints: true,
                trafficAwareETA: false,
                headingAwareReroute: true
            )
        case .osrm:
            return RoutingProviderCapabilities(
                supportedModes: [.driving],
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
    var transit = TransitRoutePreferences()

    init(avoidHighways: Bool = false, avoidTolls: Bool = false, avoidFerries: Bool = false) {
        self.avoidHighways = avoidHighways
        self.avoidTolls = avoidTolls
        self.avoidFerries = avoidFerries
    }

    private enum CodingKeys: String, CodingKey {
        case avoidHighways, avoidTolls, avoidFerries, transit
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        avoidHighways = try container.decodeIfPresent(Bool.self, forKey: .avoidHighways) ?? false
        avoidTolls = try container.decodeIfPresent(Bool.self, forKey: .avoidTolls) ?? false
        avoidFerries = try container.decodeIfPresent(Bool.self, forKey: .avoidFerries) ?? false
        transit = try container.decodeIfPresent(TransitRoutePreferences.self, forKey: .transit) ?? .init()
    }
}

struct TransitRoutePreferences: Codable, Equatable, Hashable, Sendable {
    var modes: Set<TransitModeFilter> = []
    var maximumTransfers: Int?
    var accessMinutes: Int?
    var wheelchairAccess = false

    var isFiltered: Bool {
        !modes.isEmpty || maximumTransfers != nil || accessMinutes != nil || wheelchairAccess
    }
}

enum TransitModeFilter: String, CaseIterable, Codable, Hashable, Sendable {
    case bus, tram, subway, rail, ferry

    var vehicle: TransitVehicleKind {
        switch self {
        case .bus: .bus
        case .tram: .tram
        case .subway: .subway
        case .rail: .rail
        case .ferry: .ferry
        }
    }

    var providerModes: [String] {
        switch self {
        case .bus: ["BUS", "COACH"]
        case .tram: ["TRAM"]
        case .subway: ["SUBWAY"]
        case .rail: ["HIGHSPEED_RAIL", "LONG_DISTANCE", "NIGHT_RAIL", "REGIONAL_RAIL", "SUBURBAN"]
        case .ferry: ["FERRY"]
        }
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
    /// Optional planned dwell time at an intermediate stop.
    var plannedVisitSeconds: TimeInterval? = nil
    var timeWindow: WaypointTimeWindow? = nil
    var isLocked = false
    var notes: String? = nil
    var openingHoursRequirement: OpeningHoursRequirement = .none
    /// Verified weekly hours captured for this exact place identity, if available.
    var verifiedOpeningHours: WaypointOpeningHours? = nil

    static func coordinate(_ point: GeoPoint, title: String? = nil, customName: String? = nil) -> Self {
        Self(reference: .coordinate(point), point: point, title: title ?? point.copyText, customName: customName)
    }

    var plannedVisit: TimeInterval {
        max(0, min(86_400, plannedVisitSeconds ?? 0))
    }
}

struct RouteDraft: Equatable, Sendable {
    /// Origin + up to eight intermediate stops + destination.
    static let maxStops = 8
    static let maximumPositions = maxStops + 2

    var start: RouteWaypoint?
    var destination: RouteWaypoint?
    var stops: [RouteWaypoint] = []
    var mode: RouteMode = .driving
    var preferences = RoutePreferences()
    var schedule: RouteSchedule = .now
    /// Ordinary planning keeps the origin and destination fixed. The user can explicitly unlock
    /// either endpoint to include it in optimization.
    var fixOrigin = true
    var fixDestination = true

    var ordered: [RouteWaypoint] {
        [start].compactMap { $0 } + (mode.supportsIntermediateStops ? stops : []) + [destination].compactMap { $0 }
    }

    var lockedWaypointIDs: Set<UUID> {
        Set(ordered.filter(\.isLocked).map(\.id))
    }

    mutating func insert(_ waypoint: RouteWaypoint, beforeStop index: Int) {
        guard stops.count < Self.maxStops else { return }
        stops.insert(waypoint, at: min(max(index, 0), stops.count))
    }

    mutating func moveStop(from: Int, to: Int) {
        guard stops.indices.contains(from), stops.indices.contains(to), from != to else { return }
        stops.insert(stops.remove(at: from), at: to)
    }

    /// Moves any itinerary position, including the origin and destination. Roles are reassigned
    /// from the resulting order. Locked stops are fixed anchors; a move crossing one is rejected.
    @discardableResult
    mutating func moveWaypoint(id: UUID, to destinationIndex: Int) -> Bool {
        var list = ordered
        guard let source = list.firstIndex(where: { $0.id == id }) else { return false }
        guard !list[source].isLocked else { return false }
        let target = max(0, min(destinationIndex, list.count - 1))
        guard source != target else { return true }
        let low = min(source, target)
        let high = max(source, target)
        if list[low...high].contains(where: { $0.id != id && $0.isLocked }) {
            return false
        }
        list.insert(list.remove(at: source), at: target)
        assignRoles(from: list)
        return true
    }

    /// Reorders the itinerary to an explicit stable identity sequence. Unknown or duplicate IDs
    /// are rejected so a stale drag cannot corrupt the draft.
    @discardableResult
    mutating func reorder(ids: [UUID]) -> Bool {
        let list = ordered
        guard ids.count == list.count, Set(ids).count == ids.count else { return false }
        let byID = Dictionary(uniqueKeysWithValues: list.map { ($0.id, $0) })
        guard let reordered = ids.compactMap({ byID[$0] }).nilIfCountDiffers(from: list.count) else {
            return false
        }
        assignRoles(from: reordered)
        return true
    }

    func reordered(ids: [UUID]) -> RouteDraft? {
        var copy = self
        guard copy.reorder(ids: ids) else { return nil }
        return copy
    }

    mutating func reverseItinerary() {
        guard ordered.count >= 2 else { return }
        assignRoles(from: ordered.reversed())
    }

    @discardableResult
    mutating func setAsOrigin(_ id: UUID) -> Bool {
        moveWaypoint(id: id, to: 0)
    }

    @discardableResult
    mutating func setAsDestination(_ id: UUID) -> Bool {
        moveWaypoint(id: id, to: max(0, ordered.count - 1))
    }

    mutating func toggleLock(_ id: UUID) {
        if var value = start, value.id == id {
            value.isLocked.toggle()
            start = value
            return
        }
        if var value = destination, value.id == id {
            value.isLocked.toggle()
            destination = value
            return
        }
        if let index = stops.firstIndex(where: { $0.id == id }) {
            stops[index].isLocked.toggle()
        }
    }

    mutating func updateWaypoint(_ waypoint: RouteWaypoint) {
        if start?.id == waypoint.id { start = waypoint; return }
        if destination?.id == waypoint.id { destination = waypoint; return }
        if let index = stops.firstIndex(where: { $0.id == waypoint.id }) {
            stops[index] = waypoint
        }
    }

    private mutating func assignRoles<S: Sequence>(from list: S) where S.Element == RouteWaypoint {
        let values = Array(list)
        guard !values.isEmpty else {
            start = nil
            destination = nil
            stops = []
            return
        }
        start = values.first
        if values.count >= 2 {
            destination = values.last
            stops = Array(values.dropFirst().dropLast())
        } else {
            destination = nil
            stops = []
        }
    }
}

private extension Array {
    func nilIfCountDiffers(from count: Int) -> [Element]? {
        self.count == count ? self : nil
    }
}

struct RouteItinerary: Codable, Equatable, Sendable {
    struct Waypoint: Codable, Equatable, Sendable {
        let reference: RouteReference
        let customName: String?
        // Optional V6.8 metadata. Missing keys in older records decode as nil and therefore
        // preserve the previous behavior without a destructive migration.
        var plannedVisitSeconds: TimeInterval? = nil
        var timeWindow: WaypointTimeWindow? = nil
        var isLocked: Bool? = nil
        var notes: String? = nil
        var openingHoursRequirement: OpeningHoursRequirement? = nil
        var verifiedOpeningHours: WaypointOpeningHours? = nil
        /// Public display title captured when the trip is saved. Sharing must not depend on a
        /// private saved-place label that is not present here.
        var publicTitle: String? = nil

        var locked: Bool { isLocked ?? false }
    }

    let waypoints: [Waypoint]
    let mode: RouteMode
    let preferences: RoutePreferences
    let schedule: RouteSchedule

    init?(draft: RouteDraft) {
        guard draft.start != nil, draft.destination != nil else { return nil }
        let points = draft.ordered.compactMap { waypoint -> Waypoint? in
            guard let reference = waypoint.reference else { return nil }
            return Waypoint(
                reference: reference,
                customName: waypoint.customName,
                plannedVisitSeconds: waypoint.plannedVisitSeconds,
                timeWindow: waypoint.timeWindow,
                isLocked: waypoint.isLocked ? true : nil,
                notes: waypoint.notes,
                openingHoursRequirement: waypoint.openingHoursRequirement == .none ? nil : waypoint.openingHoursRequirement,
                verifiedOpeningHours: waypoint.verifiedOpeningHours,
                publicTitle: waypoint.title
            )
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
    enum Direction: String, CaseIterable, Equatable, Sendable {
        case straight, slightLeft, left, sharpLeft, uTurn
        case slightRight, right, sharpRight, mergeLeft, mergeRight
        case unknown
    }

    /// Evidence attached to a lane or to one direction inside a lane. The order is intentional:
    /// a higher rank is stronger evidence. `available` means the lane layout exists but no legal
    /// movement for the current route is established. `unknown` must never be promoted to a guess.
    enum Evidence: String, Equatable, Sendable {
        case available, unknown, compatible, recommended, preferred, restricted

        var rank: Int {
            switch self {
            case .restricted: 5
            case .preferred: 4
            case .recommended: 3
            case .compatible: 2
            case .available: 1
            case .unknown: 0
            }
        }

        var isRecommendation: Bool { self == .preferred || self == .recommended }
    }

    enum SourceKind: String, Equatable, Sendable {
        case valhalla, osrm, openStreetMap, apple, unknown

        var displayName: String {
            switch self {
            case .valhalla: "Valhalla"
            case .osrm: "OSRM"
            case .openStreetMap: "OpenStreetMap"
            case .apple: "Apple Maps"
            case .unknown: "Unknown"
            }
        }

        var isNativeProvider: Bool { self == .valhalla || self == .osrm }
    }

    struct DirectionEvidence: Equatable, Sendable {
        let direction: Direction
        let evidence: Evidence

        init(_ direction: Direction, _ evidence: Evidence) {
            self.direction = direction
            self.evidence = evidence
        }
    }

    struct Lane: Equatable, Sendable {
        let allowed: [Direction]
        let recommended: Bool
        var isPreferred: Bool = false
        var isRestricted: Bool = false
        var evidenceByDirection: [DirectionEvidence] = []
        var destinations: [String] = []
        var destinationRefs: [String] = []
        var restriction: String? = nil

        init(allowed: [Direction], recommended: Bool, isPreferred: Bool = false,
             isRestricted: Bool = false, evidenceByDirection: [DirectionEvidence] = [],
             destinations: [String] = [], destinationRefs: [String] = [],
             restriction: String? = nil) {
            self.allowed = allowed
            self.recommended = recommended
            self.isPreferred = isPreferred
            self.isRestricted = isRestricted
            self.evidenceByDirection = evidenceByDirection
            self.destinations = destinations
            self.destinationRefs = destinationRefs
            self.restriction = restriction
        }

        func evidence(for direction: Direction) -> Evidence {
            if isRestricted { return .restricted }
            if let exact = evidenceByDirection.first(where: { $0.direction == direction }) {
                return exact.evidence
            }
            if isPreferred { return .preferred }
            if recommended { return .recommended }
            if direction == .unknown { return .unknown }
            return allowed.contains(direction) ? .compatible : .unknown
        }

        var evidence: Evidence {
            if isRestricted { return .restricted }
            if isPreferred { return .preferred }
            if recommended { return .recommended }
            if let best = evidenceByDirection.map(\.evidence).max(by: { $0.rank < $1.rank }) {
                return best
            }
            if allowed.isEmpty || allowed.allSatisfy({ $0 == .unknown }) { return .unknown }
            return .compatible
        }
    }

    let lanesInTravelOrder: [Lane]
    let approachBearingDegrees: Double?
    var appliesBeforeMeters: Double?
    let source: String
    var confidence: Double?
    var sourceKind: SourceKind = .unknown
    var maneuverID: UUID? = nil
    /// Stable identity for a contextual straight-through junction that is not part of the
    /// canonical maneuver sequence. Never used to advance route progress.
    var contextID: String? = nil
    var approachWayID: Int64? = nil
    var departureWayID: Int64? = nil
    var approachRoadName: String? = nil
    var departureRoadName: String? = nil
    var unavailableReason: String? = nil

    var recommendedLaneCount: Int {
        lanesInTravelOrder.filter { $0.evidence.isRecommendation }.count
    }

    var hasRecommendation: Bool { recommendedLaneCount > 0 }

    var hasKnownMovement: Bool {
        lanesInTravelOrder.contains { lane in
            lane.allowed.contains { $0 != .unknown }
        }
    }
}

enum StructuredManeuverKind: String, Codable, Hashable, Sendable {
    case unknown, depart, straight, left, right, slightLeft, slightRight, sharpLeft, sharpRight
    case keepLeft, keepRight, merge, rampStraight, rampOn, rampOff, exit, uTurn
    case roundaboutEnter, roundaboutExit, ferry, waypoint, destination
}

struct RouteSignpost: Equatable, Sendable {
    enum Source: String, Equatable, Sendable {
        case valhalla, osrm, openStreetMap, unknown
    }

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
    var source: Source = .unknown

    var primaryLabel: String? {
        if let toward = towardNames.first, !toward.isEmpty { return toward }
        if let branch = branchNames.first, !branch.isEmpty { return branch }
        return nil
    }

    var primaryInterchangeName: String? {
        interchangeNames.first { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var displayExitNumber: String? {
        [exitNumber].compactMap { $0 }.first { !$0.isEmpty }
            ?? exitNumbers.first { !$0.isEmpty }
    }

    var hasDisplayableContent: Bool {
        displayExitNumber != nil || !towardNames.isEmpty || !branchNames.isEmpty ||
            !roadNumbers.isEmpty || !roadReferences.isEmpty ||
            primaryInterchangeName != nil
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
    var cancelled = false
    var wheelchairAccessible: Bool?
    var tripID: String?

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
    let id: UUID
    let legs: [RouteLeg]

    init(id: UUID = UUID(), legs: [RouteLeg]) {
        self.id = id
        self.legs = legs
    }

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
    /// Schedule including visit durations, waiting time and time-window/opening-hours conflicts for
    /// the selected alternative. It is derived and never persisted.
    var itinerarySchedule: ItinerarySchedule? = nil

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
