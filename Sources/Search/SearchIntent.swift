import Foundation
import MapKit

/// Deterministic classification of user search intent driving relevance ranking and camera strategy.
enum SearchIntentKind: String, Equatable, Encodable, Sendable {
    case coordinates
    case specificPlace
    case specificAddress
    case localCategory
    case localChain
    case categoryInCity
    case chainInCity
    case city
    case regionOrCountry
    case distantExplicit
    case visibleArea

    var isLocalBiased: Bool {
        switch self {
        case .localCategory, .localChain, .visibleArea:
            return true
        case .coordinates, .specificPlace, .specificAddress, .categoryInCity, .chainInCity,
             .city, .regionOrCountry, .distantExplicit:
            return false
        }
    }

    var prefersSingleFocus: Bool {
        switch self {
        case .coordinates, .specificAddress, .specificPlace, .distantExplicit:
            return true
        case .localCategory, .localChain, .categoryInCity, .chainInCity, .city, .regionOrCountry, .visibleArea:
            return false
        }
    }
}

struct ParsedSearchQuery: Equatable, Sendable {
    let rawQuery: String
    let normalizedQuery: String
    let intent: SearchIntentKind
    let matchedCategory: PlaceCategory?
    let explicitLocality: String?
    let subjectTerms: [String]
    let hasHouseNumber: Bool
    let coordinates: GeoPoint?
}

/// Deterministic, zero-API-key multilingual search intent parser (Czech, English, German, global).
enum SearchIntentParser {
    /// Common worldwide and Central-European retail/food/fuel chains that have many branches.
    private static let knownChains: Set<String> = [
        "lidl", "albert", "billa", "kaufland", "tesco", "penny", "penny market", "globus", "makro",
        "coop", "hruška", "hruska", "zabka", "žabka", "norma", "aldi", "rewe", "edeka", "spar",
        "interspar", "hofer", "carrefour", "auchan", "leclerc", "waitrose", "sainsbury", "asda",
        "morrisons", "walmart", "target", "costco", "kroger", "whole foods", "trader joe",
        "mcdonald", "mcdonalds", "mcdonald's", "kfc", "burger king", "subway", "starbucks",
        "costa coffee", "bageterie boulevard", "pizza hut", "domino", "dominos",
        "ikea", "decathlon", "obi", "hornbach", "bauhaus", "baumax", "jysk", "action", "pepco",
        "kik", "tedi", "datart", "alza", "dm", "rossmann", "teta", "dr max", "dr. max", "benu",
        "shell", "omv", "orlen", "benzina", "mol", "eurooil", "bp", "total", "aral", "eni", "agip",
        "ceska posta", "posta", "zasilkovna", "balikovna", "csob", "komercni banka", "ceska sporitelna",
        "raiffeisenbank", "air bank", "moneta", "unicredit"
    ]

    /// Prepositions introducing an explicit locality (e.g. "restaurace v praze", "hotels in rome").
    private static let localityPrepositions: Set<String> = [
        "v", "ve", "u", "na", "okoli", "in", "near", "at", "around", "im", "bei", "a", "au", "en"
    ]

    /// Street-type keywords indicating a specific street/branch qualifier rather than a city name.
    private static let streetIndicators: Set<String> = [
        "ulice", "ul", "namesti", "nam", "trida", "tr", "nabrezi", "nadr", "nadrazi", "sidliste",
        "street", "st", "avenue", "ave", "road", "rd", "boulevard", "blvd", "square", "sq", "lane", "ln",
        "strasse", "str", "platz", "weg", "allee", "gasse", "via", "piazza", "rue", "place"
    ]

    /// Well-known countries / macro-regions for explicit broad-extent queries.
    private static let knownRegionsOrCountries: Set<String> = [
        "cesko", "ceska republika", "czechia", "czech republic", "slovensko", "slovakia",
        "nemecko", "germany", "deutschland", "rakousko", "austria", "osterreich",
        "polsko", "poland", "polska", "francie", "france", "italie", "italy", "italia",
        "spanelsko", "spain", "espana", "velka britanie", "united kingdom", "uk", "england",
        "usa", "united states", "canada", "japonsko", "japan", "australia", "brazil", "india",
        "morava", "moravia", "cechy", "bohemia", "slezsko", "silesia", "bavaria", "bavorsko",
        "evropa", "europe", "asia", "asie", "africa", "afrika"
    ]

    static func normalize(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
    }

    /// Tokens of a normalized string, ignoring punctuation and diacritics.
    static func tokens(_ text: String) -> [String] {
        normalize(text)
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .map(String.init)
    }

    /// Whether `title` is a strong textual match for `query`.
    ///
    /// Prefix matching alone rejects the most common real-world shape: the query is a *part* of the
    /// official name ("Šantovka" vs "Galerie Šantovka", "Lidl" vs "Lidl Olomouc"). Treating a
    /// whole-token containment as strong prevents a correct local result from being discarded as
    /// "ambiguous" and leaving the camera at country scale.
    static func isStrongTitleMatch(_ title: String, query: String) -> Bool {
        let normalizedTitle = normalize(title)
        let normalizedQuery = normalize(query)
        guard !normalizedTitle.isEmpty, !normalizedQuery.isEmpty else { return false }
        if normalizedTitle == normalizedQuery || normalizedTitle.hasPrefix(normalizedQuery) { return true }

        let titleTokens = Set(tokens(normalizedTitle))
        let queryTokens = tokens(normalizedQuery)
        guard !queryTokens.isEmpty else { return false }
        return queryTokens.allSatisfy { token in
            if titleTokens.contains(token) { return true }
            // Allow abbreviation/singular/plural forms of a meaningful token
            // ("mcdonalds" ↔ "mcdonald", "santovka" ↔ "santovky").
            return token.count >= 4 && titleTokens.contains {
                ($0.hasPrefix(token) || token.hasPrefix($0)) && $0.count >= 4
            }
        }
    }

    static func parse(_ query: SearchQuery, inVisibleRegion: Bool) -> ParsedSearchQuery {
        switch query {
        case let .category(category):
            return ParsedSearchQuery(
                rawQuery: category.displayTitle,
                normalizedQuery: normalize(category.displayTitle),
                intent: inVisibleRegion ? .visibleArea : .localCategory,
                matchedCategory: category,
                explicitLocality: nil,
                subjectTerms: [normalize(category.displayTitle)],
                hasHouseNumber: false,
                coordinates: nil
            )
        case let .suggestion(suggestion):
            let parsed = parseText(suggestion.title, inVisibleRegion: inVisibleRegion)
            if inVisibleRegion {
                return ParsedSearchQuery(
                    rawQuery: parsed.rawQuery, normalizedQuery: parsed.normalizedQuery,
                    intent: .visibleArea, matchedCategory: parsed.matchedCategory,
                    explicitLocality: parsed.explicitLocality, subjectTerms: parsed.subjectTerms,
                    hasHouseNumber: parsed.hasHouseNumber, coordinates: parsed.coordinates
                )
            }
            return parsed
        case let .text(raw):
            return parseText(raw, inVisibleRegion: inVisibleRegion)
        }
    }

    static func parseText(_ raw: String, inVisibleRegion: Bool = false) -> ParsedSearchQuery {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let norm = normalize(trimmed)

        if let point = GeoPoint.parse(trimmed) {
            return ParsedSearchQuery(
                rawQuery: trimmed, normalizedQuery: norm, intent: .coordinates,
                matchedCategory: nil, explicitLocality: nil, subjectTerms: [],
                hasHouseNumber: false, coordinates: point
            )
        }

        if let exactCategory = PlaceCategory.fromGeneralQuery(trimmed) {
            return ParsedSearchQuery(
                rawQuery: trimmed, normalizedQuery: norm,
                intent: inVisibleRegion ? .visibleArea : .localCategory,
                matchedCategory: exactCategory, explicitLocality: nil,
                subjectTerms: [norm], hasHouseNumber: false, coordinates: nil
            )
        }

        if knownRegionsOrCountries.contains(norm) {
            return ParsedSearchQuery(
                rawQuery: trimmed, normalizedQuery: norm,
                intent: inVisibleRegion ? .visibleArea : .regionOrCountry,
                matchedCategory: nil, explicitLocality: norm,
                subjectTerms: [norm], hasHouseNumber: false, coordinates: nil
            )
        }

        let tokens = norm.split(whereSeparator: { $0.isWhitespace || $0 == "," || $0 == "，" }).map(String.init)
        let hasHouseNumber = tokens.count >= 2 && tokens.contains { token in
            token.range(of: #"^\d+[a-z]?(/\d+[a-z]?)?$"#, options: .regularExpression) != nil
        }

        // Exact known chain query without locality (e.g. "Lidl", "Albert", "McDonald's", "Shell")
        if knownChains.contains(norm) {
            return ParsedSearchQuery(
                rawQuery: trimmed, normalizedQuery: norm,
                intent: inVisibleRegion ? .visibleArea : .localChain,
                matchedCategory: inferCategory(forChain: norm), explicitLocality: nil,
                subjectTerms: tokens, hasHouseNumber: false, coordinates: nil
            )
        }

        // Pattern 1: "<category or chain> <preposition> <locality>" (e.g. "restaurace v praze", "hotels in rome")
        if tokens.count >= 3 {
            for idx in 1..<(tokens.count - 1) where localityPrepositions.contains(tokens[idx]) {
                let left = tokens[0..<idx].joined(separator: " ")
                let right = tokens[(idx + 1)...].joined(separator: " ")
                guard !right.isEmpty else { continue }
                let locality = canonicalLocalityRoot(right)
                if let cat = PlaceCategory.fromGeneralQuery(left) {
                    return ParsedSearchQuery(
                        rawQuery: trimmed, normalizedQuery: norm,
                        intent: inVisibleRegion ? .visibleArea : .categoryInCity,
                        matchedCategory: cat, explicitLocality: locality,
                        subjectTerms: Array(tokens[0..<idx]), hasHouseNumber: hasHouseNumber, coordinates: nil
                    )
                }
                if knownChains.contains(left) {
                    return ParsedSearchQuery(
                        rawQuery: trimmed, normalizedQuery: norm,
                        intent: inVisibleRegion ? .visibleArea : .chainInCity,
                        matchedCategory: inferCategory(forChain: left), explicitLocality: locality,
                        subjectTerms: Array(tokens[0..<idx]), hasHouseNumber: hasHouseNumber, coordinates: nil
                    )
                }
            }
        }

        // Pattern 2: "<category> <locality>" (e.g. "restaurace olomouc", "kavarny brno", "parking vienna")
        if tokens.count >= 2, !hasHouseNumber {
            let first = tokens[0]
            let rest = tokens.dropFirst().joined(separator: " ")
            let restTokens = Array(tokens.dropFirst())
            let looksLikeStreet = restTokens.contains { streetIndicators.contains($0) }
            if let cat = PlaceCategory.fromGeneralQuery(first), !looksLikeStreet {
                return ParsedSearchQuery(
                    rawQuery: trimmed, normalizedQuery: norm,
                    intent: inVisibleRegion ? .visibleArea : .categoryInCity,
                    matchedCategory: cat, explicitLocality: canonicalLocalityRoot(rest),
                    subjectTerms: [first], hasHouseNumber: false, coordinates: nil
                )
            }
            // Pattern 3: "<chain> <locality or branch>" (e.g. "Lidl Olomouc" vs "Lidl Velkomoravská")
            if knownChains.contains(first) {
                let isBranchStreet = looksLikeStreet || rest.hasSuffix("ska") || rest.hasSuffix("cka")
                    || rest.hasSuffix("ova") || rest.hasSuffix("ni")
                return ParsedSearchQuery(
                    rawQuery: trimmed, normalizedQuery: norm,
                    intent: inVisibleRegion ? .visibleArea : (isBranchStreet ? .specificPlace : .chainInCity),
                    matchedCategory: inferCategory(forChain: first),
                    explicitLocality: isBranchStreet ? nil : canonicalLocalityRoot(rest),
                    subjectTerms: tokens, hasHouseNumber: hasHouseNumber, coordinates: nil
                )
            }
        }

        if hasHouseNumber {
            return ParsedSearchQuery(
                rawQuery: trimmed, normalizedQuery: norm,
                intent: inVisibleRegion ? .visibleArea : .specificAddress,
                matchedCategory: nil, explicitLocality: extractTrailingLocality(from: trimmed),
                subjectTerms: tokens, hasHouseNumber: true, coordinates: nil
            )
        }

        return ParsedSearchQuery(
            rawQuery: trimmed, normalizedQuery: norm,
            intent: inVisibleRegion ? .visibleArea : .specificPlace,
            matchedCategory: nil, explicitLocality: extractTrailingLocality(from: trimmed),
            subjectTerms: tokens, hasHouseNumber: false, coordinates: nil
        )
    }

    /// Refines an initial parsed query using actual provider result metadata (e.g. distinguishing
    /// a city search like "Tokio" or unambiguous distant landmark like "Eiffelova věž" from a local chain).
    static func refine(
        _ parsed: ParsedSearchQuery,
        with results: [PlaceResult],
        contextCenter: GeoPoint?
    ) -> ParsedSearchQuery {
        guard !results.isEmpty else { return parsed }
        if parsed.intent == .visibleArea || parsed.intent == .coordinates ||
            parsed.intent == .localCategory || parsed.intent == .categoryInCity ||
            parsed.intent == .chainInCity || parsed.intent == .regionOrCountry {
            return parsed
        }

        if parsed.intent == .specificPlace, let top = results.first {
            let normTitle = normalize(top.title)
            let isExactTop = normTitle == parsed.normalizedQuery || normTitle.hasPrefix(parsed.normalizedQuery)
            let placemark = top.item.placemark
            let isCityLike = top.category == nil &&
                (placemark.thoroughfare == nil || placemark.thoroughfare?.isEmpty == true) &&
                placemark.locality.map { normalize($0) == parsed.normalizedQuery || normalize($0) == normTitle } == true

            if isCityLike && isExactTop {
                return ParsedSearchQuery(
                    rawQuery: parsed.rawQuery, normalizedQuery: parsed.normalizedQuery,
                    intent: .city, matchedCategory: nil,
                    explicitLocality: canonicalLocalityRoot(normTitle),
                    subjectTerms: parsed.subjectTerms, hasHouseNumber: false, coordinates: nil
                )
            }

            // Detect an unambiguous distant explicit place (e.g. Eiffel Tower, Colosseum, specific hotel in Rome).
            if let contextCenter {
                let topDistance = top.point.distance(to: contextCenter)
                let allFar = results.allSatisfy { $0.point.distance(to: contextCenter) > 45_000 }
                if topDistance > 45_000 && (isExactTop || results.count == 1 || allFar) {
                    return ParsedSearchQuery(
                        rawQuery: parsed.rawQuery, normalizedQuery: parsed.normalizedQuery,
                        intent: .distantExplicit, matchedCategory: parsed.matchedCategory,
                        explicitLocality: parsed.explicitLocality,
                        subjectTerms: parsed.subjectTerms, hasHouseNumber: parsed.hasHouseNumber, coordinates: nil
                    )
                }
            }

            // If multiple local branches share the exact query name (e.g. a regional chain not in the static set),
            // treat as `.localChain` so camera fits the local group rather than zooming onto one random branch.
            if let contextCenter {
                let localExactMatches = results.filter { place in
                    place.point.distance(to: contextCenter) <= 25_000 &&
                        SearchIntentParser.isStrongTitleMatch(place.title, query: parsed.normalizedQuery)
                }
                if localExactMatches.count >= 2 && parsed.subjectTerms.count <= 2 && !parsed.hasHouseNumber {
                    return ParsedSearchQuery(
                        rawQuery: parsed.rawQuery, normalizedQuery: parsed.normalizedQuery,
                        intent: .localChain, matchedCategory: top.category,
                        explicitLocality: nil, subjectTerms: parsed.subjectTerms,
                        hasHouseNumber: false, coordinates: nil
                    )
                }
            }
        }

        return parsed
    }

    /// Normalizes common Czech locative inflections (e.g. "praze" -> "prah", "brne" -> "brn", "olomouci" -> "olomouc")
    /// so locality matching works cleanly across cases and languages.
    static func canonicalLocalityRoot(_ raw: String) -> String {
        let norm = normalize(raw)
        switch norm {
        case "praze", "prahy", "prahou", "prague": return "prah"
        case "brne", "brna", "brnem": return "brn"
        case "olomouci", "olomouce": return "olomouc"
        case "ostrave", "ostravy": return "ostrav"
        case "plzni", "plzne": return "plzen"
        case "liberci", "liberce": return "liberec"
        case "vidni", "viden", "wien", "vienna": return "vien"
        case "rime", "rim", "roma", "rome": return "rom"
        case "londyne", "londyn", "london": return "london"
        case "parizi", "pariz", "paris": return "paris"
        case "tokiu", "tokio", "tokyo": return "toky"
        case "berline", "berlin": return "berlin"
        default:
            if norm.count >= 5, norm.hasSuffix("i") || norm.hasSuffix("e") || norm.hasSuffix("u") {
                return String(norm.dropLast())
            }
            return norm
        }
    }

    private static func extractTrailingLocality(from raw: String) -> String? {
        let commaParts = raw.split(separator: ",").map { normalize(String($0)) }.filter { !$0.isEmpty }
        if commaParts.count >= 2, let last = commaParts.last {
            return canonicalLocalityRoot(last)
        }
        return nil
    }

    private static func inferCategory(forChain chain: String) -> PlaceCategory? {
        switch chain {
        case "lidl", "albert", "billa", "kaufland", "tesco", "penny", "penny market", "globus",
             "makro", "coop", "hruska", "zabka", "norma", "aldi", "rewe", "edeka", "spar",
             "interspar", "hofer", "carrefour", "auchan", "walmart", "costco":
            return .supermarkets
        case "mcdonald", "mcdonalds", "mcdonald's", "kfc", "burger king", "subway",
             "bageterie boulevard", "pizza hut", "domino", "dominos":
            return .restaurants
        case "starbucks", "costa coffee":
            return .cafes
        case "shell", "omv", "orlen", "benzina", "mol", "eurooil", "bp", "total", "aral", "eni", "agip":
            return .fuel
        case "dr max", "dr. max", "benu":
            return .pharmacies
        case "csob", "komercni banka", "ceska sporitelna", "raiffeisenbank", "air bank", "moneta", "unicredit":
            return .atms
        default:
            return .shops
        }
    }
}
