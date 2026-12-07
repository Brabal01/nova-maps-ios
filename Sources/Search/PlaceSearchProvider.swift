import Contacts
import MapKit
import OSLog
import SwiftUI

enum PlaceProviderKind: String, Codable, CaseIterable, Sendable, Hashable {
    case appleMaps
    case photonOSM
    case openStreetMap
    case wikimedia
    case wikidata
    /// Legacy saved-data identity only. The unofficial Google web transport is retired by SEC-001;
    /// existing pins, recents and identifiers must still decode without activating a request.
    case googlePlaces

    var displayName: String {
        switch self {
        case .appleMaps: "Apple Maps"
        case .photonOSM: "Photon (OpenStreetMap)"
        case .openStreetMap: "OpenStreetMap"
        case .wikimedia: "Wikimedia Commons"
        case .wikidata: "Wikidata"
        case .googlePlaces: "Google Places"
        }
    }

    /// Google Places results must remain license-isolated and never be merged with other providers.
    var requiresLicenseIsolation: Bool {
        self == .googlePlaces
    }
}

struct PlaceIdentifier: Hashable, Codable, Sendable {
    let provider: PlaceProviderKind
    let rawValue: String
}

struct PhotonPlaceRecord: Hashable, Sendable {
    let osmID: Int64?
    let osmType: String?
    let name: String
    let subtitle: String?
    let street: String?
    let houseNumber: String?
    let city: String?
    let country: String?
    let osmKey: String?
    let osmValue: String?
    let point: GeoPoint

    var osmIdentifier: String? {
        guard let osmID else { return nil }
        let prefix = osmType?.uppercased() ?? "N"
        return "\(prefix)\(osmID)"
    }
}

enum PlaceSuggestionToken {
    case apple(MKLocalSearchCompletion)
    case photon(PhotonPlaceRecord)
    /// Debug-only parser fixture token. No Release search provider creates it after SEC-001.
    case google(GooglePlaceRecord)
}

enum PlaceCategory: String, CaseIterable, Identifiable, Sendable {
    case restaurants, cafes, supermarkets, hotels, fuel, parking, pharmacies, sights, atms, transit, charging, shops, hospitals

    var id: String { rawValue }

    var title: LocalizedStringKey { LocalizedStringKey(titleKey) }
    var displayTitle: String { Bundle.main.localizedString(forKey: titleKey, value: nil, table: nil) }

    private var titleKey: String {
        switch self {
        case .restaurants: "Restaurants"
        case .cafes: "Cafés"
        case .supermarkets: "Supermarkets"
        case .hotels: "Hotels"
        case .fuel: "Fuel"
        case .parking: "Parking"
        case .pharmacies: "Pharmacies"
        case .sights: "Sights"
        case .atms: "ATMs"
        case .transit: "Transit stops"
        case .charging: "EV charging"
        case .shops: "Shops"
        case .hospitals: "Hospitals"
        }
    }

    var symbol: String {
        switch self {
        case .restaurants: "fork.knife"
        case .cafes: "cup.and.saucer.fill"
        case .supermarkets: "cart.fill"
        case .hotels: "bed.double"
        case .fuel: "fuelpump"
        case .parking: "parkingsign"
        case .pharmacies: "pills.fill"
        case .sights: "building.columns.fill"
        case .atms: "banknote.fill"
        case .transit: "bus"
        case .charging: "bolt.car"
        case .shops: "bag"
        case .hospitals: "cross.case"
        }
    }

    var mapKitCategories: [MKPointOfInterestCategory] {
        switch self {
        case .restaurants: [.restaurant]
        case .cafes: [.cafe]
        case .supermarkets: [.foodMarket]
        case .hotels: [.hotel]
        case .fuel: [.gasStation]
        case .parking: [.parking]
        case .pharmacies: [.pharmacy]
        case .sights: [.landmark, .museum]
        case .atms: [.atm, .bank]
        case .transit: [.publicTransport]
        case .charging: [.evCharger]
        case .shops: [.store]
        case .hospitals: [.hospital]
        }
    }

    static func fromGeneralQuery(_ value: String) -> Self? {
        switch value.trimmingCharacters(in: .whitespacesAndNewlines)
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "cs")) {
        case "restaurace", "restaurant", "restaurants": .restaurants
        case "kavarna", "kavarny", "cafe", "cafes", "coffee", "coffee shops": .cafes
        case "supermarket", "supermarkety", "supermarkets", "grocery", "groceries", "potraviny": .supermarkets
        case "hotel", "hotely", "hotels": .hotels
        case "cerpaci stanice", "benzinky", "benzinka", "benzin", "nafta",
             "fuel", "gas", "gas stations", "petrol stations", "gas station", "petrol station": .fuel
        case "parkoviste", "parkovani", "parking", "parking lots", "parkovaci dum", "parking garage",
             "garaze", "garage", "garages", "podzemni parkoviste", "underground parking", "p+r",
             "park and ride", "car park": .parking
        case "lekarna", "lekarny", "pharmacy", "pharmacies": .pharmacies
        case "pamatky", "pamatka", "sights", "landmarks", "attractions": .sights
        case "bankomat", "bankomaty", "atm", "atms": .atms
        case "mhd", "zastavka", "zastavky", "verejna doprava", "transit", "public transport", "bus stop": .transit
        case "nabijeni", "ev charging", "charging", "charging station": .charging
        case "obchody", "obchod", "shops", "store", "stores": .shops
        case "nemocnice", "hospital", "hospitals": .hospitals
        default: nil
        }
    }
}

struct PlaceSuggestion: Identifiable {
    let id: UUID
    let title: String
    let subtitle: String
    let provider: PlaceProviderKind
    let token: PlaceSuggestionToken

    var completion: MKLocalSearchCompletion? {
        if case let .apple(completion) = token { return completion }
        return nil
    }

    init(title: String, subtitle: String, completion: MKLocalSearchCompletion, disambiguator: Int = 0) {
        self.title = title
        self.subtitle = subtitle
        self.provider = .appleMaps
        self.token = .apple(completion)
        self.id = Self.deterministicID(
            provider: .appleMaps,
            title: title,
            subtitle: subtitle,
            token: .apple(completion),
            disambiguator: disambiguator
        )
    }

    init(title: String, subtitle: String, provider: PlaceProviderKind, token: PlaceSuggestionToken, disambiguator: Int = 0) {
        self.title = title
        self.subtitle = subtitle
        self.provider = provider
        self.token = token
        self.id = Self.deterministicID(
            provider: provider,
            title: title,
            subtitle: subtitle,
            token: token,
            disambiguator: disambiguator
        )
    }

    /// Generates a refresh-stable UUID so autocomplete rows retain SwiftUI & VoiceOver identity
    /// across SDK refreshes while keeping distinct branches or providers separate.
    static func deterministicID(
        provider: PlaceProviderKind,
        title: String,
        subtitle: String,
        token: PlaceSuggestionToken,
        disambiguator: Int = 0
    ) -> UUID {
        let normTitle = SearchIntentParser.normalize(title)
        let normSub = SearchIntentParser.normalize(subtitle)
        let tokenSeed: String
        switch token {
        case .apple:
            tokenSeed = "apple"
        case let .photon(record):
            if let osmID = record.osmIdentifier {
                tokenSeed = "photon:\(osmID)"
            } else {
                let latQ = Int((record.point.latitude * 10_000).rounded())
                let lonQ = Int((record.point.longitude * 10_000).rounded())
                tokenSeed = "photon:\(latQ):\(lonQ)"
            }
        case let .google(record):
            tokenSeed = "google:\(record.placeID ?? record.featureID ?? record.name)"
        }
        let base = "sug:\(provider.rawValue):\(tokenSeed):\(normTitle)|\(normSub)"
        let seed = disambiguator == 0 ? base : "\(base)#\(disambiguator)"
        return PlaceResult.stableUUID(from: seed)
    }
}

struct PlaceResult: Identifiable {
    let id: UUID
    let item: MKMapItem
    let point: GeoPoint
    let provider: PlaceProviderKind
    let externalID: PlaceIdentifier?
    let customSubtitle: String?
    let customCategory: PlaceCategory?
    let osmTags: [String: String]?
    /// The OpenStreetMap key and value of the object, for example "amenity" and "parking".
    /// They identify the kind of a place without a second network request.
    let osmKey: String?
    let osmValue: String?
    /// Debug-only Google parser metadata. It is never populated by a Release search path.
    let googleRecord: GooglePlaceRecord?

    init(
        id: UUID? = nil,
        item: MKMapItem,
        point: GeoPoint,
        provider: PlaceProviderKind = .appleMaps,
        externalID: PlaceIdentifier? = nil,
        customSubtitle: String? = nil,
        customCategory: PlaceCategory? = nil,
        osmTags: [String: String]? = nil,
        osmKey: String? = nil,
        osmValue: String? = nil,
        googleRecord: GooglePlaceRecord? = nil
    ) {
        self.item = item
        self.point = point
        self.provider = provider
        self.externalID = externalID
        self.customSubtitle = customSubtitle
        self.customCategory = customCategory
        self.osmTags = osmTags
        self.osmKey = osmKey
        self.osmValue = osmValue
        self.googleRecord = googleRecord
        self.id = id ?? Self.deterministicID(
            item: item,
            point: point,
            provider: provider,
            externalID: externalID,
            customCategory: customCategory
        )
    }

    /// Generates a deterministic, refresh-stable UUID so map annotations and list rows retain identity
    /// across query refreshes without flickering or duplicate-ID crashes.
    static func deterministicID(
        item: MKMapItem,
        point: GeoPoint,
        provider: PlaceProviderKind,
        externalID: PlaceIdentifier?,
        customCategory: PlaceCategory?,
        salt: Int = 0
    ) -> UUID {
        let seed: String
        if let appleID = item.identifier?.rawValue, !appleID.isEmpty {
            seed = "apple:\(appleID)"
        } else if let externalID {
            seed = "ext:\(externalID.provider.rawValue):\(externalID.rawValue)"
        } else {
            let normTitle = normalize(item.name ?? "")
            let latQ = Int((point.latitude * 10_000).rounded())
            let lonQ = Int((point.longitude * 10_000).rounded())
            let house = item.placemark.subThoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
            let cat = customCategory?.rawValue ?? item.pointOfInterestCategory?.rawValue ?? ""
            seed = "geo:\(provider.rawValue):\(normTitle):\(latQ):\(lonQ):\(house):\(cat)"
        }
        let salted = salt == 0 ? seed : "\(seed)#\(salt)"
        return stableUUID(from: salted)
    }

    static func stableUUID(from string: String) -> UUID {
        var h1: UInt64 = 0xcbf29ce484222325
        var h2: UInt64 = 0x84222325cbf29ce4
        let prime: UInt64 = 0x100000001b3
        for (idx, byte) in string.utf8.enumerated() {
            if idx & 1 == 0 {
                h1 ^= UInt64(byte)
                h1 = h1 &* prime
            } else {
                h2 ^= UInt64(byte)
                h2 = h2 &* prime
            }
        }
        h1 ^= h2 >> 17
        h2 ^= h1 << 13
        var bytes: [UInt8] = Array(repeating: 0, count: 16)
        for i in 0..<8 {
            bytes[i] = UInt8((h1 >> (i * 8)) & 0xFF)
            bytes[i + 8] = UInt8((h2 >> (i * 8)) & 0xFF)
        }
        // RFC 4122 version 5 / variant 1 bit layout
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        ))
    }

    var title: String { item.name ?? String(localized: "Place") }
    var subtitle: String? { customSubtitle ?? item.placemark.title }
    var shortAddress: String? { customSubtitle ?? Self.shortAddress(of: item) }

    static func shortAddress(of item: MKMapItem) -> String? {
        let address = item.placemark
        let components = [address.thoroughfare, address.subThoroughfare].compactMap { $0 }
        let street = components.joined(separator: " ")
        if !street.isEmpty {
            return [street, address.locality].compactMap { $0 }.joined(separator: ", ")
        }
        return address.locality ?? address.title
    }
    var category: PlaceCategory? {
        if let customCategory { return customCategory }
        guard let mapKitCategory = item.pointOfInterestCategory else { return nil }
        return PlaceCategory.allCases.first { $0.mapKitCategories.contains(mapKitCategory) }
    }
    var symbol: String { category?.symbol ?? "mappin" }

    private enum Identity: Hashable {
        case apple(String)
        case external(PlaceIdentifier)
    }

    /// Multi-attribute safe deduplication (fixes audit F-024 & guarantees 100% unique stable UUIDs):
    /// Merges two results ONLY on exact provider ID match or strict normalized name + compatible category
    /// + non-conflicting address + tight spatial proximity (<= 35 m). Distinct businesses in the same building
    /// (e.g. a hotel and a café, or two shops at the same address) are never collapsed.
    static func unique(_ places: [PlaceResult]) -> [PlaceResult] {
        var knownIDs = Set<Identity>()
        var usedUUIDs = Set<UUID>()
        var kept: [PlaceResult] = []
        kept.reserveCapacity(places.count)
        for place in places {
            if let appleID = place.item.identifier?.rawValue, !appleID.isEmpty {
                guard knownIDs.insert(.apple(appleID)).inserted else { continue }
            }
            if let externalID = place.externalID {
                guard knownIDs.insert(.external(externalID)).inserted else { continue }
            }
            let isDuplicate = kept.contains { existing in
                areLikelySamePlace(existing, place)
            }
            guard !isDuplicate else { continue }

            // Guarantee unique UUID even if two distinct businesses in the same building hashed identically.
            if usedUUIDs.insert(place.id).inserted {
                kept.append(place)
            } else {
                var salt = 1
                var candidateID = deterministicID(
                    item: place.item, point: place.point, provider: place.provider,
                    externalID: place.externalID, customCategory: place.customCategory, salt: salt
                )
                while !usedUUIDs.insert(candidateID).inserted {
                    salt += 1
                    candidateID = deterministicID(
                        item: place.item, point: place.point, provider: place.provider,
                        externalID: place.externalID, customCategory: place.customCategory, salt: salt
                    )
                }
                kept.append(PlaceResult(
                    id: candidateID,
                    item: place.item,
                    point: place.point,
                    provider: place.provider,
                    externalID: place.externalID,
                    customSubtitle: place.customSubtitle,
                    customCategory: place.customCategory,
                    osmTags: place.osmTags,
                    osmKey: place.osmKey,
                    osmValue: place.osmValue,
                    googleRecord: place.googleRecord
                ))
            }
        }
        return kept
    }

    static func areLikelySamePlace(_ lhs: PlaceResult, _ rhs: PlaceResult) -> Bool {
        // License-isolated providers (e.g. future Google Places) must never be merged with third-party entries.
        if lhs.provider.requiresLicenseIsolation != rhs.provider.requiresLicenseIsolation {
            return false
        }
        let distance = lhs.point.distance(to: rhs.point)
        guard distance <= 35 else { return false }

        // Categories must not conflict (e.g. never merge a Hotel with a Restaurant at the same building).
        if let lc = lhs.category, let rc = rhs.category, lc != rc {
            return false
        }

        let lTitle = normalize(lhs.title)
        let rTitle = normalize(rhs.title)
        guard !lTitle.isEmpty, lTitle == rTitle else { return false }

        // If both have house numbers and they differ, they are distinct addresses/units.
        let lNum = lhs.item.placemark.subThoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rNum = rhs.item.placemark.subThoroughfare?.trimmingCharacters(in: .whitespacesAndNewlines)
        if let lNum, let rNum, !lNum.isEmpty, !rNum.isEmpty, lNum.caseInsensitiveCompare(rNum) != .orderedSame {
            return false
        }

        // SEARCH-002: two same-name branches can share a building footprint while their displayed
        // address differs. Compare the street/number signature, not the full formatted string, so
        // city/postcode formatting differences on a true duplicate still merge.
        if let lAddress = addressSignature(lhs.shortAddress),
           let rAddress = addressSignature(rhs.shortAddress),
           lAddress != rAddress {
            return false
        }
        return true
    }

    private static func addressSignature(_ address: String?) -> String? {
        guard let address else { return nil }
        let tokens = normalize(address).split(separator: " ")
        guard let numberIndex = tokens.firstIndex(where: { $0.contains(where: \.isNumber) }) else {
            return nil
        }
        let number = String(tokens[numberIndex].filter(\.isNumber))
        let street = tokens[..<numberIndex].joined(separator: " ")
        guard !number.isEmpty, !street.isEmpty else { return nil }
        return "\(street)|\(number)"
    }

    static func ranked(_ places: [PlaceResult], query: String?, around center: GeoPoint) -> [PlaceResult] {
        let parsed = query.map { SearchIntentParser.parseText($0) }
        return ranked(places, parsedQuery: parsed, contextCenter: center)
    }

    static func ranked(
        _ places: [PlaceResult],
        parsedQuery: ParsedSearchQuery?,
        contextCenter: GeoPoint
    ) -> [PlaceResult] {
        guard places.count > 1 else { return places }
        let normalizedQuery = parsedQuery?.normalizedQuery ?? ""
        struct ScoredPlace {
            let place: PlaceResult
            let score: Double
            let distance: Double
            let tieBreak: String
        }
        let scored: [ScoredPlace] = places.map { place in
            ScoredPlace(
                place: place,
                score: relevanceScore(place, query: normalizedQuery, parsedQuery: parsedQuery, center: contextCenter),
                distance: place.point.distance(to: contextCenter),
                tieBreak: place.id.uuidString
            )
        }
        return scored.sorted { lhs, rhs in
            if abs(lhs.score - rhs.score) > 0.01 { return lhs.score > rhs.score }
            if abs(lhs.distance - rhs.distance) > 0.5 { return lhs.distance < rhs.distance }
            return lhs.tieBreak < rhs.tieBreak
        }.map(\.place)
    }

    static func relevanceScore(
        _ place: PlaceResult,
        query: String,
        parsedQuery: ParsedSearchQuery? = nil,
        center: GeoPoint
    ) -> Double {
        var score = 0.0
        let name = normalize(place.title)
        let subtitle = place.shortAddress.map(normalize) ?? ""
        let locality = place.item.placemark.locality.map(normalize) ?? ""
        let combined = "\(name) \(subtitle) \(locality)"

        if !query.isEmpty {
            let subjectText = parsedQuery?.subjectTerms.joined(separator: " ") ?? query
            let matchTarget = subjectText.isEmpty ? query : subjectText
            if name == query || name == matchTarget {
                score += 140
            } else if name.hasPrefix(query) || name.hasPrefix(matchTarget) {
                score += 88
            } else if name.contains(query) || name.contains(matchTarget) {
                score += 52
            } else {
                let queryTokens = (parsedQuery?.subjectTerms ?? query.split(separator: " ").map(String.init))
                    .filter { $0.count >= 2 }
                let nameTokens = name.split(separator: " ").map(String.init)
                var exactHits = 0
                var fuzzyHits = 0
                for token in queryTokens {
                    if combined.contains(token) {
                        exactHits += 1
                    } else if token.count >= 4 && nameTokens.contains(where: { isWithinOneEdit(token, $0) }) {
                        fuzzyHits += 1
                    }
                }
                if !queryTokens.isEmpty && exactHits == queryTokens.count {
                    score += 64
                } else {
                    score += Double(exactHits) * 18 + Double(fuzzyHits) * 10
                }
            }
            if !subtitle.isEmpty && subtitle.contains(query) {
                score += 22
            }
        }

        // Explicit locality match boost (e.g. "Lidl Olomouc" while viewing Prague ranks Olomouc branches #1).
        if let explicitLocality = parsedQuery?.explicitLocality, !explicitLocality.isEmpty {
            if locality.contains(explicitLocality) || subtitle.contains(explicitLocality) || name.contains(explicitLocality) {
                score += 95
            }
        }

        // Category alignment bonus
        if let wantedCategory = parsedQuery?.matchedCategory, place.category == wantedCategory {
            score += 24
        }

        // Intent-aware distance weighting: steep local preference for local categories/chains,
        // gentler decay for explicit distant places so exact landmarks outrank weak local matches.
        let distanceKm = max(0.05, place.point.distance(to: center) / 1_000.0)
        let isLocalBiased = parsedQuery?.intent.isLocalBiased ?? true
        if isLocalBiased {
            score += max(-30, 48 - log10(distanceKm + 1) * 26)
        } else if parsedQuery?.explicitLocality != nil {
            score += max(0, 14 - log10(distanceKm + 1) * 4)
        } else {
            score += max(0, 30 - log10(distanceKm + 1) * 11)
        }

        // Completeness bonuses
        if place.category != nil { score += 6 }
        if let addr = place.shortAddress, !addr.isEmpty { score += 5 }
        if place.item.phoneNumber != nil || place.item.url != nil { score += 3 }
        return score
    }

    /// Bounded 1-edit Damerau-Levenshtein check for typo tolerance without matching unrelated words.
    private static func isWithinOneEdit(_ a: String, _ b: String) -> Bool {
        let aChars = Array(a)
        let bChars = Array(b)
        let diff = abs(aChars.count - bChars.count)
        guard diff <= 1, min(aChars.count, bChars.count) >= 4 else { return false }
        var i = 0, j = 0, edits = 0
        while i < aChars.count && j < bChars.count {
            if aChars[i] == bChars[j] {
                i += 1; j += 1
            } else {
                edits += 1
                if edits > 1 { return false }
                if aChars.count == bChars.count {
                    // Check adjacent transposition
                    if i + 1 < aChars.count && aChars[i] == bChars[j + 1] && aChars[i + 1] == bChars[j] {
                        i += 2; j += 2
                    } else {
                        i += 1; j += 1
                    }
                } else if aChars.count > bChars.count {
                    i += 1
                } else {
                    j += 1
                }
            }
        }
        return edits + (aChars.count - i) + (bChars.count - j) <= 1
    }

    private static func normalize(_ text: String) -> String {
        SearchIntentParser.normalize(text)
    }
}

/// Evaluates whether primary Apple Maps search results are sufficient or should be augmented
/// with Photon/OpenStreetMap results in Hybrid Search 3.0 (fixes audit F-006 + geographic relevance).
enum HybridSearchQualityEvaluator {
    static func shouldAugmentWithSecondary(
        primaryResults: [PlaceResult],
        query: SearchQuery,
        parsed: ParsedSearchQuery? = nil,
        center: GeoPoint?,
        lowDataMode: Bool
    ) -> Bool {
        if lowDataMode && !primaryResults.isEmpty {
            return false
        }
        switch query {
        case .suggestion:
            return primaryResults.isEmpty
        case .category(let category):
            let local: [PlaceResult]
            if let center {
                local = primaryResults.filter { $0.point.distance(to: center) <= 35_000 }
            } else {
                local = primaryResults
            }
            if primaryResults.count < 6 { return true }
            if local.count < 6 { return true }
            return !local.contains(where: { $0.category == category })
        case let .text(raw):
            if primaryResults.count < 4 { return true }
            let trimmed = SearchIntentParser.normalize(raw)
            guard !trimmed.isEmpty else { return false }
            let resolvedParsed = parsed ?? SearchIntentParser.parseText(raw)
            // If local query returned only distant results (> 35 km), augment with Photon.
            if resolvedParsed.intent.isLocalBiased, let center,
               primaryResults.allSatisfy({ $0.point.distance(to: center) > 35_000 }) {
                return true
            }
            let hasStrongTitleMatch = primaryResults.prefix(5).contains { place in
                let name = SearchIntentParser.normalize(place.title)
                return name == trimmed || name.hasPrefix(trimmed) || name.contains(trimmed)
            }
            if !hasStrongTitleMatch { return true }
            let hasCompleteAddress = primaryResults.prefix(3).contains { ($0.shortAddress ?? "").isEmpty == false }
            return !hasCompleteAddress
        }
    }
}

enum SearchQuery {
    case text(String)
    case category(PlaceCategory)
    case suggestion(PlaceSuggestion)
}

struct SearchExecutionOutcome {
    let places: [PlaceResult]
    let fallbackUsed: String?
    let partialFailure: Bool
    let providerCalls: Int

    init(places: [PlaceResult], fallbackUsed: String? = nil, partialFailure: Bool = false, providerCalls: Int = 1) {
        self.places = places
        self.fallbackUsed = fallbackUsed
        self.partialFailure = partialFailure
        self.providerCalls = providerCalls
    }
}

@MainActor
protocol PlaceSearchProvider: AnyObject {
    var providerConfigurationSignature: String { get }
    var isCategorySearchDisabled: Bool { get }
    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void)
    func cancelSuggestions()
    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult]
    func execute(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> SearchExecutionOutcome
    func cancelSearch()
}

extension PlaceSearchProvider {
    var providerConfigurationSignature: String { "default|\(Locale.current.identifier)" }
    var isCategorySearchDisabled: Bool { false }
    func execute(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> SearchExecutionOutcome {
        let places = try await results(for: query, region: region, inVisibleRegion: inVisibleRegion)
        return SearchExecutionOutcome(places: places)
    }
}

@MainActor
final class ApplePlaceSearchProvider: PlaceSearchProvider, NearbyRouteSearchProvider {
    private var activeSuggestions: (id: UUID, completer: MKLocalSearchCompleter, delegate: CompletionDelegate)?
    private var search: MKLocalSearch?

    func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                 onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
        cancelSuggestions()
        let id = UUID()
        let delegate = CompletionDelegate { [weak self] errorCode in
            Task { @MainActor [weak self] in
                guard let active = self?.activeSuggestions, active.id == id else { return }
                if let errorCode {
                    Diagnostics.search.debug("Autocomplete failed, error code \(errorCode, privacy: .public)")
                    onUpdate([])
                    return
                }
                var seenCounts: [String: Int] = [:]
                let mapped: [PlaceSuggestion] = active.completer.results.prefix(8).map { completion in
                    let key = "\(SearchIntentParser.normalize(completion.title))|\(SearchIntentParser.normalize(completion.subtitle))"
                    let count = seenCounts[key, default: 0]
                    seenCounts[key] = count + 1
                    return PlaceSuggestion(title: completion.title, subtitle: completion.subtitle, completion: completion, disambiguator: count)
                }
                onUpdate(mapped)
            }
        }
        let completer = MKLocalSearchCompleter()
        completer.region = region
        completer.regionPriority = inVisibleRegion ? .required : .default
        completer.resultTypes = [.address, .pointOfInterest]
        completer.delegate = delegate
        activeSuggestions = (id, completer, delegate)
        completer.queryFragment = query
    }

    func cancelSuggestions() {
        activeSuggestions?.completer.delegate = nil
        activeSuggestions?.completer.cancel()
        activeSuggestions = nil
    }

    func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
        cancelSearch()
        let search: MKLocalSearch
        switch query {
        case let .category(category):
            let request = MKLocalPointsOfInterestRequest(coordinateRegion: region)
            request.pointOfInterestFilter = MKPointOfInterestFilter(including: category.mapKitCategories)
            search = MKLocalSearch(request: request)
        case let .text(text):
            let request = MKLocalSearch.Request()
            request.naturalLanguageQuery = text
            request.region = region
            request.resultTypes = [.address, .pointOfInterest]
            request.regionPriority = inVisibleRegion ? .required : .default
            search = MKLocalSearch(request: request)
        case let .suggestion(suggestion):
            switch suggestion.token {
            case let .apple(completion):
                let request = MKLocalSearch.Request(completion: completion)
                request.region = region
                request.regionPriority = inVisibleRegion ? .required : .default
                search = MKLocalSearch(request: request)
            case let .photon(record):
                return [PhotonPlaceSearchProvider.makePlaceResult(from: record)]
            case .google:
                // SEC-001: the unofficial Google transport is retired. No Release search path
                // creates this token; a legacy in-memory token must not trigger a lookup.
                return []
            }
        }

        return try await perform(search)
    }

    func nearby(_ category: PlaceCategory, center: GeoPoint, radius: Double) async throws -> [PlaceResult] {
        cancelSearch()
        let request = MKLocalPointsOfInterestRequest(center: center.coordinate, radius: radius)
        request.pointOfInterestFilter = MKPointOfInterestFilter(including: category.mapKitCategories)
        do {
            return try await perform(MKLocalSearch(request: request))
        } catch {
            if Task.isCancelled { throw CancellationError() }
            let failure = error as NSError
            if failure.domain == MKError.errorDomain {
                if failure.code == MKError.Code.placemarkNotFound.rawValue { return [] }
                if failure.code == MKError.Code.loadingThrottled.rawValue { throw RoutingIssue.throttled }
            }
            throw error
        }
    }

    private func perform(_ search: MKLocalSearch) async throws -> [PlaceResult] {
        self.search = search
        defer { if self.search === search { self.search = nil } }
        let response = try await withTaskCancellationHandler {
            try await search.start()
        } onCancel: {
            Task { @MainActor in search.cancel() }
        }
        return response.mapItems.compactMap { item in
            GeoPoint(coordinate: item.placemark.coordinate).map { PlaceResult(item: item, point: $0) }
        }
    }

    func cancelSearch() {
        search?.cancel()
        search = nil
    }
}

private final class CompletionDelegate: NSObject, MKLocalSearchCompleterDelegate {
    private let report: @Sendable (Int?) -> Void

    init(report: @escaping @Sendable (Int?) -> Void) {
        self.report = report
    }

    func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        report(nil)
    }

    func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: any Error) {
        report((error as NSError).code)
    }
}
