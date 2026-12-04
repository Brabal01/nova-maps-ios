import Foundation
import Observation

extension TransitVehicleKind {
    init(motis raw: String) {
        switch raw.uppercased() {
        case "WALK": self = .walk
        case "BUS", "COACH": self = .bus
        case "TRAM", "LIGHT_RAIL": self = .tram
        case "SUBWAY", "METRO": self = .subway
        case "RAIL", "REGIONAL_RAIL", "REGIONAL_FAST_RAIL", "LONG_DISTANCE",
             "HIGHSPEED_RAIL", "SUBURBAN", "NIGHT_RAIL": self = .rail
        case "FERRY": self = .ferry
        case "TROLLEYBUS": self = .trolleybus
        case "FUNICULAR", "CABLE_CAR", "GONDOLA", "AREAL_LIFT": self = .funicular
        default: self = .other
        }
    }
}

struct TransitStopSummary: Identifiable, Codable, Equatable, Sendable {
    let id: String
    let name: String
    let point: GeoPoint
    let modes: [TransitVehicleKind]
    let parentID: String?

    var primaryMode: TransitVehicleKind {
        modes.first(where: { $0 != .walk && $0 != .other }) ?? modes.first ?? .other
    }

    var modeSummary: String {
        let unique = modes.filter { $0 != .walk }.map(\.title)
        return unique.isEmpty ? TransitVehicleKind.other.title : Array(Set(unique)).sorted().joined(separator: " · ")
    }
}

struct TransitDeparture: Identifiable, Equatable, Sendable {
    let id: String
    let stopID: String
    let line: String
    let headsign: String?
    let mode: TransitVehicleKind
    let agencyName: String?
    let colorHex: String?
    let textColorHex: String?
    let scheduled: Date
    let expected: Date
    let platform: String?
    let cancelled: Bool
    let isRealTime: Bool
    let wheelchairAccessible: Bool?

    var delay: TimeInterval { expected.timeIntervalSince(scheduled) }
    var isDelayed: Bool { delay >= 60 }
    var minutesUntil: Int {
        max(0, Int(ceil(expected.timeIntervalSinceNow / 60)))
    }
}

struct TransitBoard: Sendable {
    let stop: TransitStopSummary
    let departures: [TransitDeparture]
    let fetchedAt: Date
}

struct TransitStopResult: Sendable {
    let stops: [TransitStopSummary]
    let fetchedAt: Date
}

enum TransitServiceError: Error, Equatable {
    case unavailable
    case throttled
    case invalidResponse
    case offline
}

/// Bounded client for the authorised Transitous production API. It only performs stop-map and
/// departure-board requests; it never scrapes data and never uses staging or internal hosts.
actor TransitousService {
    static let baseURL = URL(string: "https://api.transitous.org/api/v6")!
    private let session: URLSession
    private let clock: @Sendable () -> Date
    private var stopCache: [String: (Date, [TransitStopSummary])] = [:]
    private var boardCache: [String: (Date, TransitBoard)] = [:]
    private var lastStopRequest = Date.distantPast
    private var lastBoardRequest = Date.distantPast

    init(session: URLSession = .shared, clock: @escaping @Sendable () -> Date = { Date() }) {
        self.session = session
        self.clock = clock
    }

    func stops(in bounds: RadarBounds, language: String) async throws -> TransitStopResult {
        let key = "\(bounds.key)|\(language)"
        let now = clock()
        if let cached = stopCache[key], now.timeIntervalSince(cached.0) < 600 {
            return TransitStopResult(stops: cached.1, fetchedAt: cached.0)
        }
        guard now.timeIntervalSince(lastStopRequest) >= 1.5 else {
            if let cached = stopCache[key] {
                return TransitStopResult(stops: cached.1, fetchedAt: cached.0)
            }
            throw TransitServiceError.throttled
        }
        lastStopRequest = now
        guard var components = URLComponents(url: Self.baseURL.appendingPathComponent("map/stops"),
                                             resolvingAgainstBaseURL: false) else {
            throw TransitServiceError.invalidResponse
        }
        components.queryItems = [
            URLQueryItem(name: "min", value: "\(bounds.south),\(bounds.west)"),
            URLQueryItem(name: "max", value: "\(bounds.north),\(bounds.east)"),
            URLQueryItem(name: "grouped", value: "true"),
            URLQueryItem(name: "language", value: language)
        ]
        guard let url = components.url else { throw TransitServiceError.invalidResponse }
        let places: [TransitousPlace]
        do {
            places = try await request(url, as: [TransitousPlace].self)
        } catch let error as TransitServiceError {
            throw error
        } catch {
            throw TransitServiceError.invalidResponse
        }
        let stops = places.compactMap { place -> TransitStopSummary? in
            guard let point = GeoPoint(latitude: place.lat, longitude: place.lon) else { return nil }
            let modes = (place.modes ?? []).map(TransitVehicleKind.init(motis:)).filter { $0 != .walk }
            return TransitStopSummary(id: place.stopId ?? "\(place.lat),\(place.lon)",
                                      name: place.name, point: point,
                                      modes: modes.isEmpty ? [.other] : modes,
                                      parentID: place.parentId)
        }
        stopCache[key] = (now, stops)
        if stopCache.count > 32 {
            stopCache = stopCache.filter { now.timeIntervalSince($0.value.0) < 600 }
        }
        return TransitStopResult(stops: stops, fetchedAt: now)
    }

    func departures(stopID: String, limit: Int = 12, language: String) async throws -> TransitBoard {
        let now = clock()
        let key = "\(stopID)|\(language)|\(Int(now.timeIntervalSince1970 / 30))"
        if let cached = boardCache[key], now.timeIntervalSince(cached.0) < 30 {
            return cached.1
        }
        guard now.timeIntervalSince(lastBoardRequest) >= 0.75 else {
            if let cached = boardCache.values.max(by: { $0.0 < $1.0 }), cached.1.stop.id == stopID {
                return cached.1
            }
            throw TransitServiceError.throttled
        }
        lastBoardRequest = now
        guard var components = URLComponents(url: Self.baseURL.appendingPathComponent("stoptimes"),
                                             resolvingAgainstBaseURL: false) else {
            throw TransitServiceError.invalidResponse
        }
        components.queryItems = [
            URLQueryItem(name: "stopId", value: stopID),
            URLQueryItem(name: "n", value: String(min(30, max(1, limit)))),
            URLQueryItem(name: "direction", value: "LATER"),
            URLQueryItem(name: "language", value: language)
        ]
        guard let url = components.url else { throw TransitServiceError.invalidResponse }
        let reply: TransitousStopTimes
        do {
            reply = try await request(url, as: TransitousStopTimes.self)
        } catch let error as TransitServiceError {
            throw error
        } catch {
            throw TransitServiceError.invalidResponse
        }
        let stop: TransitStopSummary
        if let place = reply.stopTimes.first?.place {
            stop = TransitStopSummary(
                id: place.stopId ?? stopID,
                name: place.name,
                point: GeoPoint(latitude: place.lat, longitude: place.lon) ?? GeoPoint(latitude: 0, longitude: 0)!,
                modes: (place.modes ?? []).map(TransitVehicleKind.init(motis:)),
                parentID: place.parentId
            )
        } else {
            stop = TransitStopSummary(id: stopID, name: stopID,
                                      point: GeoPoint(latitude: 0, longitude: 0)!,
                                      modes: [.other], parentID: nil)
        }
        let departures = reply.stopTimes.compactMap { item -> TransitDeparture? in
            guard let scheduled = Self.date(item.place.scheduledDeparture ?? item.place.scheduledArrival) else {
                return nil
            }
            let expected = Self.date(item.place.departure ?? item.place.arrival) ?? scheduled
            let line = item.routeShortName ?? item.displayName ?? item.routeLongName ?? item.mode
            return TransitDeparture(
                id: "\(item.tripId ?? "trip")|\(item.place.stopId ?? stopID)|\(scheduled.timeIntervalSince1970)",
                stopID: stopID,
                line: line,
                headsign: item.headsign,
                mode: TransitVehicleKind(motis: item.mode),
                agencyName: item.agencyName,
                colorHex: item.routeColor,
                textColorHex: item.routeTextColor,
                scheduled: scheduled,
                expected: expected,
                platform: item.place.track,
                cancelled: item.cancelled == true || item.tripCancelled == true || item.place.cancelled == true,
                isRealTime: item.realTime == true,
                wheelchairAccessible: item.wheelchairAccessible.map { $0.uppercased() != "NOT_ACCESSIBLE" }
            )
        }.sorted { $0.expected < $1.expected }
        let board = TransitBoard(stop: stop, departures: departures, fetchedAt: now)
        boardCache[key] = (now, board)
        if boardCache.count > 24 {
            boardCache = boardCache.filter { now.timeIntervalSince($0.value.0) < 60 }
        }
        return board
    }

    private func request<T: Decodable>(_ url: URL, as type: T.Type) async throws -> T {
        try Task.checkCancellation()
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("NovaMaps-iOS/3.0 (https://github.com/Brabal01/nova-maps-ios)",
                         forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 429 { throw TransitServiceError.throttled }
                guard (200...299).contains(http.statusCode) else { throw TransitServiceError.unavailable }
            }
            return try JSONDecoder().decode(T.self, from: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as TransitServiceError {
            throw error
        } catch {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain,
               [NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost].contains(ns.code) {
                throw TransitServiceError.offline
            }
            throw TransitServiceError.unavailable
        }
    }

    private static func date(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) { return date }
        let standard = ISO8601DateFormatter()
        standard.formatOptions = [.withInternetDateTime]
        return standard.date(from: raw)
    }
}

private struct TransitousPlace: Decodable {
    let name: String
    let stopId: String?
    let parentId: String?
    let lat: Double
    let lon: Double
    let modes: [String]?
    let track: String?
    let arrival: String?
    let departure: String?
    let scheduledArrival: String?
    let scheduledDeparture: String?
    let cancelled: Bool?
}

private struct TransitousStopTimes: Decodable {
    let stopTimes: [TransitousStopTime]
}

private struct TransitousStopTime: Decodable {
    let place: TransitousStopPlace
    let mode: String
    let realTime: Bool?
    let headsign: String?
    let routeShortName: String?
    let routeLongName: String?
    let displayName: String?
    let routeColor: String?
    let routeTextColor: String?
    let agencyName: String?
    let tripId: String?
    let cancelled: Bool?
    let tripCancelled: Bool?
    let wheelchairAccessible: String?
}

private struct TransitousStopPlace: Decodable {
    let name: String
    let stopId: String?
    let parentId: String?
    let lat: Double
    let lon: Double
    let modes: [String]?
    let track: String?
    let arrival: String?
    let departure: String?
    let scheduledArrival: String?
    let scheduledDeparture: String?
    let cancelled: Bool?
}

enum TransitLayerState: String, Equatable, Sendable {
    case disabled
    case idle
    case loading
    case available
    case empty
    case stale
    case unavailable
    case zoomIn
}

@MainActor @Observable
final class TransitLayerStore {
    private(set) var state: TransitLayerState = .disabled
    private(set) var stops: [TransitStopSummary] = []
    private(set) var diagnostics = TransitLayerDiagnostics()
    private(set) var enabled = false

    @ObservationIgnored private let service: TransitousService
    @ObservationIgnored private var lastViewport: RadarViewport?
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var requestTask: Task<Void, Never>?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var lastRequestKey: String?
    @ObservationIgnored private var lastResultAt: Date?

    init(service: TransitousService = TransitousService()) {
        self.service = service
    }

    var visibleStops: [TransitStopSummary] {
        guard stops.count > 120 else { return stops }
        let center = lastViewport?.center
        return Array(stops.sorted {
            guard let center else { return $0.id < $1.id }
            return $0.point.distance(to: center) < $1.point.distance(to: center)
        }.prefix(120))
    }

    var statusTitle: String {
        switch state {
        case .disabled: String(localized: "Transit layer off")
        case .idle: String(localized: "Transit layer ready")
        case .loading: String(localized: "Loading transit stops")
        case .available: String(localized: "Transit stops available")
        case .empty: String(localized: "No transit stops in this area")
        case .stale: String(localized: "Transit stop data is stale")
        case .unavailable: String(localized: "Transit stops unavailable")
        case .zoomIn: String(localized: "Zoom in to load transit stops")
        }
    }

    func configure(enabled: Bool) {
        let changed = enabled != self.enabled
        self.enabled = enabled
        diagnostics.enabled = enabled
        guard enabled else {
            cancel()
            state = .disabled
            return
        }
        if changed || state == .disabled {
            state = stops.isEmpty ? .idle : .available
            if let lastViewport { update(lastViewport) }
        }
    }

    func update(_ viewport: RadarViewport) {
        lastViewport = viewport
        guard enabled else { state = .disabled; return }
        if viewport.latitudeSpan > 0.6 || viewport.longitudeSpan > 0.9 {
            cancel()
            state = .zoomIn
            diagnostics.phase = "zoomIn"
            return
        }
        let latitudeSpan = min(max(viewport.latitudeSpan, 0.03), 0.25)
        let longitudeSpan = min(max(viewport.longitudeSpan, 0.04), 0.40)
        guard let bounds = RadarBounds(
            south: viewport.center.latitude - latitudeSpan / 2,
            west: viewport.center.longitude - longitudeSpan / 2,
            north: viewport.center.latitude + latitudeSpan / 2,
            east: viewport.center.longitude + longitudeSpan / 2
        ) else {
            state = .unavailable
            return
        }
        let key = "\(bounds.key)|\(Bundle.main.preferredLocalizations.first ?? "en")"
        if key == lastRequestKey, let lastResultAt,
           Date().timeIntervalSince(lastResultAt) < 300 {
            state = stops.isEmpty ? .empty : .available
            return
        }
        debounceTask?.cancel()
        requestTask?.cancel()
        generation = UUID()
        let token = generation
        debounceTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(550)) } catch { return }
            guard let self, self.generation == token, self.enabled else { return }
            self.load(bounds, key: key, token: token)
        }
    }

    func refresh() {
        lastRequestKey = nil
        lastResultAt = nil
        if let lastViewport { update(lastViewport) }
    }

    private func load(_ bounds: RadarBounds, key: String, token: UUID) {
        state = .loading
        diagnostics.phase = "loading"
        diagnostics.lastRequestAt = Date()
        lastRequestKey = key
        let language = (Bundle.main.preferredLocalizations.first ?? "en").hasPrefix("cs") ? "cs" : "en"
        requestTask = Task { [weak self] in
            do {
                let result = try await self?.service.stops(in: bounds, language: language)
                try Task.checkCancellation()
                guard let self, self.generation == token, let result else { return }
                self.stops = result.stops
                self.lastResultAt = result.fetchedAt
                self.diagnostics.receivedStops = result.stops.count
                self.diagnostics.visibleStops = self.visibleStops.count
                self.diagnostics.source = "Transitous / MOTIS"
                self.diagnostics.phase = result.stops.isEmpty ? "empty" : "available"
                self.state = result.stops.isEmpty ? .empty : .available
                self.requestTask = nil
            } catch is CancellationError {
                return
            } catch {
                guard let self, self.generation == token else { return }
                self.requestTask = nil
                self.state = .unavailable
                self.diagnostics.phase = "unavailable"
                self.diagnostics.lastError = String(describing: error as? TransitServiceError ?? .unavailable)
            }
        }
    }

    private func cancel() {
        debounceTask?.cancel()
        debounceTask = nil
        requestTask?.cancel()
        requestTask = nil
        generation = UUID()
    }
}

struct TransitLayerDiagnostics: Equatable, Sendable {
    var enabled = false
    var phase = "idle"
    var source = "none"
    var receivedStops = 0
    var visibleStops = 0
    var lastRequestAt: Date?
    var lastError: String?
}

@MainActor @Observable
final class FavoriteTransitStopStore {
    private(set) var stops: [TransitStopSummary] = []
    @ObservationIgnored private let defaults: UserDefaults
    private let key = "transit.favoriteStops.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        stops = defaults.data(forKey: key)
            .flatMap { try? JSONDecoder().decode([TransitStopSummary].self, from: $0) } ?? []
    }

    func contains(_ id: String) -> Bool { stops.contains { $0.id == id } }

    func reload() {
        stops = defaults.data(forKey: key)
            .flatMap { try? JSONDecoder().decode([TransitStopSummary].self, from: $0) } ?? []
    }

    func toggle(_ stop: TransitStopSummary) {
        if let index = stops.firstIndex(where: { $0.id == stop.id }) {
            stops.remove(at: index)
        } else {
            stops.insert(stop, at: 0)
            if stops.count > 50 { stops = Array(stops.prefix(50)) }
        }
        if let data = try? JSONEncoder().encode(stops) {
            defaults.set(data, forKey: key)
        }
    }
}
