import Foundation
import Observation

/// The parking filter the result list offers.
enum ParkingFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case free
    case paid
    case garages
    case parkAndRide

    var id: String { rawValue }

    var titleKey: String {
        switch self {
        case .all: "All"
        case .free: "Free"
        case .paid: "Paid"
        case .garages: "Parking garages"
        case .parkAndRide: "Park and ride"
        }
    }
}

/// Resolves the verified parking fee information for the visible result window.
///
/// The lookup uses one narrow OpenStreetMap request for the whole window instead of one
/// request per row, and it has its own request budget that is separate from the photo and the
/// place detail enrichment. A place without an exact OpenStreetMap identity never receives a
/// fee, because a position or a category never proves a price.
@MainActor @Observable
final class ParkingFeeService {
    private(set) var summaries: [UUID: ParkingFeeSummary] = [:]
    /// The public parking kind per result, derived from the OpenStreetMap key and value.
    private(set) var profiles: [UUID: ParkingProfile] = [:]

    @ObservationIgnored private static var sharedCache: [String: CacheEntry] = [:]
    @ObservationIgnored private static let cacheTTL: TimeInterval = 1_800
    @ObservationIgnored private static let maximumWindowSize = 12
    @ObservationIgnored private static let sessionRequestBudget = 12
    @ObservationIgnored private static let negativeTTL: TimeInterval = 300

    @ObservationIgnored private let session: URLSession
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private var issuedRequests = 0
    @ObservationIgnored private var windowToken = UUID()

    struct CacheEntry {
        let summary: ParkingFeeSummary
        let timestamp: Date
    }

    init(session: URLSession? = nil, now: @escaping @Sendable () -> Date = { Date() }) {
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 8
            configuration.timeoutIntervalForResource = 12
            configuration.httpAdditionalHeaders = ["User-Agent": "NovaMaps-iOS/3.0 (OpenStreetMap parking client)"]
            self.session = URLSession(configuration: configuration)
        }
        self.now = now
    }

    /// The number of network lookups this service issued in the current session.
    var issuedRequestCount: Int { issuedRequests }

    /// The shared instance used by the result list.
    static let shared = ParkingFeeService()

    /// The verified fee summary of a result, when one was resolved.
    func summary(for id: UUID) -> ParkingFeeSummary? {
        summaries[id]
    }

    /// The public parking kind of a result.
    func profile(for id: UUID) -> ParkingProfile? {
        profiles[id]
    }

    /// Resolves the fee information for a bounded window of visible results.
    func prepareWindow(_ results: [PlaceResult]) async {
        let window = Array(results.prefix(Self.maximumWindowSize))
        guard !window.isEmpty else { return }
        // The parking enrichment only runs for a parking result batch.
        guard window.contains(where: { $0.category == .parking }) else { return }
        let token = UUID()
        windowToken = token

        var identities: [OSMObjectIdentity] = []
        var identityByResult: [UUID: OSMObjectIdentity] = [:]
        for result in window {
            profiles[result.id] = ParkingProfile(osmKey: result.osmKey, osmValue: result.osmValue)
            guard summaries[result.id] == nil else { continue }
            guard let identity = PlaceEnrichmentPolicy.exactOSMIdentity(for: result) else { continue }
            let object = OSMObjectIdentity(kind: identity.kind, id: identity.id)
            identities.append(object)
            identityByResult[result.id] = object
        }
        guard !identities.isEmpty else { return }
        guard issuedRequests < Self.sessionRequestBudget else { return }

        issuedRequests += 1
        let tags = await fetchTags(for: identities)
        guard windowToken == token else { return }
        guard let tags else { return }
        for (resultID, identity) in identityByResult {
            guard let objectTags = tags[identity.key] else { continue }
            let summary = ParkingFeeParser.summary(from: objectTags)
            summaries[resultID] = summary
            if Self.sharedCache.count > 96 { Self.sharedCache.removeAll() }
            Self.sharedCache[identity.key] = CacheEntry(summary: summary, timestamp: now())
        }
    }

    /// Drops every pending window so a new query never mixes with an older one.
    func reset() {
        windowToken = UUID()
        summaries.removeAll()
        profiles.removeAll()
    }

    /// One narrow OpenStreetMap request for a batch of objects. Only the tags are returned.
    private func fetchTags(for identities: [OSMObjectIdentity]) async -> [String: [String: String]]? {
        let clauses = identities.map { identity in
            identity.kind == "node" ? "node(\(identity.id));" : "\(identity.kind)(\(identity.id));"
        }.joined()
        let query = "[out:json][timeout:8];(\(clauses));out tags;"
        guard let url = URL(string: "https://overpass-api.de/api/interpreter") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=utf-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = "data=\(query.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? query)".data(using: .utf8)

        let (data, response) = try? await session.data(for: request)
        guard let data,
              let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else { return nil }
        guard let decoded = try? JSONDecoder().decode(OverpassTagsResponse.self, from: data) else { return nil }
        var result: [String: [String: String]] = [:]
        for element in decoded.elements {
            guard let tags = element.tags else { continue }
            result["\(element.type.lowercased()):\(element.id)"] = tags
        }
        return result
    }

    struct OverpassTagsResponse: Decodable {
        struct Element: Decodable {
            let type: String
            let id: Int64
            let tags: [String: String]?
        }
        let elements: [Element]
    }
}
