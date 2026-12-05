import Foundation

/// A verified provider-supplied road reference. Road references are never derived from exit
/// numbers, shape indexes, house numbers, lane counts or other numeric metadata.
struct RoadReference: Equatable, Hashable, Sendable {
    enum Kind: String, Codable, Sendable {
        case motorway
        case expressway
        case national
        case regional
        case local
        case international
        case usInterstate
        case usHighway
        case unknown
    }

    /// Original provider text, kept for diagnostics and fixtures.
    let raw: String
    /// Normalized display form, e.g. `D1`, `I/35`, `E442`, `I-95`.
    let display: String
    let kind: Kind

    /// Case- and separator-insensitive identity used for duplicate suppression.
    var key: String { RoadLabel.comparisonKey(display) }
}

enum RoadReferenceParser {
    struct Context {
        let maneuverType: Int
        let isHighway: Bool
        let isRampOrExit: Bool
        let isContinuation: Bool
        let instruction: String
        let companionReference: Bool
        /// Provider exit identifiers for this maneuver. A bare number equal to an exit identifier
        /// must never be promoted to a road reference.
        let exitNumbers: Set<String>

        init(
            maneuverType: Int,
            isHighway: Bool = false,
            instruction: String = "",
            companionReference: Bool = false,
            exitNumbers: Set<String> = []
        ) {
            self.maneuverType = maneuverType
            self.isHighway = isHighway
            self.isRampOrExit = RoadReferenceParser.isRampOrExit(maneuverType)
            self.isContinuation = [7, 8, 22].contains(maneuverType)
            self.instruction = instruction
            self.companionReference = companionReference
            self.exitNumbers = exitNumbers
        }
    }

    struct StreetNames {
        let names: [String]
        let aliases: [String]
        let references: [RoadReference]
    }

    static func isRampOrExit(_ type: Int) -> Bool {
        [17, 18, 19, 20, 21, 23, 24, 25, 26, 27, 37, 38].contains(type)
    }

    /// Parses a single street-name entry only when the value has a verified road-reference shape
    /// or a bare numeric value has enough surrounding evidence.
    static func parse(_ raw: String, context: Context) -> RoadReference? {
        let text = clean(raw)
        guard !text.isEmpty, text.count <= 18 else { return nil }
        guard text.rangeOfCharacter(from: .letters) != nil || text.allSatisfy({ $0.isNumber }) else { return nil }
        guard !text.contains(","), !text.contains(";"), !text.contains(".") else { return nil }

        if let match = firstMatch(text, pattern: #"^([IVX]{1,3})\s*/\s*([0-9]{1,4})([A-Za-z])?$"#) {
            let roman = match[1].uppercased()
            let kind: RoadReference.Kind = roman == "I" ? .national : (roman == "II" ? .regional : .local)
            return RoadReference(raw: raw, display: "\(roman)/\(match[2])\(match[3].uppercased())", kind: kind)
        }
        if let match = firstMatch(text, pattern: #"^(D|R)\s*([0-9]{1,3})([A-Za-z])?$"#) {
            let prefix = match[1].uppercased()
            return RoadReference(raw: raw, display: "\(prefix)\(match[2])\(match[3].uppercased())",
                                 kind: prefix == "D" ? .motorway : .expressway)
        }
        if let match = firstMatch(text, pattern: #"^E[-\s]?([0-9]{1,3})$"#) {
            return RoadReference(raw: raw, display: "E\(match[1])", kind: .international)
        }
        if let match = firstMatch(text, pattern: #"^(I|US|SR)\s*-?\s*([0-9]{1,3})$"#) {
            let prefix = match[1].uppercased()
            let kind: RoadReference.Kind = prefix == "I" ? .usInterstate : (prefix == "US" ? .usHighway : .national)
            return RoadReference(raw: raw, display: "\(prefix)-\(match[2])", kind: kind)
        }
        if let match = firstMatch(text, pattern: #"^([ASBMN])\s*-?\s*([0-9]{1,4})(\(M\))?$"#) {
            let prefix = match[1].uppercased()
            let suffix = match[3].uppercased()
            let kind: RoadReference.Kind
            switch prefix {
            case "M": kind = .motorway
            case "S": kind = .expressway
            case "N": kind = .national
            case "B": kind = .regional
            default: kind = .unknown
            }
            return RoadReference(raw: raw, display: "\(prefix)\(match[2])\(suffix)", kind: kind)
        }
        if let match = firstMatch(text, pattern: #"^([0-9]{1,4})$"#) {
            guard isVerifiedBareNumeric(match[1], context: context) else { return nil }
            return RoadReference(raw: raw, display: match[1], kind: .unknown)
        }
        return nil
    }

    /// Splits Valhalla `street_names` / `begin_street_names` into human names, unused aliases and
    /// verified references. The first human name is the preferred primary label; a reference is
    /// only used when no human name is available.
    static func splitStreetNames(_ rawNames: [String], context: Context) -> StreetNames {
        let expanded = rawNames.flatMap(expandCompoundNames)
        guard !expanded.isEmpty else { return StreetNames(names: [], aliases: [], references: []) }

        var references: [RoadReference] = []
        var unresolved: [String] = []
        for value in expanded {
            let text = clean(value)
            guard !text.isEmpty else { continue }
            if let reference = parse(text, context: context) {
                references.append(reference)
            } else {
                unresolved.append(text)
            }
        }

        // A second pass allows bare numeric references when the same maneuver carries another
        // recognized reference (e.g. ["23", "E 461"]).
        if !references.isEmpty {
            var stillUnresolved: [String] = []
            for value in unresolved {
                let companion = Context(
                    maneuverType: context.maneuverType,
                    isHighway: context.isHighway,
                    instruction: context.instruction,
                    companionReference: true,
                    exitNumbers: context.exitNumbers
                )
                if let reference = parse(value, context: companion) {
                    references.append(reference)
                } else {
                    stillUnresolved.append(value)
                }
            }
            unresolved = stillUnresolved
        }

        var names: [String] = []
        var aliases: [String] = []
        for value in unresolved {
            if isPlausibleName(value) {
                if names.isEmpty { names.append(value) } else { aliases.append(value) }
            } else {
                aliases.append(value)
            }
        }
        return StreetNames(names: names, aliases: aliases, references: references)
    }

    private static func isVerifiedBareNumeric(_ value: String, context: Context) -> Bool {
        // Never turn a provider exit identifier into a road number.
        guard !context.exitNumbers.contains(value) else { return false }
        // A typed companion reference elsewhere in the same maneuver is enough to accept a bare
        // numeric sibling (for example ["23", "E461"]).
        if context.companionReference { return true }
        // Outside a highway/ramp, a bare numeric is a reference only when the provider instruction
        // actually contains it as a standalone token. This avoids house numbers and unrelated
        // numeric aliases.
        if context.isContinuation && containsStandaloneToken(context.instruction, token: value) { return true }
        // On a highway or ramp a bare numeric can be a real national road reference even when the
        // spoken instruction omits it. It is still rejected above when it equals an exit number.
        // A continuation on an ordinary road requires the instruction token match above.
        return context.isHighway || context.isRampOrExit
    }

    private static func containsStandaloneToken(_ text: String, token: String) -> Bool {
        guard !token.isEmpty else { return false }
        let pattern = #"(?<![\p{L}\p{N}])"# + NSRegularExpression.escapedPattern(for: token) + #"(?![\p{L}\p{N}])"#
        return text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Valhalla sometimes returns compound values such as `Sokolská/8A` or `D1/E 462`.
    /// Slashed class references (`I/35`, `II/448`, `III/5704`) are preserved as one value.
    private static func expandCompoundNames(_ raw: String) -> [String] {
        let text = clean(raw)
        if text.contains("|") {
            return text.split(separator: "|").map { clean(String($0)) }.filter { !$0.isEmpty }
        }
        guard text.contains("/") else { return [text] }
        let left = text.split(separator: "/", maxSplits: 1).first.map(String.init) ?? ""
        if ["I", "II", "III"].contains(left.uppercased()) { return [text] }
        return text.split(separator: "/").map { clean(String($0)) }.filter { !$0.isEmpty }
    }

    private static func isPlausibleName(_ text: String) -> Bool {
        guard text.rangeOfCharacter(from: .letters) != nil else { return false }
        guard text.count <= 90 else { return false }
        // A single road-like token that was not recognized by the typed reference parser must not
        // become the primary human-readable street name. Keep it as an alias instead.
        if text.range(of: #"^[A-Za-z]{1,3}\s*-?\s*\d{1,4}[A-Za-z]?$"#, options: .regularExpression) != nil {
            return false
        }
        let words = text.split(whereSeparator: { $0.isWhitespace })
        guard !words.isEmpty, words.count <= 8 else { return false }
        // Never present an entire instruction sentence as a street name.
        let lowered = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        let instructionStarts = ["turn ", "take ", "continue ", "keep ", "merge ", "odbocte ", "pokracujte ",
                                 "sjedte ", "najedte ", "drzte ", "vyjedte ", "vjedte "]
        return !instructionStarts.contains(where: { lowered.hasPrefix($0) })
    }

    private static func clean(_ raw: String) -> String {
        raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    private static func firstMatch(_ text: String, pattern: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: range) else { return nil }
        var groups: [String] = []
        for index in 0..<match.numberOfRanges {
            let groupRange = match.range(at: index)
            if groupRange.location == NSNotFound {
                groups.append("")
                continue
            }
            guard let swiftRange = Range(groupRange, in: text) else { return nil }
            groups.append(String(text[swiftRange]))
        }
        return groups
    }
}

/// Display helpers that keep the human name primary and never print the same value twice.
enum RoadLabel {
    static func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        return trimmed.isEmpty ? nil : trimmed
    }

    static func primary(name: String?, ref: String?) -> String? {
        clean(name) ?? clean(ref)
    }

    static func secondaryRef(name: String?, ref: String?) -> String? {
        guard let reference = clean(ref) else { return nil }
        // Without a human name the primary label already uses the reference. Returning it here
        // would print the same value twice (badge plus primary text).
        guard let name = clean(name) else { return nil }
        if comparisonKey(name) == comparisonKey(reference) {
            return nil
        }
        return reference
    }

    static func areEquivalent(_ lhs: String?, _ rhs: String?) -> Bool {
        guard let lhs = clean(lhs), let rhs = clean(rhs) else { return false }
        return comparisonKey(lhs) == comparisonKey(rhs)
    }

    static func comparisonKey(_ value: String) -> String {
        value.uppercased().filter { $0.isLetter || $0.isNumber }
    }
}
