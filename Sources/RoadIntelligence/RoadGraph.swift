import Foundation

/// A repeatable request region, derived only from a device fix.
struct RoadTile: Codable, Hashable, Sendable {
    private static let scale = 50.0
    let row: Int
    let column: Int
    let includesEnforcement: Bool

    init?(at point: GeoPoint, includesEnforcement: Bool = false) {
        guard abs(point.latitude) < 80, abs(point.longitude) < 179.97 else { return nil }
        row = Int(floor(point.latitude * Self.scale))
        column = Int(floor(point.longitude * Self.scale))
        self.includesEnforcement = includesEnforcement
    }

    var key: String { "\(row)_\(column)" + (includesEnforcement ? "_enforcement" : "") }

    var bounds: RoadBounds {
        let south = Double(row) / Self.scale
        let west = Double(column) / Self.scale
        // The overlap covers realistic GPS error close to tile boundaries.
        return RoadBounds(south: south - 0.002, west: west - 0.002,
                          north: south + 0.022, east: west + 0.022)
    }
}

struct RoadBounds: Equatable, Sendable {
    let south: Double
    let west: Double
    let north: Double
    let east: Double

    var overpass: String {
        [south, west, north, east].map {
            String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), $0)
        }.joined(separator: ",")
    }
}

struct OSMReply: Decodable, Sendable {
    struct Metadata: Decodable, Sendable {
        let timestamp_osm_base: String
    }

    struct Element: Decodable, Sendable {
        struct Coordinate: Decodable, Sendable {
            let lat: Double
            let lon: Double
        }

        struct Member: Decodable, Sendable {
            let type: String
            let ref: Int64
            let role: String
        }

        let type: String
        let id: Int64
        let lat: Double?
        let lon: Double?
        let nodes: [Int64]?
        let geometry: [Coordinate?]?
        let members: [Member]?
        let tags: [String: String]?
    }

    let osm3s: Metadata
    let elements: [Element]
    let remark: String?
}

struct RoadOrigin: Equatable, Sendable {
    let wayID: Int64
    let fetchedAt: Date
    let osmBase: Date
    let tile: RoadTile
    let direction: RoadDirection
}

enum RoadDirection: String, Equatable, Hashable, Codable, Sendable {
    case forward, backward
}

struct RoadWay: Sendable {
    let id: Int64
    let nodes: [Int64]
    let positions: [GeoPoint]
    let tags: [String: String]

    var oneWay: RoadDirection? {
        switch tags["oneway"] {
        case "yes", "1", "true": .forward
        case "-1": .backward
        case nil: tags["junction"] == "roundabout" || tags["highway"] == "motorway" ? .forward : nil
        default: nil
        }
    }

    func allowsDriving(_ direction: RoadDirection) -> Bool {
        guard oneWay == nil || direction == oneWay else { return false }
        // A conditional or vehicle-specific direction can invalidate the generic direction.
        guard !tags.keys.contains(where: { $0.hasPrefix("oneway:") }),
              tags["oneway"].map({ ["yes", "no", "1", "0", "true", "false", "-1"].contains($0) }) ?? true else {
            return false
        }
        for key in ["motorcar", "motor_vehicle", "vehicle", "access"] {
            let directional = "\(key):\(direction.rawValue)"
            if tags["\(directional):conditional"] != nil || tags["\(key):conditional"] != nil { return false }
            if let value = tags[directional] ?? tags[key] {
                return ["yes", "designated", "permissive", "destination", "customers", "delivery"].contains(value)
            }
        }
        return tags["highway"] != "track"
    }

    func displayName(language: String) -> String? {
        [tags["name:\(language)"], tags["name"], tags["ref"], tags["int_ref"]]
            .compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
    }

    func structure() -> RoadStructure? {
        if let tunnel = tags["tunnel"], tunnel != "no", !tunnel.isEmpty { return .tunnel }
        if let bridge = tags["bridge"], bridge != "no", !bridge.isEmpty { return .bridge }
        return nil
    }
}

enum RoadStructure: Equatable, Sendable { case tunnel, bridge }

struct RoadEdge: Sendable {
    let wayID: Int64
    let index: Int
    let startNode: Int64
    let endNode: Int64
    let start: GeoPoint
    let end: GeoPoint
    let bearing: Double

    func entry(_ direction: RoadDirection) -> Int64 { direction == .forward ? startNode : endNode }
    func exit(_ direction: RoadDirection) -> Int64 { direction == .forward ? endNode : startNode }
}

struct RoadGraph: Sendable {
    private struct Cell: Hashable {
        static let scale = 500.0
        let row: Int
        let column: Int

        init(row: Int, column: Int) {
            self.row = row
            self.column = column
        }

        init(_ latitude: Double, _ longitude: Double) {
            row = Int(floor(latitude * Self.scale))
            column = Int(floor(longitude * Self.scale))
        }
    }

    let tile: RoadTile
    let fetchedAt: Date
    let osmBase: Date
    let ways: [Int64: RoadWay]
    let nodes: [Int64: OSMReply.Element]
    let relations: [OSMReply.Element]
    private let index: [Cell: [RoadEdge]]
    private let incident: [Int64: [RoadEdge]]

    init(data: Data, tile: RoadTile, fetchedAt: Date) throws {
        let result = try JSONDecoder().decode(OSMReply.self, from: data)
        guard result.remark == nil,
              let osmBase = ISO8601DateFormatter().date(from: result.osm3s.timestamp_osm_base),
              osmBase <= fetchedAt.addingTimeInterval(300), result.elements.count <= 30_000 else {
            throw RoadDataError.invalidData
        }
        self.tile = tile
        self.fetchedAt = fetchedAt
        self.osmBase = osmBase
        var ways = [Int64: RoadWay]()
        var nodes = [Int64: OSMReply.Element]()
        var relations = [OSMReply.Element]()
        var index = [Cell: [RoadEdge]]()
        let bounds = tile.bounds
        let tileMin = Cell(bounds.south, bounds.west)
        let tileMax = Cell(bounds.north, bounds.east)
        var incident = [Int64: [RoadEdge]]()
        var vertexCount = 0
        var entryCount = 0

        for item in result.elements {
            switch item.type {
            case "node": nodes[item.id] = item
            case "relation":
                if !relations.contains(where: { $0.id == item.id }) { relations.append(item) }
            case "way":
                guard ways[item.id] == nil else { continue }
                // The enforcement query can return section ways that are not drivable roads.
                // Non-road members are ignored; a drivable way with invalid geometry remains a
                // hard data-integrity failure and must not be partially accepted.
                guard let tags = item.tags, tags["highway"] != nil else { continue }
                guard let ids = item.nodes, let geometry = item.geometry,
                      ids.count == geometry.count, ids.count >= 2 else {
                    throw RoadDataError.invalidData
                }
                vertexCount += ids.count
                guard vertexCount <= 90_000 else { throw RoadDataError.invalidData }
                let points = geometry.compactMap { position in
                    position.flatMap { GeoPoint(latitude: $0.lat, longitude: $0.lon) }
                }
                guard points.count == ids.count else { throw RoadDataError.invalidData }
                ways[item.id] = RoadWay(id: item.id, nodes: ids, positions: points, tags: tags)
                for offset in 0..<(ids.count - 1) {
                    let a = points[offset], b = points[offset + 1]
                    guard a != b else { continue }
                    let lower = Cell(min(a.latitude, b.latitude), min(a.longitude, b.longitude))
                    let upper = Cell(max(a.latitude, b.latitude), max(a.longitude, b.longitude))
                    let south = max(tileMin.row, lower.row), north = min(tileMax.row, upper.row)
                    let west = max(tileMin.column, lower.column), east = min(tileMax.column, upper.column)
                    guard south <= north, west <= east else { continue }
                    let edge = RoadEdge(wayID: item.id, index: offset, startNode: ids[offset], endNode: ids[offset + 1],
                                        start: a, end: b, bearing: NavigationMath.bearing(a, b))
                    incident[edge.startNode, default: []].append(edge)
                    incident[edge.endNode, default: []].append(edge)
                    entryCount += (north - south + 1) * (east - west + 1)
                    guard entryCount <= 200_000 else { throw RoadDataError.invalidData }
                    for row in south...north {
                        for column in west...east {
                            let cell = Cell(row: row, column: column)
                            index[cell, default: []].append(edge)
                        }
                    }
                }
            default: continue
            }
        }
        self.ways = ways
        self.nodes = nodes
        self.relations = relations
        self.index = index
        self.incident = incident
    }

    func candidates(at point: GeoPoint, radius: Double) -> [RoadEdge] {
        guard radius.isFinite, radius >= 0 else { return [] }
        let safeRadius = min(2_500, radius)
        let latitude = safeRadius / 110_000
        let longitude = latitude / max(0.15, cos(point.latitude * .pi / 180))
        let lower = Cell(point.latitude - latitude, point.longitude - longitude)
        let upper = Cell(point.latitude + latitude, point.longitude + longitude)
        guard lower.row <= upper.row, lower.column <= upper.column else { return [] }
        var seen = [Int64: Set<Int>]()
        var result = [RoadEdge]()
        for row in lower.row...upper.row {
            for column in lower.column...upper.column {
                for edge in index[Cell(row: row, column: column)] ?? [] {
                    if seen[edge.wayID, default: []].insert(edge.index).inserted { result.append(edge) }
                }
            }
        }
        return result
    }
}



extension RoadGraph {
    var indexedNodeCount: Int { incident.count }

    func edges(at node: Int64) -> [RoadEdge] { incident[node] ?? [] }

    func forwardEdges(after match: RoadMatch) -> [(RoadEdge, RoadDirection)] {
        let node = match.edge.exit(match.direction)
        return (incident[node] ?? []).compactMap { edge in
            guard edge.wayID != match.edge.wayID || edge.index != match.edge.index else { return nil }
            let direction: RoadDirection = edge.startNode == node ? .forward : .backward
            guard ways[edge.wayID]?.allowsDriving(direction) == true else { return nil }
            return (edge, direction)
        }
    }
}
