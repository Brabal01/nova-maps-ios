import Foundation

/// The typed fee state of a parking place.
///
/// The state is only derived from an explicit OpenStreetMap fee tag. A position, a street name
/// or a category never proves a price. A missing or an old tag never means "free".
enum ParkingFeeState: String, Equatable, Sendable {
    /// The source explicitly states that parking is free and nothing contradicts it.
    case free
    /// The source explicitly states that parking is paid, even when the amount is unknown.
    case paid
    /// The fee depends on a time, a customer group or another condition.
    case conditional
    /// No fee information is known.
    case unknown
}

/// The localized label of a fee state.
enum ParkingFeeStateLabel {
    static func titleKey(for state: ParkingFeeState) -> String {
        switch state {
        case .free: "Free"
        case .paid: "Paid"
        case .conditional: "Depends on time"
        case .unknown: "Price unknown"
        }
    }
}

/// The verified fee information of one parking place.
struct ParkingFeeSummary: Equatable, Sendable {
    let state: ParkingFeeState
    /// The raw value the source published, for example "no" or "yes".
    let rawValue: String?
    /// A parsed charge with its currency and time unit, when the source used a known format.
    let charge: ParkingCharge?
    /// The verified conditions, for example a night or weekend tariff.
    let conditions: [ParkingFeeCondition]
    /// The capacity recorded in the source. It is an evidence count, never a live occupancy.
    let capacity: String?
    /// The maximum vehicle height, when the source records one.
    let maximumHeight: String?
    /// The access restriction, for example "customers" or "private".
    let access: String?
    /// The parking type, for example "multi-storey" or "park_and_ride".
    let parkingType: String?

    static let unknown = ParkingFeeSummary(
        state: .unknown, rawValue: nil, charge: nil, conditions: [],
        capacity: nil, maximumHeight: nil, access: nil, parkingType: nil
    )
}

/// A parsed price condition, for example "free on Sundays".
struct ParkingFeeCondition: Equatable, Sendable {
    /// The condition exactly as the source published it.
    let raw: String
    /// The verified time window, when the source used a format the parser understands.
    let window: ParkingFeeWindow?

    /// True when the parser understood the condition.
    var isUnderstood: Bool { window != nil }
}

/// A time window the parser understands.
struct ParkingFeeWindow: Equatable, Sendable {
    /// The days the window applies to, for example "Mo-Fr".
    let days: String
    let start: String
    let end: String
}

/// A parsed charge with its currency and time unit.
struct ParkingCharge: Equatable, Sendable {
    let amount: Decimal
    let currency: String?
    /// The time unit, for example "hour" or "day", when the source stated one.
    let unit: String?
    /// The original source text.
    let raw: String
}

/// Parses the parking fee information from OpenStreetMap tags.
///
/// Only formats the code understands are turned into a typed value. Everything else keeps the
/// original wording so the user sees what the source actually said.
enum ParkingFeeParser {
    /// The fee state for a set of tags.
    ///
    /// `fee=no` only means free while no other condition contradicts it. `fee=yes` means paid
    /// even when the amount is unknown. A conditional fee always wins over a plain one.
    static func state(from tags: [String: String]) -> ParkingFeeState {
        let fee = normalized(tags["fee"] ?? tags["parking:fee"])
        let conditional = normalized(tags["fee:conditional"] ?? tags["parking:fee:conditional"])
        let charge = normalized(tags["charge"] ?? tags["parking:charge"])

        if !conditional.isEmpty { return .conditional }
        if !charge.isEmpty { return .paid }
        guard !fee.isEmpty else { return .unknown }
        switch fee {
        case "no", "free", "0":
            return .free
        case "yes", "paid", "true":
            return .paid
        default:
            // A currency value is a price. Anything else is a format the code does not know.
            if chargeValue(fee) != nil { return .paid }
            return .unknown
        }
    }

    /// The verified conditions of a fee, for example a night or weekend tariff.
    static func conditions(from tags: [String: String]) -> [ParkingFeeCondition] {
        let raw = tags["fee:conditional"] ?? tags["parking:fee:conditional"] ?? ""
        let parts = raw.split(separator: ";").map { String($0).trimmingCharacters(in: .whitespaces) }
        return parts.filter { !$0.isEmpty }.map { part in
            ParkingFeeCondition(raw: part, window: window(from: part))
        }
    }

    /// The parsed charge, when the source used a format the parser understands.
    static func charge(from tags: [String: String]) -> ParkingCharge? {
        let raw = tags["charge"] ?? tags["parking:charge"]
        return chargeValue(raw)
    }

    /// The complete verified summary of a parking place.
    static func summary(from tags: [String: String]) -> ParkingFeeSummary {
        ParkingFeeSummary(
            state: state(from: tags),
            rawValue: tags["fee"] ?? tags["parking:fee"],
            charge: charge(from: tags),
            conditions: conditions(from: tags),
            capacity: tags["capacity"],
            maximumHeight: tags["maxheight"] ?? tags["parking:maxheight"],
            access: tags["access"] ?? tags["parking:access"],
            parkingType: tags["parking"]
        )
    }

    /// Parses a charge such as "1,50 EUR/hour" or "2 EUR".
    static func chargeValue(_ raw: String?) -> ParkingCharge? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let pattern = #"^\s*([0-9]+(?:[.,][0-9]+)?)\s*([A-Za-z]{0,3})?\s*(?:/|per\s+)?\s*([A-Za-z]{0,10})\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let amountRange = Range(match.range(at: 1), in: text) else { return nil }
        var amountText = String(text[amountRange])
        if amountText.contains(",") {
            amountText = amountText.replacingOccurrences(of: ".", with: "")
            amountText = amountText.replacingOccurrences(of: ",", with: ".")
        }
        guard let amount = Decimal(string: amountText, locale: Locale(identifier: "en_US_POSIX")), amount > 0 else {
            return nil
        }
        let currency = match.range(at: 2).location != NSNotFound
            ? String(text[Range(match.range(at: 2), in: text)!])
            : nil
        let unit = match.range(at: 3).location != NSNotFound
            ? String(text[Range(match.range(at: 3), in: text)!])
            : nil
        let currencyCode = (currency?.isEmpty == false ? currency!.uppercased() : nil)
        let unitText = (unit?.isEmpty == false ? unit!.lowercased() : nil)
        return ParkingCharge(amount: amount, currency: currencyCode, unit: unitText, raw: text)
    }

    /// Parses a condition window such as "Mo-Fr 18:00-09:00".
    private static func window(from raw: String) -> ParkingFeeWindow? {
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        let pattern = #"(?i)([A-Za-z]{2}(?:-[A-Za-z]{2})*)\s+(\d{1,2}:\d{2})\s*-\s*(\d{1,2}:\d{2})"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let match = regex.firstMatch(in: text, range: range),
              let days = Range(match.range(at: 1), in: text),
              let start = Range(match.range(at: 2), in: text),
              let end = Range(match.range(at: 3), in: text) else { return nil }
        return ParkingFeeWindow(days: String(text[days]), start: String(text[start]), end: String(text[end]))
    }

    private static func normalized(_ raw: String?) -> String {
        guard let raw else { return "" }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }
}

/// The kind of a public parking place, derived from the OpenStreetMap key and value.
enum ParkingProfile: String, Equatable, Sendable {
    case surface
    case multiStorey
    case underground
    case parkAndRide
    case streetSide
    case carParks
    case unknown

    /// The parking type the source published.
    init(osmKey: String?, osmValue: String?) {
        let key = (osmKey ?? "").lowercased()
        let value = (osmValue ?? "").lowercased()
        if key == "parking" {
            switch value {
            case "multi-storey", "multi_storey", "garage", "garages": self = .multiStorey
            case "underground": self = .underground
            case "park_and_ride", "park-and-ride": self = .parkAndRide
            case "street_side", "street-side": self = .streetSide
            case "carports": self = .carParks
            case "surface": self = .surface
            default: self = .unknown
            }
        } else if key == "amenity", value == "parking" {
            self = .surface
        } else {
            self = .unknown
        }
    }
}
