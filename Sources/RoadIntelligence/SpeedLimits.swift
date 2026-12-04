import Foundation

enum RoadSpeedLimit: Codable, Equatable, Sendable {
    case kilometers(Int), miles(Int), unlimited, electronic, variable, walking, unsupported

    var numeric: (value: Int, symbol: String)? {
        switch self {
        case .kilometers(let value): (value, "km/h")
        case .miles(let value): (value, "mph")
        default: nil
        }
    }

    var metersPerSecond: Double? {
        switch self {
        case .kilometers(let value): Double(value) / 3.6
        case .miles(let value): Double(value) * 0.44704
        default: nil
        }
    }

    init(_ raw: String) {
        let value = raw.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        switch value {
        case "none": self = .unlimited
        case "signals": self = .electronic
        case "variable": self = .variable
        case "walk": self = .walking
        default:
            let parts = value.split(whereSeparator: \.isWhitespace)
            guard (1...2).contains(parts.count), let amount = Int(parts[0]), (1...250).contains(amount) else {
                self = .unsupported
                return
            }
            if parts.count == 1 || parts[1] == "km/h" { self = .kilometers(amount) }
            else if parts[1] == "mph", amount <= 155 { self = .miles(amount) }
            else { self = .unsupported }
        }
    }
}

enum SpeedLimitResolver {
    static func resolve(_ way: RoadWay, direction: RoadDirection, at date: Date, zone: TimeZone?) -> RoadSpeedLimit? {
        let tags = way.tags
        let suffix = direction.rawValue
        // Unknown category-specific limits can change the applicable value.
        guard !tags.keys.contains(where: { key in
            key.hasPrefix("maxspeed:motorcar:") || key.hasPrefix("maxspeed:motor_vehicle:") ||
            key.hasPrefix("maxspeed:vehicle:") || ["maxspeed:motorcar", "maxspeed:motor_vehicle", "maxspeed:vehicle", "maxspeed:conditional:\(suffix)"].contains(key)
        }) else { return nil }
        let general = tags["maxspeed"].map(RoadSpeedLimit.init)
        let directional = tags["maxspeed:\(suffix)"].map(RoadSpeedLimit.init)
        // Evaluate both conditions before choosing a result. An unrecognized rule may override a base value.
        guard let commonRule = ConditionalSpeedLimitResolver.evaluate(tags["maxspeed:conditional"], at: date, zone: zone),
              let directionalRule = ConditionalSpeedLimitResolver.evaluate(tags["maxspeed:\(suffix):conditional"], at: date, zone: zone),
              !tags.keys.contains(where: { $0.hasPrefix("maxspeed:lanes") && $0.contains(":conditional") }) else { return nil }
        let base: RoadSpeedLimit?
        switch (directionalRule, commonRule) {
        case (.active(let value), _): base = value
        case (.inactive, .active(let value)):
            if directional != nil && value != directional { return nil }
            base = value
        case (.inactive, .inactive): base = directional ?? general
        }

        let laneTag = tags["maxspeed:lanes:\(suffix)"] ?? tags["maxspeed:lanes"]
        if let laneTag {
            guard let base, way.oneWay == direction || tags["maxspeed:lanes:\(suffix)"] != nil else { return nil }
            let lanes = laneTag.split(separator: "|", omittingEmptySubsequences: false)
            let laneCount = tags["lanes:\(suffix)"] ?? (way.oneWay == direction ? tags["lanes"] : nil)
            if let laneCount, Int(laneCount) != lanes.count { return nil }
            guard !lanes.isEmpty, lanes.allSatisfy({ $0.isEmpty || RoadSpeedLimit(String($0)) == base }) else { return nil }
        }
        return base == .unsupported ? nil : base
    }
}

enum ConditionalSpeedLimitResolver {
    enum Outcome: Equatable { case inactive, active(RoadSpeedLimit) }

    static func evaluate(_ expression: String?, at date: Date, zone: TimeZone?) -> Outcome? {
        guard let expression else { return .inactive }
        guard expression.utf8.count <= 512, let zone else { return nil }
        let clauses = expression.split(separator: ";", omittingEmptySubsequences: false)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        let local = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let weekday = local.weekday, let hour = local.hour, let minute = local.minute else { return nil }
        var active: RoadSpeedLimit?
        for clause in clauses {
            let pair = clause.split(separator: "@", omittingEmptySubsequences: false)
            guard pair.count == 2 else { return nil }
            let value = RoadSpeedLimit(String(pair[0]))
            guard value != .unsupported else { return nil }
            var condition = pair[1].trimmingCharacters(in: .whitespacesAndNewlines)
            if condition.hasPrefix("("), condition.hasSuffix(")") { condition = String(condition.dropFirst().dropLast()) }
            let pieces = condition.split(whereSeparator: \.isWhitespace)
            guard (1...2).contains(pieces.count),
                  let days = weekdays(pieces[0].contains(":") ? nil : pieces[0]),
                  pieces.count != 2 || !pieces[0].contains(":") else { return nil }
            let time = pieces.last.flatMap { $0.contains(":") ? $0 : nil }
            if pieces.count == 2 && time == nil { return nil }
            let applies: Bool
            if let time {
                let endpoints = time.split(separator: "-", omittingEmptySubsequences: false)
                guard endpoints.count == 2, let start = minutes(endpoints[0]), let end = minutes(endpoints[1]),
                      start < 1_440, start != end else { return nil }
                let current = hour * 60 + minute
                if start < end {
                    applies = days.contains(weekday) && (start..<end).contains(current)
                } else {
                    let yesterday = weekday == 1 ? 7 : weekday - 1
                    applies = (days.contains(weekday) && current >= start) || (days.contains(yesterday) && current < end)
                }
            } else {
                applies = days.contains(weekday)
            }
            if applies {
                if let active, active != value { return nil }
                active = value
            }
        }
        return active.map(Outcome.active) ?? .inactive
    }

    private static func weekdays(_ text: Substring?) -> Set<Int>? {
        guard let text else { return Set(1...7) }
        let days = ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
        var result = Set<Int>()
        for range in text.split(separator: ",", omittingEmptySubsequences: false) {
            let pair = range.split(separator: "-", omittingEmptySubsequences: false)
            guard (1...2).contains(pair.count), let first = days.firstIndex(of: String(pair[0])),
                  let lastToken = pair.last, let last = days.firstIndex(of: String(lastToken)) else { return nil }
            var index = first
            while index != last {
                result.insert(index + 1)
                index = (index + 1) % 7
            }
            result.insert(last + 1)
        }
        return result.isEmpty ? nil : result
    }

    private static func minutes(_ text: Substring) -> Int? {
        let pair = text.split(separator: ":", omittingEmptySubsequences: false)
        guard pair.count == 2, pair[0].count == 2, pair[1].count == 2, let hour = Int(pair[0]), let minute = Int(pair[1]),
              (0...24).contains(hour), (0...59).contains(minute), hour < 24 || minute == 0 else { return nil }
        return hour * 60 + minute
    }
}

struct RoadAlertCoordinator {
    private var speedLimit: RoadSpeedLimit?
    private var exceededSince: Date?
    private var lastAlert: Date?
    private(set) var overspeed = false

    mutating func update(speed: Double?, limit: RoadSpeedLimit?, tolerance: Double, now: Date) -> Bool {
        if limit != speedLimit { clear() }
        speedLimit = limit
        guard let speed, let maximum = limit?.metersPerSecond else {
            clear()
            return false
        }
        let threshold = maximum + min(15, max(0, tolerance)) / 3.6
        if speed <= threshold - 0.75 { clear() }
        if speed > threshold {
            if exceededSince == nil { exceededSince = now }
            guard let start = exceededSince, !overspeed, now.timeIntervalSince(start) >= 2 else { return false }
            overspeed = true
            if lastAlert.map({ now.timeIntervalSince($0) < 35 }) != true {
                lastAlert = now
                return true
            }
        } else if !overspeed {
            exceededSince = nil
        }
        return false
    }

    mutating func clear() {
        exceededSince = nil
        overspeed = false
    }
}
