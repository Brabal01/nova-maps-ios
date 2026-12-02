import Foundation

enum NavigationValueFormatter {
    static let unavailable = "–"

    static func distance(_ meters: Double, units: DistanceUnits, locale: Locale, spoken: Bool = false) -> String {
        guard meters.isFinite, meters >= 0 else { return unavailable }
        let metric = units == .metric || (units == .system && locale.measurementSystem == .metric)
        let long = meters >= (metric ? 1_000 : 1_609.344)
        let unit: UnitLength = metric ? (long ? .kilometers : .meters) : (long ? .miles : .feet)
        let amount = Measurement(value: meters, unit: UnitLength.meters).converted(to: unit).value
        let quantum: Double = long ? (amount >= 10 ? 1 : 0.1) : (amount >= 100 ? 10 : 1)
        let rounded = (amount / quantum).rounded() * quantum
        guard rounded.isFinite else { return unavailable }
        let formatter = measurement(locale: locale, style: spoken ? .long : .medium)
        formatter.numberFormatter.maximumFractionDigits = long && quantum < 1 ? 1 : 0
        return formatter.string(from: Measurement(value: rounded, unit: unit))
    }

    static func speed(_ metersPerSecond: Double, metric: Bool, locale: Locale) -> (amount: String, unit: String) {
        guard metersPerSecond.isFinite, metersPerSecond >= 0 else { return (unavailable, "") }
        let unit: UnitSpeed = metric ? .kilometersPerHour : .milesPerHour
        let converted = Measurement(value: metersPerSecond, unit: UnitSpeed.metersPerSecond).converted(to: unit).value
        guard converted.isFinite else { return (unavailable, "") }
        let formatter = measurement(locale: locale, style: .short)
        formatter.numberFormatter.maximumFractionDigits = 0
        return (formatter.numberFormatter.string(from: NSNumber(value: converted.rounded())) ?? unavailable,
                formatter.string(from: unit))
    }

    static func duration(_ seconds: TimeInterval, locale: Locale) -> String {
        guard seconds.isFinite, seconds >= 0 else { return unavailable }
        let rounded = (seconds / 60).rounded() * 60
        guard rounded.isFinite, rounded <= 366 * 86_400 else { return unavailable }
        let formatter = DateComponentsFormatter()
        var calendar = Calendar.autoupdatingCurrent
        calendar.locale = locale
        formatter.calendar = calendar
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .abbreviated
        return formatter.string(from: rounded) ?? unavailable
    }

    static func clock(_ date: Date, locale: Locale) -> String {
        guard date.timeIntervalSinceReferenceDate.isFinite else { return unavailable }
        return date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: locale))
    }

    static func instruction(_ text: String) -> String {
        // Repair a redundant decimal zero only in a clearly identified Czech roundabout instruction.
        let circle = #"^\s*(na kruhovém objezdu|vjeďte na kruhový objezd|vyjeďte z kruhového objezdu|na rondelu)\b"#
        let options: String.CompareOptions = [.caseInsensitive, .regularExpression]
        guard text.range(of: circle, options: options) != nil else { return text }
        let ordinal = #"(?<![\d.,])([1-9]\d?)\.0\.(?=[\p{Zs}\t]+výjezd(?:em)?\b)"#
        return text.replacingOccurrences(of: ordinal, with: "$1.", options: options)
    }

    private static func measurement(locale: Locale, style: Formatter.UnitStyle) -> MeasurementFormatter {
        let formatter = MeasurementFormatter()
        formatter.locale = locale
        formatter.unitOptions = .providedUnit
        formatter.unitStyle = style
        return formatter
    }
}
