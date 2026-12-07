import Foundation
import Observation

/// One observed price of one fuel kind at one physical station.
///
/// A price is only ever an observation of one source. There is no station average and no
/// inferred price: a kind that the source did not publish stays unknown.
struct FuelPrice: Equatable, Sendable {
    /// The fuel kinds the sources actually publish. Each kind keeps its own identity, so
    /// E10, SP95, SP98, diesel, E85 and LPG are never merged into one value.
    enum Kind: String, CaseIterable, Hashable, Sendable {
        case e10
        case sp95
        case sp98
        case gazole
        case e85
        case gplc

        /// The name exactly as the source publishes it. The legacy name stays visible so the
        /// original kind is never hidden behind a translation.
        var sourceName: String {
            switch self {
            case .e10: "E10"
            case .sp95: "SP95"
            case .sp98: "SP98"
            case .gazole: "Gazole"
            case .e85: "E85"
            case .gplc: "GPLc"
            }
        }
    }

    /// The unit the source published the price in.
    enum Unit: String, Equatable, Sendable {
        case litre
        case gallon
    }

    let kind: Kind
    /// The original source name of the kind.
    let sourceName: String
    let price: Decimal
    let currency: String
    let unit: Unit
    /// A source condition, for example a definitive or a temporary outage.
    let condition: String?
    /// The time the source published the price.
    let reportedAt: Date
    /// The time the app fetched the price.
    let fetchedAt: Date
    /// The time after which the price must not be presented as current.
    let expiresAt: Date

    var isExpired: Bool { expiresAt <= Date() }
}

/// The source behind an observed price.
struct FuelPriceAttribution: Equatable, Sendable {
    let providerName: String
    let datasetURL: URL
    let license: String
}

/// One physical station with the prices observed for it.
struct FuelPriceStation: Equatable, Sendable {
    let sourceID: String
    let stationID: String
    let address: String?
    let postalCode: String?
    let city: String?
    let coordinate: GeoPoint
    /// The observed prices per fuel kind. A sold out or unpublished kind is simply absent.
    let prices: [FuelPrice.Kind: FuelPrice]
    let attribution: FuelPriceAttribution
    let fetchedAt: Date

    func price(for kind: FuelPrice.Kind) -> FuelPrice? { prices[kind] }

    /// The newest publication time across all observed kinds.
    var newestReportedAt: Date? {
        prices.values.map(\.reportedAt).max()
    }
}

/// The state of the fuel price information for one place.
enum FuelPriceAvailability: Equatable, Sendable {
    /// No authorised source covers this place.
    case outOfCoverage
    /// A lookup is running.
    case loading
    /// At least one confirmed price is available.
    case available
    /// The station is known but no price could be confirmed.
    case unknown
    /// The newest observation is older than the freshness window.
    case stale
    /// The source could not be reached.
    case unavailable

    var isUsable: Bool { self == .available || self == .stale }
}

/// The region a fuel price source covers.
struct FuelPriceCoverage: Equatable, Sendable {
    let countryCode: String
    let displayName: String
    let attribution: FuelPriceAttribution
}

/// A regional fuel price source.
protocol FuelPriceProviding: Sendable {
    /// The region this source covers. An empty coverage means the source covers nothing.
    var coverage: FuelPriceCoverage? { get }
    /// The stations this source observed around a coordinate.
    func stations(near coordinate: GeoPoint, radiusMeters: Int) async throws -> [FuelPriceStation]
}

/// Parsing helpers shared by the regional adapters.
enum FuelPriceParser {
    /// Parses a price a source may publish with a locale decimal comma or a locale decimal point.
    ///
    /// A zero, a negative or an implausible value is rejected instead of being shown.
    static func decimal(from raw: String?) -> Decimal? {
        guard let raw else { return nil }
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        text = text.replacingOccurrences(of: "Â ", with: "")
        text = text.replacingOccurrences(of: " ", with: "")
        guard !text.isEmpty else { return nil }
        if text.contains(",") {
            // A comma is the decimal separator. Dots are thousand separators in that locale.
            text = text.replacingOccurrences(of: ".", with: "")
            text = text.replacingOccurrences(of: ",", with: ".")
        }
        guard let value = Decimal(string: text, locale: Locale(identifier: "en_US_POSIX")), value > 0 else { return nil }
        // A fuel price outside this range is a data error, not a real price.
        guard value <= 100 else { return nil }
        return value
    }

    /// Parses the publication timestamp a source publishes.
    static func date(from raw: String?) -> Date? {
        guard let raw else { return nil }
        var text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }
        // The source publishes a "+00:00" offset.
        if text.hasSuffix("+00:00") {
            text = String(text.dropLast(6)) + "Z"
        }
        let internet = ISO8601DateFormatter()
        internet.formatOptions = [.withInternetDateTime]
        if let date = internet.date(from: text) { return date }
        let fallback = DateFormatter()
        fallback.locale = Locale(identifier: "en_US_POSIX")
        fallback.timeZone = TimeZone(secondsFromGMT: 0)
        fallback.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return fallback.date(from: text)
    }

    /// Normalizes an address so two spellings of the same street can be compared.
    static func normalizeAddress(_ raw: String?) -> String {
        guard let raw else { return "" }
        return raw
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
            .joined(separator: " ")
    }
}

/// The place a fuel price observation is matched against.
struct FuelPriceMatchTarget: Equatable, Sendable {
    let coordinate: GeoPoint
    let address: String?
    let name: String?
}

/// Matches an observed station to a searched place.
///
/// The rules are the same for every regional source: a match needs a close position, several
/// equally close candidates are separated by the address, and an ambiguous match leaves the
/// price unknown. Two neighbouring branches of the same brand are never joined by name alone.
enum FuelPriceMatcher {
    static let maximumMatchDistance: Double = 250

    static func match(stations: [FuelPriceStation], to target: FuelPriceMatchTarget) -> FuelPriceStation? {
        let close = stations.filter { $0.coordinate.distance(to: target.coordinate) <= maximumMatchDistance }
        guard !close.isEmpty else { return nil }
        if close.count == 1 { return close[0] }
        let normalizedTarget = FuelPriceParser.normalizeAddress(target.address)
        if !normalizedTarget.isEmpty {
            let byAddress = close.filter {
                FuelPriceParser.normalizeAddress($0.address) == normalizedTarget
            }
            if byAddress.count == 1 { return byAddress[0] }
            if byAddress.count > 1 { return nil }
        }
        // Several equally close candidates without a separating address stay unknown.
        return nil
    }
}

/// The French government fuel price feed.
///
/// The source is the official open dataset published under the Open Licence. The adapter asks
/// only for a small area around one place and never downloads a nationwide snapshot into the
/// app. The user's own location is never sent.
struct FrenchFuelPriceProvider: FuelPriceProviding {
    static let dataset = "prix-des-carburants-en-france-flux-instantane-v2"
    static let recordsEndpoint = "https://data.economie.gouv.fr/api/explore/v2.1/catalog/datasets/\(dataset)/records"
    static let datasetURL = URL(string: "https://www.data.gouv.fr/datasets/prix-des-carburants-en-france-flux-instantane-v2-amelioree")!
    static let license = "Licence Ouverte"
    static let providerName = "French government fuel price feed"

    let coverage: FuelPriceCoverage? = FuelPriceCoverage(
        countryCode: "FR",
        displayName: "France",
        attribution: FuelPriceAttribution(
            providerName: FrenchFuelPriceProvider.providerName,
            datasetURL: FrenchFuelPriceProvider.datasetURL,
            license: FrenchFuelPriceProvider.license
        )
    )

    /// A source record. The prices are decoded leniently because a source may publish a
    /// number or a numeric string.
    struct Record: Decodable {
        struct Geometry: Decodable {
            let lat: Double
            let lon: Double
        }
        struct LenientDecimal: Decodable {
            let value: Decimal?

            init(from decoder: Decoder) throws {
                let container = try decoder.singleValueContainer()
                if let number = try? container.decode(Decimal.self) {
                    value = number
                } else if let text = try? container.decode(String.self) {
                    value = FuelPriceParser.decimal(from: text)
                } else {
                    value = nil
                }
            }
        }

        let id: Int64?
        let adresse: String?
        let cp: String?
        let ville: String?
        let geom: Geometry?
        let e10_prix: LenientDecimal?
        let e10_maj: String?
        let e10_rupture_type: String?
        let sp95_prix: LenientDecimal?
        let sp95_maj: String?
        let sp95_rupture_type: String?
        let sp98_prix: LenientDecimal?
        let sp98_maj: String?
        let sp98_rupture_type: String?
        let gazole_prix: LenientDecimal?
        let gazole_maj: String?
        let gazole_rupture_type: String?
        let e85_prix: LenientDecimal?
        let e85_maj: String?
        let e85_rupture_type: String?
        let gplc_prix: LenientDecimal?
        let gplc_maj: String?
        let gplc_rupture_type: String?
    }

    struct Response: Decodable {
        let total_count: Int?
        let results: [Record]
    }

    private let session: URLSession
    private let now: @Sendable () -> Date
    /// The window in which an observation still counts as current.
    let freshness: TimeInterval

    init(session: URLSession? = nil, now: @escaping @Sendable () -> Date = { Date() }, freshness: TimeInterval = 24 * 3_600) {
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 8
            configuration.timeoutIntervalForResource = 12
            configuration.httpAdditionalHeaders = ["User-Agent": "NovaMaps-iOS/3.0 (fuel price client)"]
            self.session = URLSession(configuration: configuration)
        }
        self.now = now
        self.freshness = freshness
    }

    func stations(near coordinate: GeoPoint, radiusMeters: Int) async throws -> [FuelPriceStation] {
        let radiusKilometers = max(1, min(10, Int((Double(radiusMeters) / 1_000).rounded(.up))))
        guard let url = requestURL(coordinate: coordinate, radiusKilometers: radiusKilometers) else {
            return []
        }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let decoded = try JSONDecoder().decode(Response.self, from: data)
        let fetchedAt = now()
        return decoded.results.compactMap { station(from: $0, fetchedAt: fetchedAt) }
    }

    /// Builds the documented Records API request. The coordinate is the place that is looked
    /// up, never the device location.
    func requestURL(coordinate: GeoPoint, radiusKilometers: Int) -> URL? {
        var components = URLComponents(string: Self.recordsEndpoint)
        let point = "POINT(\(Self.format(coordinate.longitude)) \(Self.format(coordinate.latitude)))"
        components?.queryItems = [
            URLQueryItem(name: "where", value: "within_distance(geom, geom'\(point)', \(radiusKilometers) km)"),
            URLQueryItem(name: "limit", value: "40")
        ]
        return components?.url
    }

    /// Converts one source record into a station with its observed prices.
    func station(from record: Record, fetchedAt: Date) -> FuelPriceStation? {
        // The normalised geometry is the only reliable position. The raw latitude and
        // longitude fields use a different representation.
        guard let geometry = record.geom,
              let coordinate = GeoPoint(latitude: geometry.lat, longitude: geometry.lon) else { return nil }
        var prices: [FuelPrice.Kind: FuelPrice] = [:]
        for kind in FuelPrice.Kind.allCases {
            let raw = rawPrice(for: kind, in: record)
            let timestamp = rawTimestamp(for: kind, in: record)
            guard let price = raw, price > 0 else { continue }
            let reportedAt = timestamp ?? fetchedAt
            let condition = ruptureType(for: kind, in: record)
            prices[kind] = FuelPrice(
                kind: kind,
                sourceName: kind.sourceName,
                price: price,
                currency: "EUR",
                unit: .litre,
                condition: condition,
                reportedAt: reportedAt,
                fetchedAt: fetchedAt,
                expiresAt: reportedAt.addingTimeInterval(freshness)
            )
        }
        let stationID = record.id.map(String.init) ?? "\(record.cp ?? "")-\(Self.format(coordinate.latitude))-\(Self.format(coordinate.longitude))"
        return FuelPriceStation(
            sourceID: "od-gouv-fr",
            stationID: stationID,
            address: record.adresse,
            postalCode: record.cp,
            city: record.ville,
            coordinate: coordinate,
            prices: prices,
            attribution: coverage?.attribution ?? FuelPriceAttribution(
                providerName: Self.providerName,
                datasetURL: Self.datasetURL,
                license: Self.license
            ),
            fetchedAt: fetchedAt
        )
    }

    /// Matches one observed station to a searched place.
    ///
    /// A match needs a close position. When several candidates are equally close, the address
    /// has to separate them. Two neighbouring branches of the same brand are never joined by
    /// name alone, and an ambiguous match leaves the price unknown.
    static func match(stations: [FuelPriceStation], to target: FuelPriceMatchTarget) -> FuelPriceStation? {
        FuelPriceMatcher.match(stations: stations, to: target)
    }

    private static func format(_ value: Double) -> String {
        String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), value)
    }

    private func rawPrice(for kind: FuelPrice.Kind, in record: Record) -> Decimal? {
        switch kind {
        case .e10: record.e10_prix?.value
        case .sp95: record.sp95_prix?.value
        case .sp98: record.sp98_prix?.value
        case .gazole: record.gazole_prix?.value
        case .e85: record.e85_prix?.value
        case .gplc: record.gplc_prix?.value
        }
    }

    private func rawTimestamp(for kind: FuelPrice.Kind, in record: Record) -> Date? {
        switch kind {
        case .e10: FuelPriceParser.date(from: record.e10_maj)
        case .sp95: FuelPriceParser.date(from: record.sp95_maj)
        case .sp98: FuelPriceParser.date(from: record.sp98_maj)
        case .gazole: FuelPriceParser.date(from: record.gazole_maj)
        case .e85: FuelPriceParser.date(from: record.e85_maj)
        case .gplc: FuelPriceParser.date(from: record.gplc_maj)
        }
    }

    private func ruptureType(for kind: FuelPrice.Kind, in record: Record) -> String? {
        let raw: String?
        switch kind {
        case .e10: raw = record.e10_rupture_type
        case .sp95: raw = record.sp95_rupture_type
        case .sp98: raw = record.sp98_rupture_type
        case .gazole: raw = record.gazole_rupture_type
        case .e85: raw = record.e85_rupture_type
        case .gplc: raw = record.gplc_rupture_type
        }
        guard let raw, !raw.isEmpty else { return nil }
        return raw
    }
}

/// Caches the observed fuel prices and coalesces concurrent lookups for the same area.
actor FuelPriceRepository {
    private struct CacheEntry {
        let stations: [FuelPriceStation]
        let timestamp: Date
    }

    private let providers: [any FuelPriceProviding]
    private let clock: @Sendable () -> Date
    private var cache: [String: CacheEntry] = [:]
    private var misses: [String: Date] = [:]
    private var inFlight: [String: Task<[FuelPriceStation], Error>] = [:]

    static let freshness: TimeInterval = 15 * 60
    static let negativeLifetime: TimeInterval = 10 * 60
    /// The coordinate grid a lookup is cached on. One cell is roughly one kilometre.
    static let quantizationStep = 0.01

    init(providers: [any FuelPriceProviding], clock: @escaping @Sendable () -> Date = { Date() }) {
        self.providers = providers
        self.clock = clock
    }

    /// The source that covers a place, selected by the region of the place and not by the
    /// device language or the device location.
    func provider(for coordinate: GeoPoint, countryCode: String?) -> (any FuelPriceProviding)? {
        guard let countryCode else { return nil }
        return providers.first { $0.coverage?.countryCode == countryCode }
    }

    /// Whether an authorised source covers a region at all.
    func hasProvider(countryCode: String?) -> Bool {
        guard let countryCode else { return false }
        return providers.contains { $0.coverage?.countryCode == countryCode }
    }

    func stations(near coordinate: GeoPoint, radiusMeters: Int, countryCode: String?) async throws -> [FuelPriceStation] {
        guard let provider = provider(for: coordinate, countryCode: countryCode) else { return [] }
        let key = cacheKey(coordinate: coordinate, radiusMeters: radiusMeters)
        let now = clock()
        if let entry = cache[key], now.timeIntervalSince(entry.timestamp) < Self.freshness {
            return entry.stations
        }
        if let miss = misses[key], now.timeIntervalSince(miss) < Self.negativeLifetime {
            return []
        }
        if let task = inFlight[key] {
            return try await task.value
        }
        let task = Task<[FuelPriceStation], Error> { [provider] in
            try await provider.stations(near: coordinate, radiusMeters: radiusMeters)
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }
        do {
            let stations = try await task.value
            if stations.isEmpty { misses[key] = clock() } else { misses.removeValue(forKey: key) }
            if cache.count > 24 { cache.removeAll() }
            cache[key] = CacheEntry(stations: stations, timestamp: clock())
            return stations
        } catch {
            misses[key] = clock()
            throw error
        }
    }

    func clear() {
        cache.removeAll()
        misses.removeAll()
    }

    func cacheKey(coordinate: GeoPoint, radiusMeters: Int) -> String {
        let step = Self.quantizationStep
        let lat = (coordinate.latitude / step).rounded() * step
        let lon = (coordinate.longitude / step).rounded() * step
        return String(format: "%.3f_%.3f_%d", locale: Locale(identifier: "en_US_POSIX"), lat, lon, radiusMeters)
    }
}

/// The fuel price state for one selected place.
///
/// The enrichment never changes the search result, the map viewport or the selection. It only
/// adds a confirmed price for a place that is already known.
@MainActor @Observable
final class FuelPriceStore {
    private(set) var availability: FuelPriceAvailability = .outOfCoverage
    private(set) var station: FuelPriceStation?
    private(set) var selectedKind: FuelPrice.Kind = .e10
    /// The time the source published the newest observation.
    private(set) var newestReportedAt: Date?

    @ObservationIgnored private let repository: FuelPriceRepository
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var token = UUID()

    init(repository: FuelPriceRepository? = nil) {
        self.repository = repository ?? FuelPriceRepository(providers: [FrenchFuelPriceProvider()])
    }

    /// The kinds the selected station published, in a stable order.
    var availableKinds: [FuelPrice.Kind] {
        guard let station else { return [] }
        return FuelPrice.Kind.allCases.filter { station.prices[$0] != nil }
    }

    /// Loads the prices for one place. A newer place supersedes an older lookup.
    func load(for point: GeoPoint, address: String?, name: String?, countryCode: String?) {
        task?.cancel()
        let current = UUID()
        token = current
        availability = .loading
        station = nil
        newestReportedAt = nil
        let repository = repository
        task = Task { [weak self] in
            do {
                let covered = await repository.hasProvider(countryCode: countryCode)
                guard !Task.isCancelled, let self, self.token == current else { return }
                guard covered else {
                    self.availability = .outOfCoverage
                    return
                }
                let stations = try await repository.stations(
                    near: point,
                    radiusMeters: 600,
                    countryCode: countryCode
                )
                guard !Task.isCancelled, self.token == current else { return }
                let target = FuelPriceMatchTarget(coordinate: point, address: address, name: name)
                guard let match = FuelPriceMatcher.match(stations: stations, to: target) else {
                    // The station may exist without a published price.
                    self.availability = .unknown
                    return
                }
                self.station = match
                self.newestReportedAt = match.newestReportedAt
                if match.prices.isEmpty {
                    self.availability = .unknown
                } else if let reported = match.newestReportedAt,
                          Date().timeIntervalSince(reported) > FuelPriceRepository.freshness {
                    self.availability = .stale
                } else {
                    self.availability = .available
                }
                if let first = match.prices.keys.sorted(by: { $0.rawValue < $1.rawValue }).first {
                    self.selectedKind = first
                }
            } catch {
                guard !Task.isCancelled, let self, self.token == current else { return }
                self.availability = .unavailable
            }
        }
    }

    func cancel() {
        task?.cancel()
        task = nil
        token = UUID()
    }
}
