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

/// V6.1 temporary safety gate for F-004 (false cross-business matching) and F-005 (automatic unconsented requests).
/// Full entity matcher reconstruction and explicit opt-in enrichment are deferred to V6.4.
enum PlaceEnrichmentPolicy {
    static let isTemporarilySuspended = true

    @MainActor
    static func isAllowed(settings: MapSettings) -> Bool {
        !isTemporarilySuspended && settings.externalPlaceEnrichmentEnabled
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
    @ObservationIgnored private static let cacheTTL: TimeInterval = 1_800
    @ObservationIgnored private let network: any EnrichmentNetworkClient
    @ObservationIgnored private var task: Task<Void, Never>?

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
        guard PlaceEnrichmentPolicy.isAllowed(settings: settings), !isOffline else {
            status = .idle
            details = nil
            return
        }
        let title = selection.title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty, title != String(localized: "Dropped pin") else {
            status = .idle
            details = nil
            return
        }

        let cacheKey = "\(title.lowercased())|\((selection.point.latitude * 10_000).rounded())|\((selection.point.longitude * 10_000).rounded())|\(settings.lowDataMode)"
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

    private func fetchEnrichedDetails(selection: MapSelection, lowData: Bool) async throws -> EnrichedPlaceDetails? {
        guard let candidate = try await fetchMatchedOSMElement(for: selection) else { return nil }
        let tags = candidate.tags
        var attributions: [PlaceAttribution] = [
            PlaceAttribution(provider: .openStreetMap, detail: "© OpenStreetMap contributors")
        ]

        let openingHours = tags["opening_hours"].flatMap { OpeningHoursParser.parse($0) }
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

    private func fetchMatchedOSMElement(for selection: MapSelection) async throws -> OSMCandidate? {
        let lat = selection.point.latitude
        let lon = selection.point.longitude
        let query = "[out:json][timeout:8];(node(around:55,\(lat),\(lon))[\"name\"];way(around:55,\(lat),\(lon))[\"name\"];);out center tags 12;"
        guard let url = URL(string: "https://overpass-api.de/api/interpreter") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = "data=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query)".data(using: .utf8)

        OpenDataRequestTracker.shared.recordRequest(for: .openStreetMap)
        let (data, response) = try await network.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { return nil }

        let decoded = try JSONDecoder().decode(OverpassResponse.self, from: data)
        let targetOSMID = selection.externalID?.provider == .photonOSM ? selection.externalID?.rawValue : nil

        let candidates: [OSMCandidate] = decoded.elements.compactMap { el in
            guard let tags = el.tags, let name = tags["name"] else { return nil }
            let cLat = el.lat ?? el.center?.lat
            let cLon = el.lon ?? el.center?.lon
            guard let cLat, let cLon, let point = GeoPoint(latitude: cLat, longitude: cLon) else { return nil }
            let prefix = el.type.prefix(1).uppercased()
            return OSMCandidate(osmID: "\(prefix)\(el.id)", name: name, point: point, tags: tags)
        }

        let matched = candidates.filter { candidate in
            let exactOSM = targetOSMID != nil && candidate.osmID == targetOSMID
            return PlaceEntityMatcher.isMatch(
                targetName: selection.title,
                targetPoint: selection.point,
                candidateName: candidate.name,
                candidatePoint: candidate.point,
                exactOSMIDMatch: exactOSM
            )
        }

        return matched.min { lhs, rhs in
            lhs.point.distance(to: selection.point) < rhs.point.distance(to: selection.point)
        }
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
        if tags["wheelchair"] == "yes" {
            result.append(PlaceAmenity(id: "wheelchair", icon: "figure.roll", labelKey: "Wheelchair accessible", valueText: nil))
        }
        if let wifi = tags["internet_access"], ["wlan", "yes", "wifi"].contains(wifi.lowercased()) {
            result.append(PlaceAmenity(id: "wifi", icon: "wifi", labelKey: "Wi-Fi", valueText: nil))
        }
        if tags["outdoor_seating"] == "yes" {
            result.append(PlaceAmenity(id: "outdoor", icon: "sun.max.fill", labelKey: "Outdoor seating", valueText: nil))
        }
        if tags["takeaway"] == "yes" {
            result.append(PlaceAmenity(id: "takeaway", icon: "takeoutbag.and.cup.and.straw.fill", labelKey: "Takeaway", valueText: nil))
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
