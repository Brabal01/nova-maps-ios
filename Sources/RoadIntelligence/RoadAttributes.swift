import Foundation

enum RoadTollStatus: String, Codable, Equatable, Sendable {
    case no
    case yes
    case unknown
}

enum RoadSurface: String, Codable, Equatable, Sendable {
    case paved
    case asphalt
    case concrete
    case cobblestone
    case unpaved
    case gravel
    case dirt
    case grass
    case unknown

    var isUnpaved: Bool {
        switch self {
        case .unpaved, .gravel, .dirt, .grass: true
        default: false
        }
    }
}

enum RoadAccess: String, Codable, Equatable, Sendable {
    case open
    case destination
    case privateAccess
    case restricted
    case unknown
}

/// A typed, source-backed restriction. Unknown or conditional values are omitted rather than
/// guessed; an absent attribute never means "no restriction".
struct RoadRestriction: Equatable, Hashable, Sendable, Identifiable {
    enum Kind: String, Codable, Equatable, Hashable, Sendable {
        case height
        case width
        case weight
        case length
        case access
    }

    enum Value: Equatable, Hashable, Sendable {
        case meters(Double)
        case tonnes(Double)
        case text(String)
    }

    let kind: Kind
    let value: Value
    let raw: String

    var id: String { "\(kind.rawValue)-\(raw)" }

    var priority: Int {
        switch kind {
        case .access: 0
        case .height: 1
        case .weight: 2
        case .width: 3
        case .length: 4
        }
    }

    var title: String {
        switch kind {
        case .height: String(localized: "Height limit")
        case .width: String(localized: "Width limit")
        case .weight: String(localized: "Weight limit")
        case .length: String(localized: "Length limit")
        case .access: String(localized: "Access restriction")
        }
    }

    var numericMeters: Double? {
        if case let .meters(value) = value { return value }
        return nil
    }

    var numericTonnes: Double? {
        if case let .tonnes(value) = value { return value }
        return nil
    }

    var accessText: String? {
        if case let .text(value) = value { return value }
        return nil
    }
}

/// Typed OSM road attributes for the currently matched way. Every field is optional or explicitly
/// unknown; the parser never invents a value that the source does not establish.
struct RoadAttributes: Equatable, Sendable {
    let roadClass: String?
    let surface: RoadSurface?
    let access: RoadAccess
    let toll: RoadTollStatus
    let advisoryLimit: RoadSpeedLimit?
    let layer: Int?
    let lanes: Int?
    let isBridge: Bool
    let isTunnel: Bool
    let oneway: RoadDirection?
    let destination: String?
    let restrictions: [RoadRestriction]

    var mostImportantRestriction: RoadRestriction? {
        restrictions.min { $0.priority < $1.priority }
    }

    static func parse(_ way: RoadWay, direction: RoadDirection) -> RoadAttributes {
        let tags = way.tags
        let suffix = direction.rawValue
        let structure = way.structure()
        var restrictions: [RoadRestriction] = []

        if let height = lengthMeters(tags["maxheight"], maximum: 12),
           !hasConditional(tags, prefix: "maxheight") {
            restrictions.append(RoadRestriction(kind: .height, value: .meters(height),
                                                raw: tags["maxheight"] ?? ""))
        }
        if let width = lengthMeters(tags["maxwidth"], maximum: 12),
           !hasConditional(tags, prefix: "maxwidth") {
            restrictions.append(RoadRestriction(kind: .width, value: .meters(width),
                                                raw: tags["maxwidth"] ?? ""))
        }
        if let weight = weightTonnes(tags["maxweight"]),
           !hasConditional(tags, prefix: "maxweight") {
            restrictions.append(RoadRestriction(kind: .weight, value: .tonnes(weight),
                                                raw: tags["maxweight"] ?? ""))
        }
        if let length = lengthMeters(tags["maxlength"], maximum: 30),
           !hasConditional(tags, prefix: "maxlength") {
            restrictions.append(RoadRestriction(kind: .length, value: .meters(length),
                                                raw: tags["maxlength"] ?? ""))
        }

        let access = accessStatus(tags, direction: direction)
        if access == .restricted || access == .privateAccess || access == .destination {
            let raw = directionalValue(tags, keys: ["motorcar", "motor_vehicle", "vehicle", "access"],
                                       suffix: suffix) ?? access.rawValue
            let display: String
            switch access {
            case .destination: display = String(localized: "Destination only")
            case .privateAccess: display = String(localized: "Private access")
            case .restricted: display = String(localized: "Restricted access")
            default: display = raw
            }
            restrictions.append(RoadRestriction(kind: .access, value: .text(display), raw: raw))
        }

        return RoadAttributes(
            roadClass: (tags["highway"] ?? "").trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty,
            surface: surfaceStatus(tags["surface"]),
            access: access,
            toll: tollStatus(tags, direction: direction),
            advisoryLimit: tags["maxspeed:advisory"].map { RoadSpeedLimit($0) }
                .flatMap { $0 == .unsupported ? nil : $0 },
            layer: Int(tags["layer"] ?? "").flatMap { (-10...10).contains($0) ? $0 : nil },
            lanes: Int(tags["lanes:\(suffix)"] ?? tags["lanes"] ?? "")
                .flatMap { (1...12).contains($0) ? $0 : nil },
            isBridge: structure == .bridge,
            isTunnel: structure == .tunnel,
            oneway: way.oneWay,
            destination: (tags["destination:\(suffix)"] ?? tags["destination"])
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .flatMap { $0.isEmpty ? nil : $0 },
            restrictions: restrictions.sorted { $0.priority < $1.priority }
        )
    }

    private static func hasConditional(_ tags: [String: String], prefix: String) -> Bool {
        tags.keys.contains { $0.hasPrefix("\(prefix):conditional") }
    }

    private static func directionalValue(_ tags: [String: String], keys: [String],
                                         suffix: String) -> String? {
        for key in keys {
            if let value = tags["\(key):\(suffix)"], !value.isEmpty { return value }
        }
        for key in keys {
            if let value = tags[key], !value.isEmpty { return value }
        }
        return nil
    }

    private static func accessStatus(_ tags: [String: String], direction: RoadDirection) -> RoadAccess {
        let relevant = ["motorcar", "motor_vehicle", "vehicle", "access"]
        if tags.keys.contains(where: { key in
            relevant.contains { key.hasPrefix("\($0):") && key.contains(":conditional") }
        }) {
            return .unknown
        }
        guard let raw = directionalValue(tags, keys: relevant, suffix: direction.rawValue) else {
            return .unknown
        }
        switch raw.lowercased() {
        case "yes", "designated", "permissive", "official": return .open
        case "destination", "customers", "delivery": return .destination
        case "private": return .privateAccess
        case "no", "agricultural", "forestry", "restricted": return .restricted
        default: return .unknown
        }
    }

    private static func tollStatus(_ tags: [String: String], direction: RoadDirection) -> RoadTollStatus {
        if tags.keys.contains(where: { $0.hasPrefix("toll") && $0.contains(":conditional") }) {
            return .unknown
        }
        let suffix = direction.rawValue
        for key in ["toll:motorcar:\(suffix)", "toll:motorcar", "toll:\(suffix)", "toll"] {
            guard let value = tags[key]?.lowercased() else { continue }
            switch value {
            case "yes", "true", "1": return .yes
            case "no", "false", "0": return .no
            default: return .unknown
            }
        }
        return .unknown
    }

    private static func surfaceStatus(_ raw: String?) -> RoadSurface? {
        guard let value = raw?.lowercased().trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        switch value {
        case "asphalt", "chipseal": return .asphalt
        case "concrete", "concrete:plates", "concrete:lanes": return .concrete
        case "paved", "paving_stones", "sett", "cobblestone", "unhewn_cobblestone": return .cobblestone
        case "unpaved", "compacted", "fine_gravel": return .unpaved
        case "gravel", "pebblestone": return .gravel
        case "dirt", "earth", "ground", "sand", "mud": return .dirt
        case "grass", "woodchips": return .grass
        default: return .unknown
        }
    }

    /// Parses metric or imperial lengths into meters. Values outside the plausible range are
    /// rejected rather than shown as a restriction.
    static func lengthMeters(_ raw: String?, maximum: Double) -> Double? {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        let lower = value.lowercased().replacingOccurrences(of: ",", with: ".")
        var meters: Double?
        if lower.contains("'") {
            let parts = lower.split(separator: "'", maxSplits: 1, omittingEmptySubsequences: false)
            if let feet = Double(parts[0]) {
                let inchesPart = parts.count > 1
                    ? String(parts[1]).replacingOccurrences(of: "\"", with: "")
                    : "0"
                let inches = Double(inchesPart.trimmingCharacters(in: .whitespaces)) ?? 0
                meters = feet * 0.3048 + inches * 0.0254
            }
        } else if lower.contains("ft") {
            if let amount = number(lower) { meters = amount * 0.3048 }
        } else if lower.contains("cm") {
            if let amount = number(lower) { meters = amount / 100 }
        } else if lower.contains("mm") {
            if let amount = number(lower) { meters = amount / 1000 }
        } else {
            meters = number(lower)
        }
        guard let meters, meters.isFinite, meters > 0, meters <= maximum else { return nil }
        return meters
    }

    static func weightTonnes(_ raw: String?) -> Double? {
        guard let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        let lower = value.lowercased().replacingOccurrences(of: ",", with: ".")
        var tonnes: Double?
        if lower.contains("kg") {
            if let amount = number(lower) { tonnes = amount / 1_000 }
        } else if lower.contains("lb") {
            if let amount = number(lower) { tonnes = amount * 0.000453592 }
        } else {
            tonnes = number(lower)
        }
        guard let tonnes, tonnes.isFinite, tonnes > 0, tonnes <= 100 else { return nil }
        return tonnes
    }

    private static func number(_ text: String) -> Double? {
        let stripped = text.replacingOccurrences(of: #"[^0-9.\-]"#, with: "", options: .regularExpression)
        return Double(stripped)
    }
}

/// Canonical presentation model for a mapped restriction or sign. It is built only from typed
/// attributes or direction-verified road objects; geometry alone never creates a sign.
enum RoadSign: Equatable, Hashable, Sendable, Identifiable {
    case restriction(RoadRestriction)
    case stop
    case giveWay
    case railwayCrossing(CrossingProtection)

    var id: String {
        switch self {
        case let .restriction(restriction): "restriction-\(restriction.id)"
        case .stop: "stop-sign"
        case .giveWay: "give-way-sign"
        case let .railwayCrossing(protection): "crossing-\(protection.rawValue)"
        }
    }

    var title: String {
        switch self {
        case let .restriction(restriction): restriction.title
        case .stop: String(localized: "Stop sign")
        case .giveWay: String(localized: "Give way")
        case let .railwayCrossing(protection):
            switch protection {
            case .barrier: String(localized: "Railway crossing with barriers")
            case .protected: String(localized: "Protected railway crossing")
            case .unprotected: String(localized: "Unprotected railway crossing")
            case .unspecified: String(localized: "Railway crossing")
            }
        }
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
