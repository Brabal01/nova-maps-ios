import Foundation
import Observation
import OSLog

struct PlaceAttribution: Equatable, Hashable, Sendable {
    let provider: PlaceProviderKind
    let detail: String?
}

struct PlacePhoto: Equatable, Identifiable, Sendable {
    let id: String
    let thumbnailURL: URL
    let fullURL: URL
    let author: String
    let license: String
    let sourceURL: URL?
}

struct PlaceAmenity: Equatable, Identifiable, Sendable {
    let id: String
    let icon: String
    let labelKey: String
    let valueText: String?
}

struct EnrichedPlaceDetails: Equatable, Sendable {
    let osmID: String?
    let openingHours: ParsedOpeningHours?
    let phone: String?
    let website: URL?
    let description: String?
    let descriptionSource: String?
    let amenities: [PlaceAmenity]
    let photos: [PlacePhoto]
    let attributions: [PlaceAttribution]
    let fetchedAt: Date
}

/// A verified OpenStreetMap object identity. It is the only key that may attach source data
/// to a place, because it names one concrete object instead of a name or a coordinate.
struct OSMObjectIdentity: Hashable, Sendable {
    let kind: String
    let id: Int64

    var key: String { "\(kind):\(id)" }
}

/// Strictly validates that an OpenStreetMap candidate belongs to the same real-world place
/// before attaching opening hours, website, phone, description, or photos.
enum PlaceEntityMatcher {
    private static let stopWords: Set<String> = [
        "sro", "as", "spol", "ltd", "inc", "llc", "gmbh", "the", "a", "an", "u", "na", "v", "ve", "restaurant", "restaurace", "cafe", "kavarna", "hotel"
    ]

    static func isMatch(
        targetName: String,
        targetPoint: GeoPoint,
        candidateName: String,
        candidatePoint: GeoPoint,
        exactOSMIDMatch: Bool = false
    ) -> Bool {
        if exactOSMIDMatch { return true }
        let distance = targetPoint.distance(to: candidatePoint)
        guard distance <= 75 else { return false }

        let targetNorm = normalize(targetName)
        let candidateNorm = normalize(candidateName)
        guard !targetNorm.isEmpty, !candidateNorm.isEmpty else { return false }

        if targetNorm == candidateNorm { return true }

        let similarity = nameSimilarity(targetNorm, candidateNorm)
        if distance <= 45 {
            return similarity >= 0.55
        }
        return similarity >= 0.80
    }

    static func nameSimilarity(_ a: String, _ b: String) -> Double {
        if a == b { return 1.0 }
        let aTokens = meaningfulTokens(a)
        let bTokens = meaningfulTokens(b)
        guard !aTokens.isEmpty, !bTokens.isEmpty else {
            if a.contains(b) || b.contains(a) {
                let minLen = Double(min(a.count, b.count))
                let maxLen = Double(max(a.count, b.count))
                return maxLen > 0 ? minLen / maxLen : 0
            }
            return 0
        }
        let intersection = aTokens.intersection(bTokens).count
        let union = aTokens.union(bTokens).count
        let jaccard = union > 0 ? Double(intersection) / Double(union) : 0
        if a.contains(b) || b.contains(a) {
            return max(jaccard, 0.72)
        }
        return jaccard
    }

    private static func normalize(_ text: String) -> String {
        text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }

    private static func meaningfulTokens(_ normalized: String) -> Set<String> {
        let all = Set(normalized.split(separator: " ").map(String.init))
        let filtered = all.subtracting(stopWords)
        return filtered.isEmpty ? all : filtered
    }
}

/// V6.4.2 safety gate. The global suspension is replaced by a narrow, explicitly authorized
/// provider-specific rule: only Photon results with an exact OSM object identity are eligible.
/// Apple and Google places are never matched by name or proximity.
enum PlaceEnrichmentPolicy {
    /// Kept for source compatibility with the old tests and callers. Enrichment is no longer
    /// globally suspended; `isAllowed` now requires the explicit opt-in plus exact identity.
    static let isTemporarilySuspended = false

    /// Returns the OSM object kind and numeric id for a verified Photon identity.
    static func exactOSMIdentity(_ selection: MapSelection) -> (kind: String, id: Int64)? {
        guard selection.provider == .photonOSM,
              let externalID = selection.externalID,
              externalID.provider == .photonOSM else { return nil }
        return exactOSMIdentity(rawValue: externalID.rawValue)
    }

    /// Returns the OSM object kind and numeric id for a verified search result identity.
    /// Only an exact OpenStreetMap identity may carry source data.
    static func exactOSMIdentity(for result: PlaceResult) -> (kind: String, id: Int64)? {
        guard result.provider == .photonOSM,
              let externalID = result.externalID,
              externalID.provider == .photonOSM else { return nil }
        return exactOSMIdentity(rawValue: externalID.rawValue)
    }

    static func exactOSMIdentity(rawValue: String) -> (kind: String, id: Int64)? {
        let raw = rawValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let prefix = raw.first,
              ["N", "W", "R"].contains(String(prefix)),
              let id = Int64(raw.dropFirst()),
              id > 0 else { return nil }
        let kind = prefix == "N" ? "node" : (prefix == "W" ? "way" : "relation")
        return (kind, id)
    }

    static func isEligible(_ selection: MapSelection) -> Bool {
        exactOSMIdentity(selection) != nil
    }

    @MainActor
    static func isAllowed(settings: MapSettings) -> Bool {
        !isTemporarilySuspended && settings.externalPlaceEnrichmentEnabled
    }

    @MainActor
    static func isAllowed(settings: MapSettings, selection: MapSelection) -> Bool {
        isAllowed(settings: settings) && isEligible(selection)
    }
}

protocol EnrichmentNetworkClient: Sendable {
    func data(for request: URLRequest) async throws -> (Data, URLResponse)
    func data(from url: URL) async throws -> (Data, URLResponse)
}

extension URLSession: EnrichmentNetworkClient {}

@MainActor @Observable
final class PlaceEnrichmentService {
    enum Status: Equatable {
        case idle, loading, loaded, unavailable
    }

    private struct CacheEntry {
        let details: EnrichedPlaceDetails
        let timestamp: Date
    }

    @ObservationIgnored private static var sharedCache: [String: CacheEntry] = [:]
    /// Photos are cached per verified OpenStreetMap identity so a search row and the place
    /// detail share one lookup. The cache never crosses a provider or license boundary.
    @ObservationIgnored private static var sharedPhotoCache: [String: PhotoCacheEntry] = [:]
    @ObservationIgnored private static let cacheTTL: TimeInterval = 1_800
    /// A confirmed miss is remembered briefly so a scroll never repeats the same lookup.
    @ObservationIgnored private static let negativePhotoTTL: TimeInterval = 300
    @ObservationIgnored private let network: any EnrichmentNetworkClient
    @ObservationIgnored private var task: Task<Void, Never>?

    private struct CacheEntry {
        let details: EnrichedPlaceDetails
        let timestamp: Date
    }

    struct PhotoCacheEntry {
        let photo: PlacePhoto?
        let timestamp: Date
    }

    private(set) var status: Status = .idle
    private(set) var details: EnrichedPlaceDetails?

    init(network: (any EnrichmentNetworkClient)? = nil) {
        if let network {
            self.network = network
        } else {
            let config = URLSessionConfiguration.default
            config.timeoutIntervalForRequest = 8
            config.timeoutIntervalForResource = 12
            config.httpAdditionalHeaders = ["User-Agent": "NovaMaps-iOS/1.5.1 (OpenStreetMap/Wikimedia client)"]
            self.network = URLSession(configuration: config)
        }
    }

    func enrich(selection: MapSelection, settings: MapSettings, isOffline: Bool) {
        cancel()
        guard PlaceEnrichmentPolicy.isAllowed(settings: settings, selection: selection), !isOffline,
              let identity = PlaceEnrichmentPolicy.exactOSMIdentity(selection) else {
            status = .idle
            details = nil
            return
        }

        // Exact OSM identity is the cache key. No name/coordinate fuzzy key can attach data from
        // a different business in the same building.
        let cacheKey = "osm:\(identity.kind):\(identity.id)|\(settings.lowDataMode)"
        if let cached = Self.sharedCache[cacheKey], Date().timeIntervalSince(cached.timestamp) < Self.cacheTTL {
            OpenDataRequestTracker.shared.recordCacheHit()
            details = cached.details
            status = .loaded
            return
        }

        status = .loading
        let lowData = settings.lowDataMode
        task = Task { [weak self] in
            guard let self else { return }
            do {
                let enriched = try await self.fetchEnrichedDetails(selection: selection, lowData: lowData)
                guard !Task.isCancelled else { return }
                if let enriched {
                    if Self.sharedCache.count > 48 { Self.sharedCache.removeAll() }
                    Self.sharedCache[cacheKey] = CacheEntry(details: enriched, timestamp: Date())
                    self.details = enriched
                    self.status = .loaded
                } else {
                    self.details = nil
                    self.status = .unavailable
                }
            } catch {
                guard !Task.isCancelled else { return }
                self.details = nil
                self.status = .unavailable
                Diagnostics.search.debug("Place enrichment unavailable: \(error.localizedDescription, privacy: .public)")
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
    }

    /// Resolves the authorized photos for a batch of verified OpenStreetMap objects.
    ///
    /// One narrow OpenStreetMap request covers the whole batch and only objects that link to an
    /// image cause a follow-up request. Every image comes from Wikimedia Commons, so its author
    /// and license are always known. The result is cached per identity, which lets a search row
    /// and the place detail share the same lookup.
    func resolvedPhotos(for identities: [OSMObjectIdentity]) async -> [String: PlacePhoto] {
        guard !identities.isEmpty else { return [:] }
        var resolved: [String: PlacePhoto] = [:]
        var missing: [OSMObjectIdentity] = []
        for identity in identities {
            if let entry = Self.photoCacheEntry(for: identity) {
                if let photo = entry.photo { resolved[identity.key] = photo }
                continue
            }
            missing.append(identity)
        }
        guard !missing.isEmpty else { return resolved }

        guard let tags = await fetchTags(for: missing) else { return resolved }
        for identity in missing {
            guard let objectTags = tags[identity.key] else {
                Self.storePhotoCache(nil, for: identity)
                continue
            }
            let photo = await resolvePhoto(from: objectTags)
            Self.storePhotoCache(photo, for: identity)
            if let photo { resolved[identity.key] = photo }
        }
        return resolved
    }

    private static func photoCacheEntry(for identity: OSMObjectIdentity) -> PhotoCacheEntry? {
        guard let entry = sharedPhotoCache[identity.key] else { return nil }
        let lifetime = entry.photo == nil ? negativePhotoTTL : cacheTTL
        guard Date().timeIntervalSince(entry.timestamp) < lifetime else { return nil }
        return entry
    }

    private static func storePhotoCache(_ photo: PlacePhoto?, for identity: OSMObjectIdentity) {
        if sharedPhotoCache.count > 96 { sharedPhotoCache.removeAll() }
        sharedPhotoCache[identity.key] = PhotoCacheEntry(photo: photo, timestamp: Date())
    }

    /// One narrow OpenStreetMap request for a batch of objects. Only the tags are returned.
    private func fetchTags(for identities: [OSMObjectIdentity]) async -> [String: [String: String]]? {
        // Polite on-demand pacing. The detail task is cancellable and the cache means
        // repeated visits never issue another request.
        let elapsed = Date().timeIntervalSince(Self.lastRequestAt)
        if elapsed < 1.0 {
            try? await Task.sleep(for: .milliseconds(Int((1.0 - elapsed) * 1_000)))
        }
        if Task.isCancelled { return nil }
        Self.lastRequestAt = Date()

        let clauses = identities.map { identity in
            identity.kind == "node" ? "node(\(identity.id));" : "\(identity.kind)(\(identity.id));"
        }.joined()
        let query = "[out:json][timeout:8];(\(clauses));out tags;"
        guard let url = URL(string: "https://overpass-api.de/api/interpreter") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = "data=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query)".data(using: .utf8)

        OpenDataRequestTracker.shared.recordRequest(for: .openStreetMap)
        guard let (data, response) = try? await network.data(for: request),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let decoded = try? JSONDecoder().decode(OverpassResponse.self, from: data) else { return nil }
        var result: [String: [String: String]] = [:]
        for element in decoded.elements {
            guard let tags = element.tags else { continue }
            result["\(element.type.lowercased()):\(element.id)"] = tags
        }
        return result
    }

    /// Resolves one authorized image from the object's own links.
    private func resolvePhoto(from tags: [String: String]) async -> PlacePhoto? {
        if let commonsTag = tags["wikimedia_commons"],
           commonsTag.lowercased().hasPrefix("file:"),
           let photo = await fetchWikimediaPhoto(fileTitle: commonsTag) {
            return photo
        }
        let wikidataID = tags["wikidata"]?
            .split(separator: ";")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { candidate in
                candidate.hasPrefix("Q") && candidate.count > 1 && candidate.dropFirst().allSatisfy(\.isNumber)
            }
        guard let wikidataID else { return nil }
        let language = Locale.current.language.languageCode?.identifier.lowercased() == "cs" ? "cs" : "en"
        guard let entity = await fetchWikidataEntity(id: wikidataID, preferredLang: language),
              let fileName = entity.imageFile else { return nil }
        return await fetchWikimediaPhoto(fileTitle: fileName)
    }

    private func fetchEnrichedDetails(selection: MapSelection, lowData: Bool) async throws -> EnrichedPlaceDetails? {
        guard let candidate = try await fetchMatchedOSMElement(for: selection) else { return nil }
        let tags = candidate.tags
        var attributions: [PlaceAttribution] = [
            PlaceAttribution(provider: .openStreetMap, detail: "© OpenStreetMap contributors")
        ]

        var openingCalendar = Calendar(identifier: .gregorian)
        openingCalendar.locale = Locale.current
        if let zoneID = GlobalRegionEngine.profile(at: selection.point).timeZoneIdentifier,
           let zone = TimeZone(identifier: zoneID) {
            openingCalendar.timeZone = zone
        }
        let openingHours = tags["opening_hours"].flatMap {
            OpeningHoursParser.parse($0, calendar: openingCalendar)
        }
        let phone = tags["phone"] ?? tags["contact:phone"]
        let rawWebsite = tags["website"] ?? tags["contact:website"]
        let website = rawWebsite.flatMap { Self.sanitizedWebURL($0) }
        let amenities = Self.extractAmenities(from: tags)

        var description = tags["description:cs"] ?? tags["description"]
        var descriptionSource: String? = description != nil ? "OpenStreetMap" : nil
        var photos: [PlacePhoto] = []

        if !lowData {
            if let wikiSummary = await fetchWikipediaSummary(wikipediaTag: tags["wikipedia"], wikidataID: tags["wikidata"]) {
                if description == nil, let extract = wikiSummary.extract, !extract.isEmpty {
                    description = extract
                    descriptionSource = "Wikipedia / Wikidata"
                    attributions.append(PlaceAttribution(provider: .wikidata, detail: "Wikipedia / Wikidata"))
                }
                if let imageFile = wikiSummary.imageFile,
                   let photo = await fetchWikimediaPhoto(fileTitle: imageFile) {
                    photos.append(photo)
                    attributions.append(PlaceAttribution(provider: .wikimedia, detail: "Wikimedia Commons"))
                    // The search row may reuse the image without a second lookup.
                    if let identity = PlaceEnrichmentPolicy.exactOSMIdentity(selection) {
                        Self.storePhotoCache(photo, for: OSMObjectIdentity(kind: identity.kind, id: identity.id))
                    }
                }
            }
            if photos.isEmpty, let commonsTag = tags["wikimedia_commons"],
               commonsTag.lowercased().hasPrefix("file:"),
               let photo = await fetchWikimediaPhoto(fileTitle: commonsTag) {
                photos.append(photo)
                attributions.append(PlaceAttribution(provider: .wikimedia, detail: "Wikimedia Commons"))
            }
        }

        let hasUsefulInfo = openingHours != nil || phone != nil || website != nil ||
            description != nil || !amenities.isEmpty || !photos.isEmpty
        guard hasUsefulInfo else { return nil }

        return EnrichedPlaceDetails(
            osmID: candidate.osmID,
            openingHours: openingHours,
            phone: phone,
            website: website,
            description: description,
            descriptionSource: descriptionSource,
            amenities: amenities,
            photos: photos,
            attributions: Array(Set(attributions)),
            fetchedAt: Date()
        )
    }

    private struct OSMCandidate {
        let osmID: String
        let name: String
        let point: GeoPoint
        let tags: [String: String]
    }

    private struct OverpassResponse: Decodable {
        struct Element: Decodable {
            struct Center: Decodable { let lat: Double; let lon: Double }
            let type: String
            let id: Int64
            let lat: Double?
            let lon: Double?
            let center: Center?
            let tags: [String: String]?
        }
        let elements: [Element]
    }

    @ObservationIgnored private static var lastRequestAt = Date.distantPast

    private func fetchMatchedOSMElement(for selection: MapSelection) async throws -> OSMCandidate? {
        guard let identity = PlaceEnrichmentPolicy.exactOSMIdentity(selection) else { return nil }
        // Polite on-demand pacing. The detail task is cancellable, and the 30-minute cache means
        // repeated visits never issue another request.
        let elapsed = Date().timeIntervalSince(Self.lastRequestAt)
        if elapsed < 1.0 {
            try await Task.sleep(for: .milliseconds(Int((1.0 - elapsed) * 1_000)))
        }
        try Task.checkCancellation()
        Self.lastRequestAt = Date()

        let selectionClause = identity.kind == "node"
            ? "node(\(identity.id));out body;"
            : "\(identity.kind)(\(identity.id));out center tags;"
        let query = "[out:json][timeout:8];\(selectionClause)"
        guard let url = URL(string: "https://overpass-api.de/api/interpreter") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = "data=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query)".data(using: .utf8)

        OpenDataRequestTracker.shared.recordRequest(for: .openStreetMap)
        let (data, response) = try await network.data(for: request)
        guard !Task.isCancelled,
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }

        let decoded = try JSONDecoder().decode(OverpassResponse.self, from: data)
        guard let element = decoded.elements.first,
              element.type.lowercased() == identity.kind,
              element.id == identity.id,
              let tags = element.tags else { return nil }
        let lat = element.lat ?? element.center?.lat
        let lon = element.lon ?? element.center?.lon
        guard let lat, let lon, let point = GeoPoint(latitude: lat, longitude: lon) else { return nil }
        let prefix = element.type.prefix(1).uppercased()
        return OSMCandidate(osmID: "\(prefix)\(element.id)",
                            name: tags["name"] ?? selection.title,
                            point: point,
                            tags: tags)
    }

    private struct WikiSummaryResult {
        let extract: String?
        let imageFile: String?
    }

    private func fetchWikipediaSummary(wikipediaTag: String?, wikidataID: String?) async -> WikiSummaryResult? {
        var lang = Locale.current.language.languageCode?.identifier.lowercased() == "cs" ? "cs" : "en"
        var pageTitle: String?

        if let wikipediaTag, wikipediaTag.contains(":") {
            let parts = wikipediaTag.split(separator: ":", maxSplits: 1).map(String.init)
            if parts.count == 2 {
                lang = parts[0].lowercased()
                pageTitle = parts[1]
            }
        }

        var wikidataImageFile: String?
        if let wikidataID, wikidataID.hasPrefix("Q") {
            if let entityInfo = await fetchWikidataEntity(id: wikidataID, preferredLang: lang) {
                wikidataImageFile = entityInfo.imageFile
                if pageTitle == nil, let siteLang = entityInfo.wikiLang, let siteTitle = entityInfo.wikiTitle {
                    lang = siteLang
                    pageTitle = siteTitle
                }
            }
        }

        var extract: String?
        if let pageTitle,
           let encoded = pageTitle.replacingOccurrences(of: " ", with: "_").addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
           let url = URL(string: "https://\(lang).wikipedia.org/api/rest_v1/page/summary/\(encoded)") {
            OpenDataRequestTracker.shared.recordRequest(for: .wikidata)
            if let (data, response) = try? await network.data(from: url),
               let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let text = json["extract"] as? String {
                extract = String(text.prefix(260))
            }
        }

        if extract == nil && wikidataImageFile == nil { return nil }
        return WikiSummaryResult(extract: extract, imageFile: wikidataImageFile)
    }

    private struct WikidataEntityInfo {
        let imageFile: String?
        let wikiLang: String?
        let wikiTitle: String?
    }

    private func fetchWikidataEntity(id: String, preferredLang: String) async -> WikidataEntityInfo? {
        guard let url = URL(string: "https://www.wikidata.org/wiki/Special:EntityData/\(id).json") else { return nil }
        OpenDataRequestTracker.shared.recordRequest(for: .wikidata)
        guard let (data, response) = try? await network.data(from: url),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entities = root["entities"] as? [String: Any],
              let entity = entities[id] as? [String: Any] else { return nil }

        var imageFile: String?
        if let claims = entity["claims"] as? [String: Any],
           let p18 = claims["P18"] as? [[String: Any]],
           let mainsnak = p18.first?["mainsnak"] as? [String: Any],
           let datavalue = mainsnak["datavalue"] as? [String: Any],
           let fileName = datavalue["value"] as? String {
            imageFile = "File:\(fileName)"
        }

        var wikiLang: String?
        var wikiTitle: String?
        if let sitelinks = entity["sitelinks"] as? [String: Any] {
            if let preferred = sitelinks["\(preferredLang)wiki"] as? [String: Any],
               let title = preferred["title"] as? String {
                wikiLang = preferredLang
                wikiTitle = title
            } else if let english = sitelinks["enwiki"] as? [String: Any],
                      let title = english["title"] as? String {
                wikiLang = "en"
                wikiTitle = title
            }
        }

        return WikidataEntityInfo(imageFile: imageFile, wikiLang: wikiLang, wikiTitle: wikiTitle)
    }

    private func fetchWikimediaPhoto(fileTitle: String) async -> PlacePhoto? {
        let normalizedTitle = fileTitle.hasPrefix("File:") ? fileTitle : "File:\(fileTitle)"
        guard var components = URLComponents(string: "https://commons.wikimedia.org/w/api.php") else { return nil }
        components.queryItems = [
            URLQueryItem(name: "action", value: "query"),
            URLQueryItem(name: "titles", value: normalizedTitle),
            URLQueryItem(name: "prop", value: "imageinfo"),
            URLQueryItem(name: "iiprop", value: "url|extmetadata"),
            URLQueryItem(name: "iiurlwidth", value: "960"),
            URLQueryItem(name: "format", value: "json")
        ]
        guard let url = components.url else { return nil }

        OpenDataRequestTracker.shared.recordRequest(for: .wikimedia)
        guard let (data, response) = try? await network.data(from: url),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let query = root["query"] as? [String: Any],
              let pages = query["pages"] as? [String: Any],
              let page = pages.values.first as? [String: Any],
              let imageinfo = page["imageinfo"] as? [[String: Any]],
              let info = imageinfo.first,
              let fullString = info["url"] as? String,
              let fullURL = URL(string: fullString) else { return nil }

        let thumbURL = (info["thumburl"] as? String).flatMap(URL.init(string:)) ?? fullURL
        let sourceURL = (info["descriptionurl"] as? String).flatMap(URL.init(string:))
        let meta = info["extmetadata"] as? [String: Any]
        let rawAuthor = ((meta?["Artist"] as? [String: Any])?["value"] as? String) ?? "Wikimedia Commons"
        let rawLicense = ((meta?["LicenseShortName"] as? [String: Any])?["value"] as? String) ?? "CC"

        return PlacePhoto(
            id: normalizedTitle,
            thumbnailURL: thumbURL,
            fullURL: fullURL,
            author: Self.stripHTML(rawAuthor),
            license: Self.stripHTML(rawLicense),
            sourceURL: sourceURL
        )
    }

    private static func extractAmenities(from tags: [String: String]) -> [PlaceAmenity] {
        var result: [PlaceAmenity] = []
        if let cuisine = tags["cuisine"], !cuisine.isEmpty {
            let formatted = cuisine.replacingOccurrences(of: ";", with: ", ").replacingOccurrences(of: "_", with: " ").capitalized
            result.append(PlaceAmenity(id: "cuisine", icon: "fork.knife", labelKey: "Cuisine", valueText: formatted))
        }
        if let wheelchair = tags["wheelchair"]?.lowercased() {
            switch wheelchair {
            case "yes":
                result.append(PlaceAmenity(id: "wheelchair", icon: "figure.roll", labelKey: "Wheelchair accessible", valueText: nil))
            case "limited":
                result.append(PlaceAmenity(id: "wheelchair-limited", icon: "figure.roll", labelKey: "Wheelchair accessible", valueText: String(localized: "Limited")))
            default:
                break
            }
        }
        if let wifi = tags["internet_access"], ["wlan", "yes", "wifi", "terminal"].contains(wifi.lowercased()) {
            let free = tags["internet_access:fee"]?.lowercased() == "no"
            result.append(PlaceAmenity(id: "wifi", icon: "wifi", labelKey: "Wi-Fi", valueText: free ? String(localized: "Free") : nil))
        }
        if tags["outdoor_seating"] == "yes" {
            result.append(PlaceAmenity(id: "outdoor", icon: "sun.max.fill", labelKey: "Outdoor seating", valueText: nil))
        }
        if tags["takeaway"] == "yes" {
            result.append(PlaceAmenity(id: "takeaway", icon: "takeoutbag.and.cup.and.straw.fill", labelKey: "Takeaway", valueText: nil))
        }
        if tags["air_conditioning"] == "yes" {
            result.append(PlaceAmenity(id: "air-conditioning", icon: "wind", labelKey: "Air conditioning", valueText: nil))
        }
        if ["yes", "designated"].contains(tags["dog"]?.lowercased() ?? "") {
            result.append(PlaceAmenity(id: "dogs", icon: "pawprint.fill", labelKey: "Dogs welcome", valueText: nil))
        }
        if tags["toilets"] == "yes" {
            result.append(PlaceAmenity(id: "toilets", icon: "person.2.fill", labelKey: "Toilets", valueText: nil))
        }
        if tags["toilets:wheelchair"] == "yes" {
            result.append(PlaceAmenity(id: "toilets-wheelchair", icon: "figure.roll", labelKey: "Accessible toilets", valueText: nil))
        }
        if let parking = tags["parking"], ["yes", "surface", "underground", "multi-storey", "garage"].contains(parking.lowercased()) {
            let fee = tags["parking:fee"]?.lowercased()
            let value: String? = fee == "yes" ? String(localized: "Paid") : (fee == "no" ? String(localized: "Free") : nil)
            result.append(PlaceAmenity(id: "parking", icon: "parkingsign", labelKey: "Parking", valueText: value))
        }
        let cash = tags["payment:cash"]?.lowercased()
        let cards = tags["payment:cards"]?.lowercased() ?? tags["payment:credit_cards"]?.lowercased()
        if cash == "yes" || cards == "yes" {
            var methods: [String] = []
            if cards == "yes" { methods.append(String(localized: "Cards")) }
            if cash == "yes" { methods.append(String(localized: "Cash")) }
            result.append(PlaceAmenity(id: "payment", icon: "creditcard.fill", labelKey: "Payment", valueText: methods.joined(separator: ", ")))
        }
        if tags["smoking"] == "no" {
            result.append(PlaceAmenity(id: "no-smoking", icon: "nosign", labelKey: "Non-smoking", valueText: nil))
        }
        if let brand = tags["brand"]?.trimmingCharacters(in: .whitespacesAndNewlines), !brand.isEmpty {
            result.append(PlaceAmenity(id: "brand", icon: "tag.fill", labelKey: "Brand", valueText: brand))
        }
        if let operatorName = tags["operator"]?.trimmingCharacters(in: .whitespacesAndNewlines), !operatorName.isEmpty {
            result.append(PlaceAmenity(id: "operator", icon: "building.2.fill", labelKey: "Operator", valueText: operatorName))
        }
        if let email = tags["email"] ?? tags["contact:email"], !email.isEmpty, email.contains("@") {
            result.append(PlaceAmenity(id: "email", icon: "envelope.fill", labelKey: "Email", valueText: email))
        }
        return result
    }

    private static func sanitizedWebURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let candidate = trimmed.contains("://") ? trimmed : "https://\(trimmed)"
        guard let url = URL(string: candidate),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme) else { return nil }
        return url
    }

    private static func stripHTML(_ html: String) -> String {
        html.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
