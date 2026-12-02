import Foundation

/// Country confirmation comes from GPS and the independent Natural Earth interior index.
enum JurisdictionPolicy {
    static let reviewDate = "2026-12-02"

    static func permitsMappedEnforcement(in country: String?) -> Bool {
        switch country {
        case "CZ", "PL": true
        default: false
        }
    }
}

struct SpeedCameraEncounter: Equatable, Sendable {
    enum Kind: String, Sendable { case fixedSpeed, redLight, averageSpeed }

    let relationID: Int64
    let kind: Kind
    let point: GeoPoint
    let distance: Double
    let limit: RoadSpeedLimit?
}

struct SpeedCameraProvider {
    struct Section {
        let id: Int64
        let kind: SpeedCameraEncounter.Kind
        let wayID: Int64
        let direction: RoadDirection
        let start: Double
        let end: Double
        let marker: GeoPoint
        let limit: RoadSpeedLimit?
        let entryPoint: GeoPoint
    }

    let offsets: [Double]
    let sections: [Section]

    init(graph: RoadGraph, way: RoadWay) {
        let candidates = graph.relations.filter { relation in
            relation.tags?["type"] == "enforcement" && relation.members?.contains(where: {
                $0.role == "from" && $0.type == "node"
            }) == true
        }
        let positions = way.positions
        var offsets = [Double]()
        if !candidates.isEmpty {
            offsets.reserveCapacity(positions.count)
            offsets.append(0)
            for (a, b) in zip(positions, positions.dropFirst()) {
                offsets.append((offsets.last ?? 0) + a.distance(to: b))
            }
        }
        self.offsets = offsets
        sections = candidates.compactMap { relation in
            Self.section(relation, graph: graph, way: way, offsets: offsets)
        }
    }

    func offset(of match: RoadMatch) -> Double? {
        guard offsets.indices.contains(match.edge.index + 1) else { return nil }
        let a = offsets[match.edge.index], b = offsets[match.edge.index + 1]
        let offset = a + (b - a) * match.fraction
        return match.direction == .forward ? offset : -offset
    }

    private static func section(_ relation: OSMReply.Element, graph: RoadGraph, way: RoadWay,
                                offsets: [Double]) -> Section? {
        guard let tags = relation.tags, let members = relation.members,
              !tags.keys.contains(where: { $0.contains(":conditional") || $0 == "disused" || $0 == "abandoned" }),
              let kind = kind(tags["enforcement"]) else { return nil }
        let from = members.filter { $0.role == "from" }
        let to = members.filter { $0.role == "to" }
        let devices = members.filter { $0.role == "device" }
        guard from.count == 1, let start = from.first, start.type == "node",
              to.count <= 1, !devices.isEmpty, devices.allSatisfy({ $0.type == "node" }),
              let last = to.first ?? (kind != .averageSpeed && devices.count == 1 ? devices.first : nil), last.type == "node",
              let fromIndex = way.nodes.firstIndex(of: start.ref), let toIndex = way.nodes.firstIndex(of: last.ref),
              way.nodes.lastIndex(of: start.ref) == fromIndex, way.nodes.lastIndex(of: last.ref) == toIndex,
              fromIndex != toIndex else { return nil }
        // A relation with multiple possible controlled ways requires stronger topology.
        guard members.filter({ $0.role == "section" }).allSatisfy({ $0.type == "way" && $0.ref == way.id }),
              !members.contains(where: { $0.role == "via" }),
              Set(graph.edges(at: start.ref).map(\.wayID)).isSubset(of: [way.id]),
              Set(graph.edges(at: last.ref).map(\.wayID)).isSubset(of: [way.id]) else { return nil }
        let direction: RoadDirection = fromIndex < toIndex ? .forward : .backward
        guard way.allowsDriving(direction) else { return nil }
        let first = direction == .forward ? offsets[fromIndex] : -offsets[fromIndex]
        let end = direction == .forward ? offsets[toIndex] : -offsets[toIndex]
        guard end - first >= (kind == .averageSpeed ? 60 : 5), end - first <= 6_000 else { return nil }
        let interior = (min(fromIndex, toIndex) + 1)..<max(fromIndex, toIndex)
        guard interior.allSatisfy({ index in
            Set(graph.edges(at: way.nodes[index]).map(\.wayID)).isSubset(of: [way.id])
        }) else { return nil }
        let locations = devices.compactMap { device -> GeoPoint? in
            guard let node = graph.nodes[device.ref], let latitude = node.lat, let longitude = node.lon else {
                return way.nodes.firstIndex(of: device.ref).map { way.positions[$0] }
            }
            if node.tags?["disused"] == "yes" || node.tags?["abandoned"] == "yes" { return nil }
            return GeoPoint(latitude: latitude, longitude: longitude)
        }
        let anchor = way.positions[toIndex]
        guard locations.count == devices.count,
              kind != .averageSpeed || locations.contains(where: { $0.distance(to: way.positions[fromIndex]) <= 45 }),
              let marker = locations.min(by: { $0.distance(to: anchor) < $1.distance(to: anchor) }),
              marker.distance(to: anchor) <= 45 else { return nil }
        let limit = tags["maxspeed"].map(RoadSpeedLimit.init).flatMap { $0.numeric != nil ? $0 : nil }
        return Section(id: relation.id, kind: kind, wayID: way.id, direction: direction, start: first, end: end,
                       marker: marker, limit: limit, entryPoint: way.positions[fromIndex])
    }

    private static func kind(_ value: String?) -> SpeedCameraEncounter.Kind? {
        switch value {
        case "maxspeed": .fixedSpeed
        case "traffic_signals": .redLight
        case "average_speed": .averageSpeed
        default: nil
        }
    }
}

struct AverageSpeedZoneTracker {
    struct Reading: Equatable, Sendable {
        let relationID: Int64
        let meanSpeed: Double
        let remaining: Double
        let limit: RoadSpeedLimit?
    }

    private var beforeEntry: (Int64, Double, ContinuousClock.Instant)?
    private var entry: (Int64, ContinuousClock.Instant)?
    private var last: (Double, ContinuousClock.Instant)?

    mutating func update(section: SpeedCameraProvider.Section?, offset: Double?, time: ContinuousClock.Instant) -> Reading? {
        guard let section, let offset else { clear(); return nil }
        if let (_, previous) = last, previous.duration(to: time) > .seconds(4) { clear() }
        if let (priorOffset, _) = last, offset < priorOffset - 10 { clear() }
        last = (offset, time)
        if offset < section.start {
            entry = nil
            beforeEntry = (section.id, offset, time)
            return nil
        }
        if offset > section.end { clear(); return nil }
        if entry == nil, let (id, priorOffset, previous) = beforeEntry, id == section.id,
           section.start - priorOffset <= 40, offset - section.start <= 40, previous.duration(to: time) <= .seconds(4) {
            let fraction = (section.start - priorOffset) / (offset - priorOffset)
            let elapsed = previous.duration(to: time).secondsValue
            entry = (section.id, previous.advanced(by: .seconds(elapsed * fraction)))
        }
        beforeEntry = nil
        guard let (id, start) = entry, id == section.id, start.duration(to: time) >= .seconds(3) else { return nil }
        let total = start.duration(to: time).secondsValue
        return Reading(relationID: section.id, meanSpeed: (offset - section.start) / total,
                       remaining: section.end - offset, limit: section.limit)
    }

    mutating func clear() { self = Self() }
}

private extension Duration {
    var secondsValue: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}

extension SpeedCameraEncounter.Kind {
    var title: String {
        switch self {
        case .fixedSpeed: String(localized: "Mapped speed camera")
        case .redLight: String(localized: "Mapped red-light camera")
        case .averageSpeed: String(localized: "Mapped average speed zone")
        }
    }
}
