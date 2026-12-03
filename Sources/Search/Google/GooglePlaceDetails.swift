import Foundation

/// Weekly opening hours exactly as Google reports them for a place, plus the place timezone.
/// Nothing here is inferred: an unparseable schedule keeps the open state unknown.
struct GoogleOpeningHours: Equatable, Hashable, Sendable {
    struct Day: Equatable, Hashable, Sendable, Identifiable {
        /// ISO weekday: 1 = Monday ... 7 = Sunday.
        let weekday: Int
        /// Provider-localised day label (for example "pondeli" with diacritics as served).
        let name: String
        /// Raw time ranges as served, for example "9-21" or "09:00-21:00".
        let ranges: [String]

        var id: Int { weekday }
        var summary: String { ranges.joined(separator: ", ") }
    }

    let days: [Day]
    let timeZoneID: String?
    /// Localised "Open"/"Closed" line Google itself returned, when present.
    let statusText: String?

    var sortedDays: [Day] { days.sorted { $0.weekday < $1.weekday } }

    /// Returns nil when the schedule or timezone is not reliable enough to decide.
    func isOpen(at date: Date = Date(), calendar: Calendar = .current) -> Bool? {
        guard let timeZoneID, let timeZone = TimeZone(identifier: timeZoneID),
              !days.isEmpty else { return nil }
        var localCalendar = calendar
        localCalendar.timeZone = timeZone
        let weekday = localCalendar.component(.weekday, from: date) // 1 = Sunday
        let isoWeekday = weekday == 1 ? 7 : weekday - 1
        guard let day = days.first(where: { $0.weekday == isoWeekday }) else { return nil }
        guard !day.ranges.isEmpty else { return false }
        let minutes = localCalendar.component(.hour, from: date) * 60 + localCalendar.component(.minute, from: date)
        var decided = false
        for raw in day.ranges {
            guard let interval = Self.parseRange(raw) else { continue }
            decided = true
            if interval.start <= interval.end {
                if minutes >= interval.start && minutes < interval.end { return true }
            } else if minutes >= interval.start || minutes < interval.end {
                // Overnight range, for example "22:00-02:00".
                return true
            }
        }
        return decided ? false : nil
    }

    /// Parses `9-21`, `9:00-21:00`, `09.00-21.00` and en/em dash variants into minutes since midnight.
    static func parseRange(_ raw: String) -> (start: Int, end: Int)? {
        let normalized = raw
            .replacingOccurrences(of: "\u{2013}", with: "-")
            .replacingOccurrences(of: "\u{2014}", with: "-")
            .replacingOccurrences(of: "\u{2212}", with: "-")
            .replacingOccurrences(of: "\u{00A0}", with: " ")
            .replacingOccurrences(of: " ", with: "")
        let pieces = normalized.split(separator: "-", omittingEmptySubsequences: true)
        guard pieces.count == 2,
              let start = parseClock(String(pieces[0])),
              let end = parseClock(String(pieces[1])) else { return nil }
        return (start, end)
    }

    private static func parseClock(_ value: String) -> Int? {
        let parts = value.split(separator: ":", maxSplits: 1).map(String.init)
        if parts.count == 2 {
            guard let hour = Int(parts[0]), let minute = Int(parts[1]),
                  (0...24).contains(hour), (0...59).contains(minute) else { return nil }
            return (hour % 24) * 60 + minute
        }
        let dotParts = value.split(separator: ".", maxSplits: 1).map(String.init)
        if dotParts.count == 2 {
            guard let hour = Int(dotParts[0]), let minute = Int(dotParts[1]),
                  (0...24).contains(hour), (0...59).contains(minute) else { return nil }
            return (hour % 24) * 60 + minute
        }
        guard let hour = Int(value), (0...24).contains(hour) else { return nil }
        return (hour % 24) * 60
    }
}

/// One authorised Google photograph. URLs are resized per display need and never persisted.
struct GooglePhoto: Equatable, Identifiable, Sendable {
    let id: String
    let url: URL
    let capturedAt: Date?
    let author: String?

    var attribution: String {
        guard let author, !author.isEmpty else { return "Google" }
        return "\(author) - Google"
    }

    /// googleusercontent URLs carry a size suffix such as `=w1200-h1599-k-no`.
    func resized(width: Int, height: Int) -> URL {
        let raw = url.absoluteString
        let base: String
        if let range = raw.range(of: "=", options: .backwards) {
            base = String(raw[..<range.lowerBound])
        } else {
            base = raw
        }
        return URL(string: "\(base)=w\(width)-h\(height)-k-no") ?? url
    }
}

/// Result of one photo gallery page. `nextCursor` is present when more pages exist.
struct GooglePhotoPage: Equatable, Sendable {
    let photos: [GooglePhoto]
    let nextCursor: String?
}

/// Everything Google returned for one tap on a place, kept in memory only.
struct GooglePlaceMetadata: Equatable, Sendable {
    let record: GooglePlaceRecord
    var photos: [GooglePhoto]

    var title: String { record.name }
    var ratingText: String? {
        guard let rating = record.rating else { return nil }
        return String(format: "%.1f", rating)
    }

    var reviewCountText: String? {
        guard let count = record.reviewCount else { return nil }
        return Self.numberFormatter.string(from: NSNumber(value: count))
    }

    var openState: Bool? {
        record.openingHours?.isOpen()
    }

    private static let numberFormatter: NumberFormatter = {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter
    }()
}
