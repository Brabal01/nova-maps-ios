import Foundation

/// Country confirmation comes from GPS and the independent Natural Earth interior index.
enum JurisdictionPolicy {
    static let reviewDate = "2026-12-02"

    enum Decision: String, Equatable, Sendable {
        case allowed
        case disabled
        case unknown
    }

    static func decision(in country: String?) -> Decision {
        guard let country, !country.isEmpty else { return .unknown }
        switch country {
        case "CZ", "PL": return .allowed
        default: return .disabled
        }
    }

    static func permitsMappedEnforcement(in country: String?) -> Bool {
        decision(in: country) == .allowed
    }

    static func explanation(for country: String?) -> String {
        switch decision(in: country) {
        case .allowed:
            return String(localized: "Mapped camera alerts are permitted here. Coverage varies and the data does not certify active equipment.")
        case .disabled:
            return String(localized: "Camera alerts are disabled for this location by the regional policy.")
        case .unknown:
            return String(localized: "Camera alerts need a confirmed location in a supported country.")
        }
    }
}

struct SpeedCameraEncounter: Equatable, Sendable {
    enum Kind: String, CaseIterable, Codable, Sendable {
        case fixedSpeed
        case redLight
        case averageSpeed
        case mobileEnforcement
        case combinedSpeedAndRedLight

        var title: String {
            switch self {
            case .fixedSpeed: String(localized: "Mapped speed camera")
            case .redLight: String(localized: "Mapped red-light camera")
            case .averageSpeed: String(localized: "Mapped average speed zone")
            case .mobileEnforcement: String(localized: "Reported mobile enforcement")
            case .combinedSpeedAndRedLight: String(localized: "Mapped speed and red-light camera")
            }
        }

        var symbol: String {
            switch self {
            case .fixedSpeed: "camera.fill"
            case .redLight: "trafficlight"
            case .averageSpeed: "gauge.with.dots.needle.50percent"
            case .mobileEnforcement: "camera.metering.center.weighted"
            case .combinedSpeedAndRedLight: "exclamationmark.camera.fill"
            }
        }

        var shortTitle: String {
            switch self {
            case .fixedSpeed: String(localized: "Fixed speed camera")
            case .redLight: String(localized: "Red-light camera")
            case .averageSpeed: String(localized: "Average speed section")
            case .mobileEnforcement: String(localized: "Reported mobile enforcement")
            case .combinedSpeedAndRedLight: String(localized: "Speed and red-light camera")
            }
        }

        var spokenTitle: String {
            switch self {
            case .fixedSpeed: String(localized: "Caution, fixed speed camera.")
            case .redLight: String(localized: "Caution, red-light camera.")
            case .averageSpeed: String(localized: "Caution, average speed section.")
            case .mobileEnforcement: String(localized: "Caution, reported mobile enforcement.")
            case .combinedSpeedAndRedLight: String(localized: "Caution, speed and red-light camera.")
            }
        }
    }

    /// Stable across source representations and independent of the displayed relation number.
    let encounterID: String
    let relationID: Int64
    let kind: Kind
    let point: GeoPoint
    let distance: Double
    let limit: RoadSpeedLimit?
}

/// A stable map marker for a verified enforcement object or section boundary.
struct SpeedEnforcementMarker: Equatable, Sendable {
    enum Role: String, Sendable {
        case device
        case sectionStart
        case sectionEnd
    }

    let id: String
    let relationID: Int64?
    let kind: SpeedCameraEncounter.Kind
    let role: Role
    let point: GeoPoint
    let limit: RoadSpeedLimit?
    let passed: Bool

    var title: String {
        switch role {
        case .sectionStart:
            return String(localized: "Average speed section start")
        case .sectionEnd:
            return String(localized: "Average speed section end")
        case .device:
            return kind.shortTitle
        }
    }
}

/// Directed enforcement index built from one loaded OSM tile. Sections are identified by their
/// enforcement relation, never by an individual way. Standalone `highway=speed_camera` nodes and
/// relation device nodes are kept as independent map/approach evidence even when a complete
/// directed section cannot be built.
struct SpeedCameraProvider {
    struct Segment: Sendable {
        let wayID: Int64
        let direction: RoadDirection
        let sectionStart: Double
        let wayStart: Double
        let wayEnd: Double
        let startNode: Int64
        let endNode: Int64
    }

    struct Section: Identifiable, Sendable {
        let id: Int64
        let kind: SpeedCameraEncounter.Kind
        let direction: RoadDirection
        let length: Double
        let entryPoint: GeoPoint
        let exitPoint: GeoPoint
        let marker: GeoPoint
        let markerOffset: Double
        let markerID: String
        let limit: RoadSpeedLimit?
        let segments: [Segment]
        let wayOffsets: [Int64: [Double]]

        /// Signed along-section offset. Negative values are the approach before the entry.
        func offset(for match: RoadMatch) -> Double? {
            guard let offsets = wayOffsets[match.edge.wayID], offsets.indices.contains(match.edge.index + 1) else {
                return nil
            }
            let edgeStart = offsets[match.edge.index]
            let edgeEnd = offsets[match.edge.index + 1]
            let wayOffset = edgeStart + match.fraction * (edgeEnd - edgeStart)

            if let first = segments.first(where: { $0.wayID == match.edge.wayID }) {
                switch first.direction {
                case .forward where wayOffset < first.wayStart:
                    return first.sectionStart - (first.wayStart - wayOffset)
                case .backward where wayOffset > first.wayEnd:
                    return first.sectionStart - (wayOffset - first.wayEnd)
                default:
                    break
                }
            }
            if let last = segments.last(where: { $0.wayID == match.edge.wayID }) {
                switch last.direction {
                case .forward where wayOffset > last.wayEnd:
                    return last.sectionStart + (wayOffset - last.wayStart)
                case .backward where wayOffset < last.wayStart:
                    return last.sectionStart + (last.wayEnd - wayOffset)
                default:
                    break
                }
            }
            for segment in segments where segment.wayID == match.edge.wayID {
                if segment.direction == .forward,
                   wayOffset >= segment.wayStart - 0.5, wayOffset <= segment.wayEnd + 0.5 {
                    return segment.sectionStart + (wayOffset - segment.wayStart)
                }
                if segment.direction == .backward,
                   wayOffset >= segment.wayStart - 0.5, wayOffset <= segment.wayEnd + 0.5 {
                    return segment.sectionStart + (segment.wayEnd - wayOffset)
                }
            }
            return nil
        }
    }

    struct Association: Equatable, Sendable {
        let wayID: Int64
        /// Cumulative offset from the first node of the way, independent of travel direction.
        let wayOffset: Double
        let direction: RoadDirection?
        let onRoad: Bool
    }

    struct CameraDevice: Identifiable, Sendable {
        let id: String
        let osmID: Int64
        let kind: SpeedCameraEncounter.Kind
        let point: GeoPoint
        let limit: RoadSpeedLimit?
        let directionDegrees: Double?
        let directionRaw: String?
        let relationID: Int64?
        let associations: [Association]

        var wayIDs: Set<Int64> { Set(associations.map(\.wayID)) }
        var hasDirectionEvidence: Bool {
            guard directionRaw?.lowercased() != "both" else { return false }
            return directionDegrees != nil || associations.contains { $0.direction != nil }
        }
    }

    let sections: [Section]
    let devices: [CameraDevice]
    private let roadGraph: RoadGraph
    private let byWay: [Int64: [Int]]
    private let devicesByWay: [Int64: [Int]]

    init(graph: RoadGraph) {
        roadGraph = graph
        var built: [Section] = []
        var byWay: [Int64: [Int]] = [:]
        var seen = Set<Int64>()
        for relation in graph.relations {
            guard seen.insert(relation.id).inserted else { continue }
            guard let section = Self.section(relation, graph: graph) else { continue }
            let index = built.count
            built.append(section)
            for wayID in Set(section.segments.map(\.wayID)) {
                byWay[wayID, default: []].append(index)
            }
        }
        sections = built
        self.byWay = byWay

        var nodeWays: [Int64: [(wayID: Int64, index: Int)]] = [:]
        for way in graph.ways.values {
            for (index, node) in way.nodes.enumerated() where index < way.positions.count {
                nodeWays[node, default: []].append((way.id, index))
            }
        }
        var builtDevices: [String: CameraDevice] = [:]
        var averageDeviceIDs = Set<Int64>()

        for relation in graph.relations {
            guard let tags = relation.tags, tags["type"] == "enforcement",
                  let kind = Self.kind(tags["enforcement"]),
                  let members = relation.members else { continue }
            if kind == .averageSpeed {
                for member in members where member.role == "device" && member.type == "node" {
                    averageDeviceIDs.insert(member.ref)
                }
                continue
            }
            let relationLimit = Self.limit(tags)
            let relationDirection = RadarOSMTagging.direction(tags["direction"])
            for member in members where member.role == "device" {
                guard member.type == "node",
                      let node = graph.nodes[member.ref],
                      let lat = node.lat, let lon = node.lon,
                      let point = GeoPoint(latitude: lat, longitude: lon) else { continue }
                let nodeDirection = RadarOSMTagging.direction(node.tags?["direction"])
                let direction = nodeDirection.degrees != nil ? nodeDirection : relationDirection
                let id = "node-\(member.ref)"
                let associations = Self.associations(node: member.ref, point: point, graph: graph,
                                                     nodeWays: nodeWays, tagDirection: node.tags?["direction"])
                let candidate = CameraDevice(
                    id: id, osmID: member.ref, kind: kind, point: point,
                    limit: relationLimit ?? Self.limit(node.tags ?? [:]), directionDegrees: direction.degrees,
                    directionRaw: direction.raw, relationID: relation.id, associations: associations
                )
                if let existing = builtDevices[id] {
                    builtDevices[id] = Self.merge(existing, candidate)
                } else {
                    builtDevices[id] = candidate
                }
            }
        }

        for node in graph.nodes.values where node.tags?["highway"] == "speed_camera" {
            guard let tags = node.tags,
                  let lat = node.lat, let lon = node.lon,
                  let point = GeoPoint(latitude: lat, longitude: lon),
                  let kind = RadarOSMTagging.kind(forCameraNode: tags) else { continue }
            if averageDeviceIDs.contains(node.id) { continue }
            let direction = RadarOSMTagging.direction(tags["direction"])
            let associations = Self.associations(node: node.id, point: point, graph: graph,
                                                 nodeWays: nodeWays, tagDirection: tags["direction"])
            let id = "node-\(node.id)"
            let candidate = CameraDevice(
                id: id, osmID: node.id, kind: kind, point: point,
                limit: RadarOSMTagging.limit(tags), directionDegrees: direction.degrees,
                directionRaw: direction.raw, relationID: builtDevices[id]?.relationID,
                associations: associations
            )
            if let existing = builtDevices[id] {
                builtDevices[id] = Self.merge(existing, candidate)
            } else {
                builtDevices[id] = candidate
            }
        }

        devices = builtDevices.values.sorted { $0.id < $1.id }
        var devicesByWay: [Int64: [Int]] = [:]
        for (index, device) in devices.enumerated() {
            for wayID in device.wayIDs {
                devicesByWay[wayID, default: []].append(index)
            }
        }
        self.devicesByWay = devicesByWay
    }

    func sections(containing wayID: Int64) -> [Section] {
        (byWay[wayID] ?? []).compactMap { sections.indices.contains($0) ? sections[$0] : nil }
    }

    func devices(containing wayID: Int64) -> [CameraDevice] {
        (devicesByWay[wayID] ?? []).compactMap { devices.indices.contains($0) ? devices[$0] : nil }
    }

    var standaloneDeviceCount: Int { devices.count { $0.relationID == nil } }
    var relationDeviceCount: Int { devices.count { $0.relationID != nil } }

    /// Markers relevant to the current way and position. Bounded so a long section cannot flood
    /// the map. Direction and section identity are preserved. Unknown direction is displayed as a
    /// mapped device but is never converted into an approach warning.
    func markers(for match: RoadMatch, within distance: Double = 900, limit: Int = 6) -> [SpeedEnforcementMarker] {
        var result: [SpeedEnforcementMarker] = []
        for section in sections(containing: match.edge.wayID) where section.direction == match.direction {
            guard let offset = section.offset(for: match) else { continue }
            switch section.kind {
            case .averageSpeed:
                let startDistance = -offset
                if startDistance >= -120 && startDistance <= distance {
                    result.append(.init(id: "rel-\(section.id)-start", relationID: section.id,
                                        kind: section.kind, role: .sectionStart, point: section.entryPoint,
                                        limit: section.limit, passed: startDistance < -8))
                }
                let endDistance = section.length - offset
                if endDistance >= -120 && endDistance <= distance {
                    result.append(.init(id: "rel-\(section.id)-end", relationID: section.id,
                                        kind: section.kind, role: .sectionEnd, point: section.exitPoint,
                                        limit: section.limit, passed: endDistance < -8))
                }
            case .fixedSpeed, .redLight, .combinedSpeedAndRedLight:
                let remaining = section.markerOffset - offset
                guard remaining >= -120, remaining <= distance else { continue }
                result.append(.init(id: section.markerID, relationID: section.id,
                                    kind: section.kind, role: .device, point: section.marker,
                                    limit: section.limit, passed: remaining < -8))
            case .mobileEnforcement:
                continue
            }
            if result.count >= limit { break }
        }
        guard let way = roadGraph.ways[match.edge.wayID] else { return Array(result.prefix(limit)) }
        let offsets = Self.cumulativeOffsets(way)
        guard let total = offsets.last, total > 0 else { return Array(result.prefix(limit)) }
        let currentWayOffset = offsets[min(match.edge.index, offsets.count - 1)]
            + match.fraction * (offsets[min(match.edge.index + 1, offsets.count - 1)] - offsets[min(match.edge.index, offsets.count - 1)])
        let currentTravel = match.direction == .forward ? currentWayOffset : total - currentWayOffset
        for device in devices(containing: match.edge.wayID) {
            for association in device.associations where association.wayID == match.edge.wayID {
                let deviceTravel = match.direction == .forward ? association.wayOffset : total - association.wayOffset
                let remaining = deviceTravel - currentTravel
                guard remaining >= -120, remaining <= distance else { continue }
                if result.contains(where: { $0.id == device.id }) { continue }
                result.append(.init(id: device.id, relationID: device.relationID, kind: device.kind,
                                    role: .device, point: device.point, limit: device.limit,
                                    passed: remaining < -8))
            }
        }
        return Array(result.prefix(limit))
    }

    /// Direction-safe forward approach. It starts on the independently matched way and follows up
    /// to three unambiguous continuations, so a camera on the next OSM way or on a predecessor
    /// segment is still detected early. Ambiguous junctions are not guessed.
    func approach(for match: RoadMatch, speed: Double?, graph: RoadGraph,
                  lead: (SpeedCameraEncounter.Kind) -> Double) -> SpeedCameraEncounter? {
        var candidates: [SpeedCameraEncounter] = []
        for section in sections(containing: match.edge.wayID) where section.direction == match.direction {
            guard let offset = section.offset(for: match) else { continue }
            let remaining = section.kind == .averageSpeed
                ? -offset
                : section.markerOffset - offset
            guard remaining >= 6, remaining <= lead(section.kind) else { continue }
            if section.kind == .averageSpeed, offset >= 0 { continue }
            candidates.append(SpeedCameraEncounter(
                encounterID: section.kind == .averageSpeed ? "rel-\(section.id)-start" : section.markerID,
                relationID: section.id, kind: section.kind,
                point: section.kind == .averageSpeed ? section.entryPoint : section.marker,
                distance: remaining, limit: section.limit
            ))
        }

        var cursor = match
        var accumulated = 0.0
        for depth in 0...3 {
            guard let way = graph.ways[cursor.edge.wayID] else { break }
            let offsets = Self.cumulativeOffsets(way)
            guard let total = offsets.last, total > 0,
                  offsets.indices.contains(cursor.edge.index),
                  offsets.indices.contains(cursor.edge.index + 1) else { break }
            let edgeStart = offsets[cursor.edge.index]
            let edgeEnd = offsets[cursor.edge.index + 1]
            let wayOffset = edgeStart + cursor.fraction * (edgeEnd - edgeStart)
            let currentTravel = cursor.direction == .forward ? wayOffset : total - wayOffset
            let travelBearing = cursor.edge.bearing + (cursor.direction == .forward ? 0 : 180)
            for section in sections(containing: way.id) where section.direction == cursor.direction {
                guard let sectionAtEntry = section.offset(for: cursor) else { continue }
                let base = section.kind == .averageSpeed
                    ? -sectionAtEntry
                    : section.markerOffset - sectionAtEntry
                let remaining = accumulated + base
                guard remaining >= 6, remaining <= lead(section.kind) else { continue }
                if section.kind == .averageSpeed, sectionAtEntry >= 0 { continue }
                let encounterID = section.kind == .averageSpeed
                    ? "rel-\(section.id)-start"
                    : section.markerID
                if candidates.contains(where: { $0.encounterID == encounterID }) { continue }
                candidates.append(SpeedCameraEncounter(
                    encounterID: encounterID, relationID: section.id, kind: section.kind,
                    point: section.kind == .averageSpeed ? section.entryPoint : section.marker,
                    distance: remaining, limit: section.limit
                ))
            }
            for device in devices(containing: way.id) {
                guard let association = device.associations.first(where: { $0.wayID == way.id }) else { continue }
                let deviceTravel = cursor.direction == .forward ? association.wayOffset : total - association.wayOffset
                let remaining = accumulated + deviceTravel - currentTravel
                guard remaining >= 6, remaining <= lead(device.kind) else { continue }
                guard Self.applies(device, association: association, to: cursor.direction,
                                   travelBearing: travelBearing) else { continue }
                candidates.append(SpeedCameraEncounter(
                    encounterID: device.id, relationID: device.relationID ?? device.osmID,
                    kind: device.kind, point: device.point, distance: remaining, limit: device.limit
                ))
            }
            guard depth < 3 else { break }
            let options = graph.forwardEdges(after: cursor)
            guard options.count == 1, let (next, direction) = options.first else { break }
            let entry = RoadMatch(edge: next, direction: direction,
                                  fraction: direction == .forward ? 0 : 1, distance: 0)
            guard graph.connected(cursor, entry) else { break }
            let edgeLength = next.start.distance(to: next.end)
            accumulated += cursor.direction == .forward
                ? max(0, (1 - cursor.fraction) * edgeLength)
                : max(0, cursor.fraction * edgeLength)
            guard accumulated <= lead(.fixedSpeed) + 50 else { break }
            cursor = entry
        }
        return candidates.min { $0.distance < $1.distance }
    }

    private static func applies(_ device: CameraDevice, association: Association,
                                to direction: RoadDirection, travelBearing: Double) -> Bool {
        if device.directionRaw?.lowercased() == "both" { return false }
        if let bearing = device.directionDegrees {
            let delta = abs(NavigationMath.delta(bearing, travelBearing))
            return delta <= 55
        }
        if let roadDirection = association.direction {
            return roadDirection == direction
        }
        return false
    }

    private struct Step {
        let edge: RoadEdge
        let direction: RoadDirection
    }

    private static func section(_ relation: OSMReply.Element, graph: RoadGraph) -> Section? {
        guard let tags = relation.tags, let members = relation.members,
              tags["type"] == "enforcement",
              !tags.keys.contains(where: { $0.contains(":conditional") || $0 == "disused" || $0 == "abandoned" }),
              let kind = kind(tags["enforcement"]) else { return nil }
        let from = members.filter { $0.role == "from" }
        let to = members.filter { $0.role == "to" }
        let devices = members.filter { $0.role == "device" }
        guard from.count == 1, let start = from.first, start.type == "node",
              to.count <= 1, to.allSatisfy({ $0.type == "node" }),
              !devices.isEmpty else { return nil }
        let deviceNodes = devices.filter { $0.type == "node" }
        let endRef: Int64?
        if let end = to.first?.ref {
            endRef = end
        } else if kind != .averageSpeed {
            // The device acts as `to` when it is on the same way as `from` (documented OSM form).
            endRef = deviceNodes.first?.ref
        } else {
            endRef = nil
        }
        guard let end = endRef, start.ref != end else { return nil }
        let allowedWays = Set(members.compactMap { member -> Int64? in
            guard member.role == "section", member.type == "way" else { return nil }
            return member.ref
        })
        guard let path = directedPath(from: start.ref, to: end, in: graph, allowedWays: allowedWays),
              !path.isEmpty else { return nil }

        var segments: [Segment] = []
        var wayOffsets: [Int64: [Double]] = [:]
        var sectionStart = 0.0
        for step in path {
            guard let way = graph.ways[step.edge.wayID] else { return nil }
            let offsets: [Double]
            if let existing = wayOffsets[way.id] {
                offsets = existing
            } else {
                offsets = cumulativeOffsets(way)
                wayOffsets[way.id] = offsets
            }
            guard offsets.indices.contains(step.edge.index + 1) else { return nil }
            segments.append(Segment(wayID: way.id, direction: step.direction, sectionStart: sectionStart,
                                    wayStart: offsets[step.edge.index], wayEnd: offsets[step.edge.index + 1],
                                    startNode: step.edge.startNode, endNode: step.edge.endNode))
            sectionStart += step.edge.start.distance(to: step.edge.end)
        }
        guard sectionStart.isFinite, sectionStart >= (kind == .averageSpeed ? 60 : 5),
              sectionStart <= 20_000,
              let direction = segments.first?.direction,
              segments.allSatisfy({ $0.direction == direction }),
              let firstStep = path.first, let lastStep = path.last else { return nil }

        let entryPoint = direction == .forward ? firstStep.edge.start : firstStep.edge.end
        let exitPoint = direction == .forward ? lastStep.edge.end : lastStep.edge.start

        var devicePoint: GeoPoint?
        var deviceOffset: Double?
        var markerNodeID: Int64?
        for device in deviceNodes {
            let nodePoint = graph.nodes[device.ref].flatMap { node -> GeoPoint? in
                guard let latitude = node.lat, let longitude = node.lon else { return nil }
                return GeoPoint(latitude: latitude, longitude: longitude)
            }
            let offset = sectionOffset(ofNode: device.ref, segments: segments, graph: graph,
                                       wayOffsets: wayOffsets)
                ?? nodePoint.flatMap {
                    projectionOffset(of: $0, segments: segments, graph: graph, wayOffsets: wayOffsets)
                }
            let resolvedPoint = nodePoint ?? offset.flatMap {
                sectionPoint(at: $0, segments: segments, wayOffsets: wayOffsets,
                             graph: graph, fallback: entryPoint)
            }
            guard let resolvedPoint else { continue }
            if devicePoint == nil || (offset ?? -.infinity) > (deviceOffset ?? -.infinity) {
                devicePoint = resolvedPoint
                deviceOffset = offset
                markerNodeID = device.ref
            }
        }
        if devicePoint == nil, let wayDevice = devices.first(where: { $0.type == "way" }) {
            devicePoint = graph.ways[wayDevice.ref].flatMap { way in way.positions.first }
        }
        guard let anyDevice = devicePoint else { return nil }
        let markerOffset: Double
        let marker: GeoPoint
        if kind == .averageSpeed {
            marker = exitPoint
            markerOffset = sectionStart
        } else {
            marker = anyDevice
            markerOffset = min(sectionStart, max(0, deviceOffset ?? sectionStart))
        }
        let limit = tags["maxspeed"].map(RoadSpeedLimit.init).flatMap { $0.numeric != nil ? $0 : nil }
            ?? deviceNodes.compactMap { graph.nodes[$0.ref]?.tags?["maxspeed"] }
                .compactMap({ RoadSpeedLimit($0) }).first { $0.numeric != nil }
        return Section(id: relation.id, kind: kind, direction: direction, length: sectionStart,
                       entryPoint: entryPoint, exitPoint: exitPoint, marker: marker,
                       markerOffset: markerOffset,
                       markerID: markerNodeID.map { "node-\($0)" } ?? "rel-\(relation.id)-device",
                       limit: limit, segments: segments, wayOffsets: wayOffsets)
    }

    private static func kind(_ value: String?) -> SpeedCameraEncounter.Kind? {
        switch value {
        case "maxspeed": .fixedSpeed
        case "traffic_signals", "red_light_camera": .redLight
        case "average_speed": .averageSpeed
        default: nil
        }
    }

    private static func limit(_ tags: [String: String]) -> RoadSpeedLimit? {
        guard !tags.keys.contains(where: { $0.hasPrefix("maxspeed") && $0.contains(":conditional") }),
              let raw = tags["maxspeed"] else { return nil }
        let parsed = RoadSpeedLimit(raw)
        return parsed.numeric == nil ? nil : parsed
    }

    private static func merge(_ existing: CameraDevice, _ incoming: CameraDevice) -> CameraDevice {
        let kind: SpeedCameraEncounter.Kind
        if existing.kind != incoming.kind,
           [existing.kind, incoming.kind].allSatisfy({ $0 == .fixedSpeed || $0 == .redLight }) {
            kind = .combinedSpeedAndRedLight
        } else {
            kind = existing.kind == .fixedSpeed ? incoming.kind : existing.kind
        }
        return CameraDevice(
            id: existing.id, osmID: existing.osmID, kind: kind, point: existing.point,
            limit: existing.limit ?? incoming.limit,
            directionDegrees: existing.directionDegrees ?? incoming.directionDegrees,
            directionRaw: existing.directionRaw ?? incoming.directionRaw,
            relationID: existing.relationID ?? incoming.relationID,
            associations: existing.associations.isEmpty ? incoming.associations : existing.associations
        )
    }

    private static func associations(node: Int64, point: GeoPoint, graph: RoadGraph,
                                     nodeWays: [Int64: [(wayID: Int64, index: Int)]],
                                     tagDirection: String?) -> [Association] {
        var result: [Association] = []
        let tag = tagDirection?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        for entry in (nodeWays[node] ?? []).sorted(by: { $0.wayID < $1.wayID }) {
            guard let way = graph.ways[entry.wayID], way.positions.indices.contains(entry.index) else { continue }
            let offsets = cumulativeOffsets(way)
            let wayOffset = offsets.indices.contains(entry.index) ? offsets[entry.index] : 0
            var direction: RoadDirection?
            if tag == "forward" { direction = .forward }
            if tag == "backward" { direction = .backward }
            if direction == nil { direction = way.oneWay }
            result.append(Association(wayID: way.id, wayOffset: wayOffset, direction: direction, onRoad: true))
        }
        if result.isEmpty {
            var best: (distance: Double, association: Association)?
            for edge in graph.candidates(at: point, radius: 22) {
                guard let way = graph.ways[edge.wayID] else { continue }
                let projection = NavigationMath.project(point, from: edge.start, to: edge.end)
                guard projection.distance <= 18 else { continue }
                let offsets = cumulativeOffsets(way)
                guard offsets.indices.contains(edge.index + 1) else { continue }
                let wayOffset = offsets[edge.index]
                    + projection.fraction * (offsets[edge.index + 1] - offsets[edge.index])
                var direction: RoadDirection?
                if tag == "forward" { direction = .forward }
                if tag == "backward" { direction = .backward }
                if direction == nil { direction = way.oneWay }
                let association = Association(wayID: way.id, wayOffset: wayOffset,
                                              direction: direction, onRoad: false)
                if best == nil || projection.distance < (best?.distance ?? .infinity) {
                    best = (projection.distance, association)
                }
            }
            if let best { result.append(best.association) }
        }
        return result
    }

    private static func cumulativeOffsets(_ way: RoadWay) -> [Double] {
        var result = [0.0]
        result.reserveCapacity(way.positions.count)
        var total = 0.0
        for (a, b) in zip(way.positions, way.positions.dropFirst()) {
            total += a.distance(to: b)
            result.append(total)
        }
        return result
    }

    /// Unique directed path bound to the loaded tile. A relation with more than one possible path
    /// is rejected rather than guessed. The bound keeps a malformed relation from exploring the
    /// whole graph.
    private static func directedPath(from start: Int64, to end: Int64, in graph: RoadGraph,
                                     allowedWays: Set<Int64>) -> [Step]? {
        guard start != end else { return nil }
        struct State {
            let node: Int64
            let steps: [Step]
            let visited: Set<Int64>
            let length: Double
        }
        var queue = [State(node: start, steps: [], visited: [start], length: 0)]
        var head = 0
        var found: [[Step]] = []
        while head < queue.count, found.count < 2 {
            let state = queue[head]
            head += 1
            if state.steps.count > 256 || state.length > 20_000 { continue }
            if state.node == end, !state.steps.isEmpty {
                found.append(state.steps)
                continue
            }
            for edge in graph.edges(at: state.node) {
                let direction: RoadDirection = edge.startNode == state.node ? .forward : .backward
                guard let way = graph.ways[edge.wayID], way.allowsDriving(direction) else { continue }
                if !allowedWays.isEmpty, !allowedWays.contains(edge.wayID) { continue }
                let next = edge.exit(direction)
                if state.visited.contains(next) { continue }
                if let last = state.steps.last, last.edge.wayID == edge.wayID,
                   last.edge.index == edge.index, last.direction != direction { continue }
                var visited = state.visited
                visited.insert(next)
                queue.append(State(node: next, steps: state.steps + [Step(edge: edge, direction: direction)],
                                   visited: visited, length: state.length + edge.start.distance(to: edge.end)))
                if queue.count > 20_000 { return nil }
            }
        }
        guard found.count == 1 else { return nil }
        return found[0]
    }

    private static func sectionOffset(ofNode node: Int64, segments: [Segment], graph: RoadGraph,
                                      wayOffsets: [Int64: [Double]]) -> Double? {
        for segment in segments {
            guard let way = graph.ways[segment.wayID],
                  let index = way.nodes.firstIndex(of: node),
                  let offsets = wayOffsets[way.id],
                  offsets.indices.contains(index) else { continue }
            let wayOffset = offsets[index]
            if segment.direction == .forward,
               wayOffset >= segment.wayStart - 0.5, wayOffset <= segment.wayEnd + 0.5 {
                return segment.sectionStart + (wayOffset - segment.wayStart)
            }
            if segment.direction == .backward,
               wayOffset >= segment.wayStart - 0.5, wayOffset <= segment.wayEnd + 0.5 {
                return segment.sectionStart + (segment.wayEnd - wayOffset)
            }
        }
        return nil
    }

    private static func projectionOffset(of point: GeoPoint, segments: [Segment], graph: RoadGraph,
                                         wayOffsets: [Int64: [Double]]) -> Double? {
        var best: (distance: Double, offset: Double)?
        for segment in segments {
            guard let way = graph.ways[segment.wayID],
                  let offsets = wayOffsets[way.id], offsets.count >= 2 else { continue }
            for index in 0..<(way.positions.count - 1) {
                let a = way.positions[index]
                let b = way.positions[index + 1]
                let projection = NavigationMath.project(point, from: a, to: b)
                let wayOffset = offsets[index] + projection.fraction * (offsets[index + 1] - offsets[index])
                let sectionOffset = segment.direction == .forward
                    ? segment.sectionStart + (wayOffset - segment.wayStart)
                    : segment.sectionStart + (segment.wayEnd - wayOffset)
                guard sectionOffset >= segment.sectionStart - 0.5 else { continue }
                if projection.distance <= 35, best == nil || projection.distance < (best?.distance ?? .infinity) {
                    best = (projection.distance, sectionOffset)
                }
            }
        }
        return best?.offset
    }

    private static func sectionPoint(at offset: Double, segments: [Segment], wayOffsets: [Int64: [Double]],
                                     graph: RoadGraph, fallback: GeoPoint) -> GeoPoint {
        guard offset.isFinite, offset >= 0 else { return fallback }
        for segment in segments {
            guard offset >= segment.sectionStart,
                  let way = graph.ways[segment.wayID],
                  let offsets = wayOffsets[way.id] else { continue }
            let relative = offset - segment.sectionStart
            let wayOffset = segment.direction == .forward ? segment.wayStart + relative : segment.wayEnd - relative
            guard wayOffset.isFinite, wayOffset >= 0, wayOffset <= offsets.last ?? 0 else { continue }
            for index in 0..<(way.positions.count - 1) {
                guard wayOffset >= offsets[index], wayOffset <= offsets[index + 1] else { continue }
                let span = offsets[index + 1] - offsets[index]
                let fraction = span > 0 ? (wayOffset - offsets[index]) / span : 0
                return NavigationMath.interpolate(way.positions[index], way.positions[index + 1], fraction)
            }
        }
        return fallback
    }
}

/// Tracks one verified average-speed section by relation identity. The tracker never resets just
/// because the matched OSM way changes, and never fabricates distance during a GPS gap.
struct AverageSpeedZoneTracker {
    struct Reading: Equatable, Sendable {
        let relationID: Int64
        let meanSpeed: Double?
        let remaining: Double
        let limit: RoadSpeedLimit?
        let isPartial: Bool
        let confidence: Double
        let progress: Double
        let observedDistance: Double
        let elapsed: TimeInterval
        let entered: Bool
        let completed: Bool
    }

    private struct Track {
        let id: Int64
        let length: Double
        var entryTime: ContinuousClock.Instant?
        var entryOffset: Double?
        var firstObservedOffset: Double
        var firstObservedTime: ContinuousClock.Instant
        var lastOffset: Double
        var lastTime: ContinuousClock.Instant
        var beforeEntry: (offset: Double, time: ContinuousClock.Instant)?
        var enteredAnnounced = false
    }

    private var track: Track?

    var activeRelationID: Int64? { track?.id }

    mutating func update(section: SpeedCameraProvider.Section?, offset: Double?,
                         time: ContinuousClock.Instant) -> Reading? {
        guard let section, let offset, offset.isFinite else { clear(); return nil }
        let gap = track.map { $0.lastTime.duration(to: time).secondsValue } ?? 0
        if var existing = track, existing.id == section.id {
            // A graph refresh may rebuild an equivalent section. Keep the measurement only when
            // the accepted coverage is demonstrably the same length; otherwise restart honestly.
            if abs(existing.length - section.length) > 5 {
                existing.entryTime = nil
                existing.entryOffset = nil
                existing.firstObservedOffset = offset
                existing.firstObservedTime = time
                existing.beforeEntry = nil
            }
            // Reversal inside the section invalidates the measurement.
            if offset < existing.lastOffset - 10 { clear(); return nil }
            // A long gap keeps the section visible but removes the measured average. The next
            // valid fix starts a clearly labelled partial observation.
            if gap > 12 {
                existing.entryTime = nil
                existing.entryOffset = nil
                existing.firstObservedOffset = offset
                existing.firstObservedTime = time
                existing.lastOffset = offset
                existing.lastTime = time
                existing.beforeEntry = nil
                existing.enteredAnnounced = true
                track = existing
                return reading(section, track: existing, offset: offset, time: time, completed: false)
            }
            if offset > section.length {
                let result = reading(section, track: existing, offset: section.length, time: time, completed: true)
                clear()
                return result
            }
            if offset < 0 {
                existing.beforeEntry = (offset, time)
                existing.lastOffset = offset
                existing.lastTime = time
                track = existing
                return nil
            }
            if existing.entryTime == nil {
                if let before = existing.beforeEntry, before.offset < 0, offset >= 0,
                   -before.offset <= 40, offset <= 40,
                   before.time.duration(to: time).secondsValue <= 4 {
                    let span = offset - before.offset
                    let fraction = span > 0 ? (-before.offset) / span : 1
                    let entry = before.time.advanced(by: .seconds(before.time.duration(to: time).secondsValue * fraction))
                    existing.entryTime = entry
                    existing.entryOffset = 0
                    existing.firstObservedOffset = 0
                    existing.firstObservedTime = entry
                } else {
                    // Started inside the section: keep an honest partial observation.
                    existing.firstObservedOffset = min(existing.firstObservedOffset, offset)
                }
            }
            existing.lastOffset = offset
            existing.lastTime = time
            let result = reading(section, track: existing, offset: offset, time: time, completed: false)
            if result.entered { existing.enteredAnnounced = true }
            track = existing
            return result
        }

        // New section.
        if offset < 0 {
            track = Track(id: section.id, length: section.length, entryTime: nil, entryOffset: nil,
                          firstObservedOffset: offset, firstObservedTime: time,
                          lastOffset: offset, lastTime: time, beforeEntry: (offset, time))
            return nil
        }
        var newTrack = Track(id: section.id, length: section.length, entryTime: nil, entryOffset: nil,
                             firstObservedOffset: offset, firstObservedTime: time,
                             lastOffset: offset, lastTime: time, beforeEntry: nil,
                             enteredAnnounced: false)
        let result = reading(section, track: newTrack, offset: offset, time: time, completed: false)
        newTrack.enteredAnnounced = true
        track = newTrack
        return result
    }

    mutating func clear() { track = nil }

    private func reading(_ section: SpeedCameraProvider.Section, track: Track, offset: Double,
                         time: ContinuousClock.Instant, completed: Bool) -> Reading {
        let baseOffset = track.entryOffset ?? track.firstObservedOffset
        let baseTime = track.entryTime ?? track.firstObservedTime
        let elapsed = max(0, baseTime.duration(to: time).secondsValue)
        let distance = max(0, offset - baseOffset)
        let mean = track.entryTime != nil && elapsed >= 3 && distance > 0 ? distance / elapsed : nil
        let partial = track.entryTime == nil
        let confidence: Double
        if completed {
            confidence = 1.0
        } else if partial {
            confidence = 0.55
        } else if elapsed > 0 && track.lastTime.duration(to: time).secondsValue > 6 {
            confidence = 0.4
        } else {
            confidence = 1.0
        }
        let entered = !track.enteredAnnounced && !completed
        return Reading(relationID: section.id, meanSpeed: mean,
                       remaining: max(0, section.length - offset), limit: section.limit,
                       isPartial: partial, confidence: confidence,
                       progress: section.length > 0 ? min(1, max(0, offset / section.length)) : 0,
                       observedDistance: distance, elapsed: elapsed,
                       entered: entered, completed: completed)
    }
}

private extension Duration {
    var secondsValue: Double { Double(components.seconds) + Double(components.attoseconds) / 1e18 }
}
