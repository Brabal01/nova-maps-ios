import Foundation

/// Optional arrival constraint for one itinerary stop. All dates are absolute instants; the UI
/// displays them in the device's current time zone and the scheduler handles the conversion.
struct WaypointTimeWindow: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Equatable, Hashable, Sendable {
        case after, before, between, preferred

        var title: String {
            switch self {
            case .after: String(localized: "Arrive after")
            case .before: String(localized: "Arrive before")
            case .between: String(localized: "Arrive between")
            case .preferred: String(localized: "Preferred arrival")
            }
        }
    }

    var kind: Kind
    var start: Date
    var end: Date?
    /// A hard window prevents applying an infeasible order. Soft windows only warn.
    var isHard: Bool = false

    static func after(_ date: Date, hard: Bool = false) -> Self {
        Self(kind: .after, start: date, end: nil, isHard: hard)
    }

    static func before(_ date: Date, hard: Bool = false) -> Self {
        Self(kind: .before, start: date, end: nil, isHard: hard)
    }

    static func between(_ start: Date, _ end: Date, hard: Bool = false) -> Self {
        Self(kind: .between, start: start, end: end, isHard: hard)
    }

    static func preferred(_ date: Date, hard: Bool = false) -> Self {
        Self(kind: .preferred, start: date, end: nil, isHard: hard)
    }

    var isValid: Bool {
        switch kind {
        case .after, .before, .preferred:
            return start.timeIntervalSinceReferenceDate.isFinite
        case .between:
            guard let end else { return false }
            return end > start
        }
    }

    var summary: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .none
        formatter.timeStyle = .short
        switch kind {
        case .after:
            return String(localized: "After \(formatter.string(from: start))")
        case .before:
            return String(localized: "Before \(formatter.string(from: start))")
        case .between:
            let end = end ?? start
            return String(localized: "Between \(formatter.string(from: start)) and \(formatter.string(from: end))")
        case .preferred:
            return String(localized: "Preferred \(formatter.string(from: start))")
        }
    }
}

enum OpeningHoursRequirement: String, Codable, Equatable, Hashable, Sendable {
    case none
    case preferOpen
    case requireOpen
}

/// A small, verified weekly opening-hours snapshot attached to an itinerary stop.
///
/// This is deliberately not a full OpenStreetMap `opening_hours` parser. It stores only intervals
/// that a verified source exposed for the exact place identity. Unknown data stays absent. Holidays
/// and exceptions that cannot be represented are flagged so a hard requirement is not marked
/// feasible.
struct WaypointOpeningHours: Codable, Equatable, Sendable {
    struct Interval: Codable, Equatable, Sendable {
        /// Calendar weekday: 1 = Sunday, 7 = Saturday.
        var weekday: Int
        var startMinute: Int
        var endMinute: Int

        var isOvernight: Bool { endMinute <= startMinute }

        var isValid: Bool {
            (1...7).contains(weekday) &&
                (0..<1_440).contains(startMinute) &&
                (0..<1_441).contains(endMinute) &&
                startMinute != endMinute
        }
    }

    var intervals: [Interval]
    var timeZoneIdentifier: String?
    /// A source explicitly reported exceptions that this snapshot cannot represent.
    var hasUnsupportedExceptions: Bool = false

    var isUsable: Bool {
        !intervals.isEmpty && !hasUnsupportedExceptions && intervals.allSatisfy(\.isValid)
    }

    func calendar(around date: Date) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        if let identifier = timeZoneIdentifier, let zone = TimeZone(identifier: identifier) {
            calendar.timeZone = zone
        }
        return calendar
    }

    /// Returns the opening interval that contains `date`, including the overnight continuation.
    func openInterval(containing date: Date) -> (start: Date, end: Date)? {
        guard isUsable else { return nil }
        let calendar = calendar(around: date)
        let dayStart = calendar.startOfDay(for: date)
        let components = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        let weekday = components.weekday ?? 1
        let minute = (components.hour ?? 0) * 60 + (components.minute ?? 0)

        for interval in intervals where interval.weekday == weekday {
            if interval.isOvernight {
                if minute >= interval.startMinute,
                   let start = calendar.date(byAdding: .minute, value: interval.startMinute, to: dayStart),
                   let end = calendar.date(byAdding: .day, value: 1, to: dayStart),
                   let endDate = calendar.date(byAdding: .minute, value: interval.endMinute, to: end) {
                    return (start, endDate)
                }
            } else if minute >= interval.startMinute && minute < interval.endMinute,
                      let start = calendar.date(byAdding: .minute, value: interval.startMinute, to: dayStart),
                      let endDate = calendar.date(byAdding: .minute, value: interval.endMinute, to: dayStart) {
                return (start, endDate)
            }
        }

        // Early-morning continuation of the previous day's overnight interval.
        let previousDay = calendar.date(byAdding: .day, value: -1, to: dayStart) ?? dayStart
        let previousWeekday = calendar.component(.weekday, from: previousDay)
        for interval in intervals where interval.weekday == previousWeekday && interval.isOvernight {
            if minute < interval.endMinute,
               let previousStart = calendar.date(byAdding: .minute, value: interval.startMinute, to: previousDay),
               let endDate = calendar.date(byAdding: .minute, value: interval.endMinute, to: dayStart) {
                return (previousStart, endDate)
            }
        }
        return nil
    }

    /// First opening start strictly after `date`, bounded to seven days.
    func nextOpening(after date: Date) -> Date? {
        guard isUsable else { return nil }
        let calendar = calendar(around: date)
        let dayStart = calendar.startOfDay(for: date)
        var best: Date?
        for dayOffset in 0...7 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: dayStart) else { continue }
            let weekday = calendar.component(.weekday, from: day)
            for interval in intervals where interval.weekday == weekday {
                guard let candidate = calendar.date(byAdding: .minute, value: interval.startMinute, to: day),
                      candidate > date else { continue }
                if best == nil || candidate < best! { best = candidate }
            }
        }
        return best
    }
}
