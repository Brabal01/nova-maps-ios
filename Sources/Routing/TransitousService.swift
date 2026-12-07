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
        case "FUNICULAR", "CABLE_CAR", "GONDOLA", "AERIAL_LIFT", "AREAL_LIFT": self = .funicular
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
    let tripID: String?
    let routeID: String?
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
    let timestampReason: TransitTimestampReason?
    let timeZone: TimeZone?
    let wheelchairAccessible: Bool?

    var delay: TimeInterval { expected.timeIntervalSince(scheduled) }
    var isDelayed: Bool { delay >= 60 }
    var minutesUntil: Int {
        max(0, Int(ceil(expected.timeIntervalSinceNow / 60)))
    }
}

struct TransitBoard: Sendable {
    let departures: [TransitDeparture]
    let fetchedAt: Date
}

enum TransitTimestampReason: String, Decodable, Equatable, Sendable {
    case observed = "OBSERVED"
    case predicted = "PREDICTED"
    case propagated = "PROPAGATED"
}

struct TransitTripCall: Equatable, Sendable {
    let stopID: String?
    let name: String
    let timeZone: TimeZone?
    let scheduledArrival: Date?
    let scheduledDeparture: Date?
    let updatedArrival: Date?
    let updatedDeparture: Date?
    let arrivalReason: TransitTimestampReason?
    let departureReason: TransitTimestampReason?
    let platform: String?
    let cancelled: Bool
    /// The verified position of the stop, when the provider publishes one.
    let point: GeoPoint?
}

struct TransitTripSegment: Equatable, Sendable {
    let tripID: String?
    let routeID: String?
    let line: String
    let headsign: String?
    let mode: TransitVehicleKind
    let agency: String?
    let cancelled: Bool
    let interlineWithPrevious: Bool
    let calls: [TransitTripCall]
    /// The exact path of this ride, when the provider publishes it.
    let geometry: [GeoPoint]?
}

struct TransitTripDetails: Equatable, Sendable {
    let segments: [TransitTripSegment]
    let fetchedAt: Date

    /// The full route of the trip in travel order. It is empty when the provider does not
    /// publish the exact path, which is reported instead of being drawn as a straight line.
    var routeGeometry: [GeoPoint] {
        segments.flatMap { $0.geometry ?? [] }
    }

    /// The verified stops of the trip in travel order.
    var stopCalls: [TransitTripCall] {
        segments.flatMap(\.calls)
    }

    /// True when the exact path of the trip is known.
    var hasExactGeometry: Bool {
        routeGeometry.count >= 2
    }
}

struct TransitLine: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let mode: TransitVehicleKind
    let agency: String?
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

/// Client for viewport lookups and user-selected timetable details on stable MOTIS v6.
actor TransitousService {
    private let session: URLSession
    private let clock: @Sendable () -> Date
    private let coordinator: TransitousRequestCoordinator
    private var stopCache: [String: (Date, [TransitStopSummary])] = [:]
    private var boardCache: [String: (Date, TransitBoard)] = [:]
    private var tripCache: [String: (Date, TransitTripDetails)] = [:]
    private var linesCache: [String: (Date, [TransitLine])] = [:]
    private var lastStopRequest = Date.distantPast
    private var lastBoardRequest = Date.distantPast
    private var lastTripRequest = Date.distantPast
    private var lastLinesRequest = Date.distantPast

    init(
        session: URLSession = .shared,
        clock: @escaping @Sendable () -> Date = { Date() },
        coordinator: TransitousRequestCoordinator? = nil
    ) {
        self.session = session
        self.clock = clock
        self.coordinator = coordinator ?? (session === URLSession.shared ? .shared : TransitousRequestCoordinator(clock: clock))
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
        guard var components = URLComponents(url: TransitousHTTP.baseURL.appendingPathComponent("map/stops"),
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
            guard let id = place.stopId, !id.isEmpty,
                  let point = GeoPoint(latitude: place.lat, longitude: place.lon) else { return nil }
            let modes = (place.modes ?? []).map(TransitVehicleKind.init(motis:)).filter { $0 != .walk }
            return TransitStopSummary(id: id,
                                      name: place.name, point: point,
                                      modes: modes.isEmpty ? [.other] : modes,
                                      parentID: place.parentId)
        }
        let fetchedAt = clock()
        Self.store(stops, at: fetchedAt, key: key, in: &stopCache)
        return TransitStopResult(stops: stops, fetchedAt: fetchedAt)
    }

    func departures(stopID: String, limit: Int = 12, language: String) async throws -> TransitBoard {
        let now = clock()
        let count = min(30, max(1, limit))
        let key = "\(stopID)|\(language)|\(count)"
        if let cached = boardCache[key], now.timeIntervalSince(cached.0) < 30 {
            return cached.1
        }
        guard now.timeIntervalSince(lastBoardRequest) >= 0.75 else {
            throw TransitServiceError.throttled
        }
        lastBoardRequest = now
        guard var components = URLComponents(url: TransitousHTTP.baseURL.appendingPathComponent("stoptimes"),
                                             resolvingAgainstBaseURL: false) else {
            throw TransitServiceError.invalidResponse
        }
        components.queryItems = [
            URLQueryItem(name: "stopId", value: stopID),
            URLQueryItem(name: "n", value: String(count)),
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
        let departures = reply.stopTimes.enumerated().compactMap { index, item -> TransitDeparture? in
            guard let scheduled = TransitousHTTP.date(item.place.scheduledDeparture) else {
                return nil
            }
            let time = TransitousHTTP.date(item.place.departure)
            let reason = item.place.departureTimestampReason.flatMap(TransitTimestampReason.init(rawValue:))
            let realtime = time != nil && (reason != nil ||
                (item.place.departureTimestampReason == nil && item.realTime == true))
            let mode = TransitVehicleKind(motis: item.mode)
            let line = Self.firstNamed(item.routeShortName, item.displayName, item.routeLongName) ?? mode.title
            return TransitDeparture(
                id: "\(Self.firstNamed(item.tripId) ?? "event-\(index)")|\(item.place.stopId ?? stopID)|\(scheduled.timeIntervalSince1970)",
                stopID: item.place.stopId ?? stopID,
                tripID: Self.firstNamed(item.tripId),
                routeID: Self.firstNamed(item.routeId),
                line: line,
                headsign: item.headsign,
                mode: mode,
                agencyName: item.agencyName,
                colorHex: item.routeColor,
                textColorHex: item.routeTextColor,
                scheduled: scheduled,
                expected: realtime ? (time ?? scheduled) : scheduled,
                platform: Self.firstNamed(item.place.track, item.place.scheduledTrack),
                cancelled: item.cancelled == true || item.tripCancelled == true || item.place.cancelled == true,
                isRealTime: realtime,
                timestampReason: reason,
                timeZone: item.place.tz.flatMap(TimeZone.init(identifier:)),
                wheelchairAccessible: item.wheelchairAccessible == "ACCESSIBLE" ? true
                    : item.wheelchairAccessible == "NOT_ACCESSIBLE" ? false : nil
            )
        }.sorted { $0.expected < $1.expected }
        let board = TransitBoard(departures: Array(departures.prefix(count)), fetchedAt: clock())
        Self.store(board, at: board.fetchedAt, key: key, in: &boardCache)
        return board
    }

    func trip(id: String, language: String) async throws -> TransitTripDetails {
        let key = "\(id)|\(language)"
        let now = clock()
        if let cached = tripCache[key], now.timeIntervalSince(cached.0) < 45 { return cached.1 }
        guard now.timeIntervalSince(lastTripRequest) >= 1 else { throw TransitServiceError.throttled }
        lastTripRequest = now
        let url = try Self.url(path: "trip", items: [
            URLQueryItem(name: "tripId", value: id),
            URLQueryItem(name: "language", value: language),
            // The detailed legs carry the exact path of every ride.
            URLQueryItem(name: "detailedLegs", value: "true"),
            URLQueryItem(name: "joinInterlinedLegs", value: "false"),
            URLQueryItem(name: "withScheduledSkippedStops", value: "true")
        ])
        let reply = try await request(url, as: TransitousTripResponse.self)
        let segments = reply.legs.map { leg in
            let mode = TransitVehicleKind(motis: leg.mode)
            return TransitTripSegment(
                tripID: Self.firstNamed(leg.tripId),
                routeID: Self.firstNamed(leg.routeId),
                line: Self.firstNamed(leg.routeShortName, leg.displayName, leg.routeLongName) ?? mode.title,
                headsign: Self.firstNamed(leg.headsign, leg.to.name),
                mode: mode,
                agency: Self.firstNamed(leg.agencyName),
                cancelled: leg.cancelled == true,
                interlineWithPrevious: leg.interlineWithPreviousLeg == true,
                calls: ([leg.from] + (leg.intermediateStops ?? []) + [leg.to]).map(\.tripCall),
                geometry: leg.legGeometry?.points
            )
        }
        guard !segments.isEmpty else { throw TransitServiceError.invalidResponse }
        let detail = TransitTripDetails(segments: segments, fetchedAt: clock())
        Self.store(detail, at: detail.fetchedAt, key: key, in: &tripCache)
        return detail
    }

    func lines(stopID: String, language: String) async throws -> [TransitLine] {
        let key = "\(stopID)|\(language)"
        let now = clock()
        if let cached = linesCache[key], now.timeIntervalSince(cached.0) < 900 { return cached.1 }
        guard now.timeIntervalSince(lastLinesRequest) >= 1 else { throw TransitServiceError.throttled }
        lastLinesRequest = now
        let url = try Self.url(path: "stop", items: [
            URLQueryItem(name: "stopId", value: stopID),
            URLQueryItem(name: "language", value: language)
        ])
        let reply = try await request(url, as: TransitousStopLines.self)
        var seen = Set<String>()
        let lines = reply.routes.compactMap { line -> TransitLine? in
            guard !line.routeId.isEmpty, seen.insert(line.routeId).inserted else { return nil }
            let mode = TransitVehicleKind(motis: line.mode)
            return TransitLine(id: line.routeId, name: Self.firstNamed(line.routeShortName, line.routeLongName) ?? mode.title,
                               mode: mode, agency: Self.firstNamed(line.agencyName))
        }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        Self.store(lines, at: clock(), key: key, in: &linesCache)
        return lines
    }

    private func request<T: Decodable>(_ url: URL, as type: T.Type) async throws -> T {
        do {
            let (data, _) = try await coordinator.fetch(url: url, kind: .metadata, using: session)
            return try JSONDecoder().decode(T.self, from: data)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as TransitousRequestCoordinator.CoordinatorError {
            switch error {
            case .throttled: throw TransitServiceError.throttled
            case .offline: throw TransitServiceError.offline
            case .httpError, .unavailable: throw TransitServiceError.unavailable
            }
        } catch {
            throw TransitServiceError.invalidResponse
        }
    }

    private static func firstNamed(_ values: String?...) -> String? {
        values.compactMap { $0?.trimmingCharacters(in: .whitespacesAndNewlines) }.first { !$0.isEmpty }
    }

    private static func url(path: String, items: [URLQueryItem]) throws -> URL {
        var components = URLComponents(url: TransitousHTTP.baseURL.appendingPathComponent(path),
                                       resolvingAgainstBaseURL: false)
        components?.queryItems = items
        guard let url = components?.url else { throw TransitServiceError.invalidResponse }
        return url
    }

    private static func store<Value>(_ value: Value, at time: Date, key: String,
                                     in cache: inout [String: (Date, Value)]) {
        cache[key] = (time, value)
        if cache.count > 32, let oldest = cache.min(by: { $0.value.0 < $1.value.0 }) {
            cache.removeValue(forKey: oldest.key)
        }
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
    let scheduledTrack: String?
    let arrival: String?
    let departure: String?
    let scheduledArrival: String?
    let scheduledDeparture: String?
    let cancelled: Bool?
    let tz: String?
    let arrivalTimestampReason: String?
    let departureTimestampReason: String?

    var tripCall: TransitTripCall {
        let arrivalReason = arrivalTimestampReason.flatMap(TransitTimestampReason.init(rawValue:))
        let departureReason = departureTimestampReason.flatMap(TransitTimestampReason.init(rawValue:))
        return TransitTripCall(
            stopID: stopId, name: name, timeZone: tz.flatMap(TimeZone.init(identifier:)),
            scheduledArrival: TransitousHTTP.date(scheduledArrival),
            scheduledDeparture: TransitousHTTP.date(scheduledDeparture),
            updatedArrival: arrivalReason == nil ? nil : TransitousHTTP.date(arrival),
            updatedDeparture: departureReason == nil ? nil : TransitousHTTP.date(departure),
            arrivalReason: arrivalReason, departureReason: departureReason,
            platform: track?.isEmpty == false ? track : scheduledTrack, cancelled: cancelled == true,
            point: GeoPoint(latitude: lat, longitude: lon)
        )
    }
}

private struct TransitousStopTimes: Decodable {
    let stopTimes: [TransitousStopTime]
}

private struct TransitousStopTime: Decodable {
    let place: TransitousPlace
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
    let routeId: String?
    let cancelled: Bool?
    let tripCancelled: Bool?
    let wheelchairAccessible: String?
}

private struct TransitousTripResponse: Decodable {
    struct Leg: Decodable {
        let tripId: String?
        let routeId: String?
        let mode: String
        let from: TransitousPlace
        let to: TransitousPlace
        let intermediateStops: [TransitousPlace]?
        let routeShortName: String?
        let routeLongName: String?
        let displayName: String?
        let headsign: String?
        let agencyName: String?
        let cancelled: Bool?
        let interlineWithPreviousLeg: Bool?
        let legGeometry: TransitLegGeometry?
    }
    let legs: [Leg]
}

/// The exact path of one ride.
///
/// The provider publishes the geometry as a GeoJSON line. Older payloads use a bare
/// coordinate array or an encoded polyline, so all three are accepted and an unknown format
/// resolves to an empty path instead of a guessed straight line.
struct TransitLegGeometry: Decodable {
    let points: [GeoPoint]

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let encoded = try? container.decode(String.self) {
            points = PolylineCodec.decode(encoded)
            return
        }
        if let pairs = try? container.decode([[Double]].self) {
            points = Self.points(from: pairs)
            return
        }
        if let line = try? container.decode(GeoJSONLine.self), let pairs = line.coordinates {
            points = Self.points(from: pairs)
            return
        }
        points = []
    }

    private struct GeoJSONLine: Decodable {
        let type: String?
        let coordinates: [[Double]]?
    }

    private static func points(from pairs: [[Double]]) -> [GeoPoint] {
        pairs.compactMap { pair in
            guard pair.count >= 2 else { return nil }
            return GeoPoint(latitude: pair[1], longitude: pair[0])
        }
    }
}

private struct TransitousStopLines: Decodable {
    struct Line: Decodable {
        let routeId: String
        let routeShortName: String?
        let routeLongName: String?
        let mode: String
        let agencyName: String?
    }
    let routes: [Line]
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
    @ObservationIgnored private var pendingRequestKey: String?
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
        if key == pendingRequestKey && debounceTask != nil { return }
        if key == lastRequestKey && requestTask != nil { return }
        debounceTask?.cancel()
        requestTask?.cancel()
        pendingRequestKey = key
        generation = UUID()
        let token = generation
        debounceTask = Task { [weak self] in
            do { try await Task.sleep(for: .milliseconds(550)) } catch { return }
            guard let self, self.generation == token, self.enabled else { return }
            self.pendingRequestKey = nil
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
        pendingRequestKey = nil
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
