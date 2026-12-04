import Foundation

enum OpeningState: Equatable, Sendable {
    case open24Hours
    case open(closesAt: String?)
    case closed(opensAt: String?)
    case unknown
}

struct DaySchedule: Equatable, Identifiable, Sendable {
    /// Monday = 0 ... Sunday = 6
    let id: Int
    let weekdayIndex: Int
    let rangesText: String
    let isClosed: Bool
}

struct ParsedOpeningHours: Equatable, Sendable {
    let raw: String
    let state: OpeningState
    let schedule: [DaySchedule]
    /// Public-holiday or seasonal rules are present but cannot be evaluated reliably offline.
    /// The detail view must show the limitation and must not claim a confident open state.
    var hasSpecialRules = false

    /// Converts the verified weekly schedule into the itinerary planning snapshot. Returns nil
    /// when any range cannot be interpreted exactly; unknown data is never fabricated.
    var waypointHours: WaypointOpeningHours? {
        guard !schedule.isEmpty else { return nil }
        var intervals: [WaypointOpeningHours.Interval] = []
        for day in schedule where !day.isClosed {
            let normalized = day.rangesText.replacingOccurrences(of: "-", with: "–")
            for range in normalized.split(separator: ",") {
                let parts = range.split(separator: "–").map {
                    $0.trimmingCharacters(in: .whitespacesAndNewlines)
                }
                guard parts.count == 2,
                      let start = Self.minutes(parts[0]),
                      let end = Self.minutes(parts[1]),
                      start != end else { return nil }
                // DaySchedule is Monday=0...Sunday=6; Calendar weekday is Sunday=1...Saturday=7.
                let weekday = ((day.weekdayIndex + 1) % 7) + 1
                intervals.append(.init(weekday: weekday, startMinute: start, endMinute: end))
            }
        }
        guard !intervals.isEmpty, intervals.allSatisfy(\.isValid) else { return nil }
        return WaypointOpeningHours(intervals: intervals,
                                     timeZoneIdentifier: TimeZone.current.identifier,
                                     hasUnsupportedExceptions: hasSpecialRules)
    }

    private static func minutes(_ value: String) -> Int? {
        let parts = value.split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]),
              (0...24).contains(hour), (0...59).contains(minute) else { return nil }
        let total = hour * 60 + minute
        return total <= 1_440 ? total : nil
    }
}

enum OpeningHoursParser {
    private struct TimeIntervalMinutes: Equatable {
        let start: Int // minutes from midnight [0, 1440)
        let end: Int   // minutes from midnight (0, 2880] (may exceed 1440 for overnight)
    }

    private static let dayTokens: [String: Int] = [
        "mo": 0, "tu": 1, "we": 2, "th": 3, "fr": 4, "sa": 5, "su": 6
    ]

    static func parse(_ raw: String, at date: Date = Date(), calendar: Calendar = .current) -> ParsedOpeningHours? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if trimmed.lowercased() == "24/7" {
            let schedule = (0..<7).map { DaySchedule(id: $0, weekdayIndex: $0, rangesText: "00:00–24:00", isClosed: false) }
            return ParsedOpeningHours(raw: trimmed, state: .open24Hours, schedule: schedule)
        }

        var dayIntervals: [Int: [TimeIntervalMinutes]] = [:]
        var recognizedAnyRule = false
        var hasSpecialRules = false

        let rules = trimmed.split(separator: ";").map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        for rule in rules where !rule.isEmpty {
            let lower = rule.lowercased()
            if lower.hasPrefix("ph ") || lower == "ph off" || lower.hasPrefix("sh ")
                || lower.hasPrefix("week ") || lower.hasPrefix("easter") || lower.hasPrefix("christmas") {
                hasSpecialRules = true
                continue
            }

            let parts = rule.split(separator: " ", maxSplits: 1).map(String.init)
            let days: [Int]
            let timePart: String
            if parts.count == 2, let parsedDays = parseDays(parts[0]) {
                days = parsedDays
                timePart = parts[1].trimmingCharacters(in: .whitespacesAndNewlines)
            } else if parts.count == 1, let times = parseTimeRanges(parts[0]), !times.isEmpty {
                days = Array(0..<7)
                timePart = parts[0]
            } else {
                continue
            }

            let timeLower = timePart.lowercased()
            if timeLower == "off" || timeLower == "closed" {
                recognizedAnyRule = true
                for day in days { dayIntervals[day] = [] }
                continue
            }

            if let ranges = parseTimeRanges(timePart), !ranges.isEmpty {
                recognizedAnyRule = true
                for day in days {
                    dayIntervals[day] = ranges
                }
            }
        }

        guard recognizedAnyRule else {
            return ParsedOpeningHours(raw: trimmed, state: .unknown, schedule: [])
        }

        let schedule: [DaySchedule] = (0..<7).map { day in
            let intervals = dayIntervals[day] ?? []
            if intervals.isEmpty {
                return DaySchedule(id: day, weekdayIndex: day, rangesText: "", isClosed: true)
            }
            let formatted = intervals.map { "\(formatMinutes($0.start))–\(formatMinutes($0.end))" }.joined(separator: ", ")
            return DaySchedule(id: day, weekdayIndex: day, rangesText: formatted, isClosed: false)
        }

        let evaluated = evaluate(dayIntervals: dayIntervals, at: date, calendar: calendar)
        // Holiday/seasonal overrides cannot be resolved without an authoritative local calendar.
        // Keep the schedule visible but never assert a confident "open now" state.
        let state: OpeningState = hasSpecialRules ? .unknown : evaluated
        return ParsedOpeningHours(raw: trimmed, state: state, schedule: schedule,
                                  hasSpecialRules: hasSpecialRules)
    }

    private static func evaluate(
        dayIntervals: [Int: [TimeIntervalMinutes]],
        at date: Date,
        calendar: Calendar
    ) -> OpeningState {
        let components = calendar.dateComponents([.weekday, .hour, .minute], from: date)
        guard let gregWeekday = components.weekday,
              let hour = components.hour,
              let minute = components.minute else { return .unknown }
        // Calendar weekday: Sunday = 1, Monday = 2 ... Saturday = 7 -> Monday = 0 ... Sunday = 6
        let today = (gregWeekday + 5) % 7
        let yesterday = (today + 6) % 7
        let nowMinutes = hour * 60 + minute

        // Check overnight spillover from yesterday
        if let prevIntervals = dayIntervals[yesterday] {
            for interval in prevIntervals where interval.end > 1440 {
                let spilloverEnd = interval.end - 1440
                if nowMinutes < spilloverEnd {
                    return .open(closesAt: formatMinutes(spilloverEnd))
                }
            }
        }

        // Check today's intervals
        let todayIntervals = (dayIntervals[today] ?? []).sorted { $0.start < $1.start }
        for interval in todayIntervals {
            if nowMinutes >= interval.start && nowMinutes < interval.end {
                return .open(closesAt: formatMinutes(interval.end))
            }
        }

        // Closed right now: find next opening today or later in the week
        if let nextToday = todayIntervals.first(where: { $0.start > nowMinutes }) {
            return .closed(opensAt: formatMinutes(nextToday.start))
        }
        for offset in 1...7 {
            let nextDay = (today + offset) % 7
            if let firstNext = (dayIntervals[nextDay] ?? []).sorted(by: { $0.start < $1.start }).first {
                return .closed(opensAt: formatMinutes(firstNext.start))
            }
        }
        return .closed(opensAt: nil)
    }

    private static func parseDays(_ spec: String) -> [Int]? {
        var result: [Int] = []
        let chunks = spec.split(separator: ",")
        guard !chunks.isEmpty else { return nil }
        for chunk in chunks {
            let token = chunk.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            if token.contains("-") {
                let bounds = token.split(separator: "-").map(String.init)
                guard bounds.count == 2,
                      let start = dayTokens[bounds[0]],
                      let end = dayTokens[bounds[1]] else { return nil }
                if start <= end {
                    result.append(contentsOf: start...end)
                } else {
                    result.append(contentsOf: start...6)
                    result.append(contentsOf: 0...end)
                }
            } else if let day = dayTokens[token] {
                result.append(day)
            } else {
                return nil
            }
        }
        return Array(Set(result)).sorted()
    }

    private static func parseTimeRanges(_ spec: String) -> [TimeIntervalMinutes]? {
        var intervals: [TimeIntervalMinutes] = []
        let chunks = spec.split(separator: ",")
        guard !chunks.isEmpty else { return nil }
        for chunk in chunks {
            let bounds = chunk.trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "–", with: "-")
                .split(separator: "-")
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard bounds.count == 2,
                  let start = parseClockMinutes(bounds[0]),
                  let rawEnd = parseClockMinutes(bounds[1]) else { return nil }
            let end = rawEnd <= start ? rawEnd + 1440 : rawEnd
            intervals.append(TimeIntervalMinutes(start: start, end: end))
        }
        return intervals
    }

    private static func parseClockMinutes(_ text: String) -> Int? {
        let parts = text.split(separator: ":").map(String.init)
        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]),
              (0...24).contains(hour),
              (0...59).contains(minute) else { return nil }
        if hour == 24 && minute > 0 { return nil }
        return hour * 60 + minute
    }

    private static func formatMinutes(_ minutes: Int) -> String {
        let normalized = minutes >= 1440 ? minutes - 1440 : minutes
        let h = normalized / 60
        let m = normalized % 60
        return String(format: "%02d:%02d", h, m)
    }
}
