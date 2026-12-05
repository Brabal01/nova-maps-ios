import Foundation
import OSLog

@MainActor
final class TransitousRoutingProvider: RoutingProvider {
    private let endpoint: URL
    private let session: URLSession
    private var cache: [CacheKey: (timestamp: Date, options: [LegOption])] = [:]
    private let cacheTTL: TimeInterval = 30
    private var recentRequests: [Date] = []
    private var nextRequest = Date.distantPast

    private struct CacheKey: Hashable {
        let startLat: Int
        let startLon: Int
        let endLat: Int
        let endLon: Int
        let timeMinute: Int
        let arriveBy: Bool
        let wantsAlternatives: Bool
        let filters: TransitRoutePreferences
    }

    init(endpoint: URL = TransitousHTTP.baseURL.appendingPathComponent("plan"), session: URLSession = .shared) {
        self.endpoint = endpoint
        self.session = session
    }

    func options(for leg: LegRequest) async throws -> [LegOption] {
        guard leg.mode == .transit else { throw RoutingIssue.unsupportedMode }
        let now = Date()
        let targetDate = leg.schedule.date ?? now
        let key = CacheKey(
            startLat: Int((leg.start.latitude * 10_000).rounded()),
            startLon: Int((leg.start.longitude * 10_000).rounded()),
            endLat: Int((leg.end.latitude * 10_000).rounded()),
            endLon: Int((leg.end.longitude * 10_000).rounded()),
            timeMinute: Int(targetDate.timeIntervalSince1970 / 60),
            arriveBy: leg.schedule.isArriveBy,
            wantsAlternatives: leg.wantsAlternatives,
            filters: leg.preferences.transit
        )
        if let cached = cache[key], now.timeIntervalSince(cached.timestamp) <= cacheTTL {
            guard !cached.options.isEmpty else { throw RoutingIssue.noRoute }
            return cached.options
        }

        let url = try Self.makeURL(endpoint: endpoint, leg: leg, targetDate: targetDate)
        let request = TransitousHTTP.request(to: url)

        do {
            try Task.checkCancellation()
            recentRequests.removeAll { now.timeIntervalSince($0) >= 3_600 }
            let lastQuarterHour = recentRequests.filter { now.timeIntervalSince($0) < 900 }
            guard now >= nextRequest, lastQuarterHour.count < 12, recentRequests.count < 24 else {
                throw RoutingIssue.throttled
            }
            recentRequests.append(now)
            nextRequest = now.addingTimeInterval(2)
            let (data, response) = try await session.data(for: request)
            try Task.checkCancellation()
            if let http = response as? HTTPURLResponse {
                if http.statusCode == 429 {
                    let retryAt = Date().addingTimeInterval(TransitousHTTP.retryDelay(from: http))
                    nextRequest = max(nextRequest, retryAt)
                    throw RoutingIssue.throttled
                }
                if !(200...299).contains(http.statusCode) { throw RoutingIssue.unavailable }
            }
            let candidates = try Self.decode(data, preferences: leg.preferences.transit)
            let parsed = Array(candidates.prefix(leg.wantsAlternatives ? 4 : 1))
            cache[key] = (Date(), parsed)
            if cache.count > 25 { cache.removeAll() }
            guard !parsed.isEmpty else { throw RoutingIssue.noRoute }
            return parsed
        } catch is CancellationError {
            throw CancellationError()
        } catch let issue as RoutingIssue {
            throw issue
        } catch {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && [
                NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost
            ].contains(ns.code) { throw RoutingIssue.offline }
            Diagnostics.map.error("Transitous routing failed, code \(ns.code, privacy: .public)")
            throw RoutingIssue.unavailable
        }
    }

    static func makeURL(endpoint: URL, leg: LegRequest, targetDate: Date) throws -> URL {
        guard var components = URLComponents(url: endpoint, resolvingAgainstBaseURL: false) else {
            throw RoutingIssue.unavailable
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        var items = [
            URLQueryItem(name: "fromPlace", value: "\(leg.start.latitude),\(leg.start.longitude)"),
            URLQueryItem(name: "toPlace", value: "\(leg.end.latitude),\(leg.end.longitude)"),
            URLQueryItem(name: "time", value: formatter.string(from: targetDate)),
            URLQueryItem(name: "arriveBy", value: leg.schedule.isArriveBy ? "true" : "false"),
            URLQueryItem(name: "numItineraries", value: leg.wantsAlternatives ? "4" : "1")
        ]
        let preferences = leg.preferences.transit
        let modes = TransitModeFilter.allCases.filter { preferences.modes.contains($0) }.flatMap(\.providerModes)
        if !modes.isEmpty { items.append(URLQueryItem(name: "transitModes", value: modes.joined(separator: ","))) }
        if let transfers = preferences.maximumTransfers {
            items.append(URLQueryItem(name: "maxTransfers", value: String(max(0, min(transfers, 2)))))
        }
        if let minutes = preferences.accessMinutes {
            let seconds = String(max(5, min(minutes, 15)) * 60)
            items.append(URLQueryItem(name: "maxPreTransitTime", value: seconds))
            items.append(URLQueryItem(name: "maxPostTransitTime", value: seconds))
        }
        if preferences.wheelchairAccess {
            items.append(URLQueryItem(name: "pedestrianProfile", value: "WHEELCHAIR"))
        }
        components.queryItems = items
        guard let url = components.url else { throw RoutingIssue.unavailable }
        return url
    }

    static func decode(_ data: Data, preferences: TransitRoutePreferences = .init()) throws -> [LegOption] {
        let decoded = try JSONDecoder().decode(TransitousResponse.self, from: data)
        return Array(decoded.itineraries.lazy.filter { itinerary in
            guard preferences.isFiltered else { return true }
            let vehicles = itinerary.legs.filter { TransitVehicleKind(motis: $0.mode) != .walk }
            guard !vehicles.isEmpty else { return false }
            return !preferences.wheelchairAccess || vehicles.allSatisfy { $0.wheelchairAccessible == "ACCESSIBLE" }
        }.compactMap(convert).prefix(4))
    }

    private static func convert(_ itinerary: TransitousItinerary) -> LegOption? {
        guard !itinerary.legs.isEmpty else { return nil }
        var combinedGeometry: [GeoPoint] = []
        var steps: [RouteManeuver] = []
        var transitLegs: [TransitLegDetails] = []
        var totalDistance = 0.0
        var hasRealTime = false

        for leg in itinerary.legs {
            guard let geometry = leg.legGeometry else { return nil }
            let legPoints = PolylineCodec.decode(geometry.points, precision: geometry.precision ?? 6)
            guard legPoints.count >= 2, let firstPoint = legPoints.first,
                  let lastPoint = legPoints.last else { return nil }
            if combinedGeometry.last == firstPoint {
                combinedGeometry.append(contentsOf: legPoints.dropFirst())
            } else {
                combinedGeometry.append(contentsOf: legPoints)
            }

            let kind = TransitVehicleKind(motis: leg.mode)
            let legDistance = leg.distance ?? RouteValidator.polylineLength(legPoints)
            totalDistance += max(0, legDistance)
            guard let start = parseDate(leg.startTime), let end = parseDate(leg.endTime) else { return nil }
            let scheduledStart = parseDate(leg.scheduledStartTime) ?? start
            let scheduledEnd = parseDate(leg.scheduledEndTime) ?? end
            let isRealTime = leg.realTime ?? false
            if isRealTime { hasRealTime = true }

            let boardingStop = TransitStop(
                id: leg.from.stopId ?? "\(leg.from.lat),\(leg.from.lon)",
                name: leg.from.name,
                point: GeoPoint(latitude: leg.from.lat, longitude: leg.from.lon) ?? firstPoint,
                scheduledArrival: parseDate(leg.from.scheduledArrival),
                arrival: parseDate(leg.from.arrival),
                scheduledDeparture: parseDate(leg.from.scheduledDeparture) ?? scheduledStart,
                departure: parseDate(leg.from.departure) ?? start,
                platform: leg.from.track ?? leg.from.scheduledTrack
            )
            let alightStop = TransitStop(
                id: leg.to.stopId ?? "\(leg.to.lat),\(leg.to.lon)",
                name: leg.to.name,
                point: GeoPoint(latitude: leg.to.lat, longitude: leg.to.lon) ?? lastPoint,
                scheduledArrival: parseDate(leg.to.scheduledArrival) ?? scheduledEnd,
                arrival: parseDate(leg.to.arrival) ?? end,
                scheduledDeparture: parseDate(leg.to.scheduledDeparture),
                departure: parseDate(leg.to.departure),
                platform: leg.to.track ?? leg.to.scheduledTrack
            )
            let intermediate: [TransitStop] = (leg.intermediateStops ?? []).compactMap { stop in
                guard let pt = GeoPoint(latitude: stop.lat, longitude: stop.lon) else { return nil }
                return TransitStop(
                    id: stop.stopId ?? "\(stop.lat),\(stop.lon)",
                    name: stop.name,
                    point: pt,
                    scheduledArrival: parseDate(stop.scheduledArrival),
                    arrival: parseDate(stop.arrival),
                    scheduledDeparture: parseDate(stop.scheduledDeparture),
                    departure: parseDate(stop.departure),
                    platform: stop.track ?? stop.scheduledTrack
                )
            }

            let details = TransitLegDetails(
                kind: kind,
                lineName: leg.routeLongName ?? leg.routeShortName,
                shortName: leg.routeShortName ?? leg.displayName,
                headsign: leg.headsign,
                agencyName: leg.agencyName,
                colorHex: leg.routeColor,
                textColorHex: leg.routeTextColor,
                boardingStop: boardingStop,
                alightStop: alightStop,
                intermediateStops: intermediate,
                scheduledStart: scheduledStart,
                start: start,
                scheduledEnd: scheduledEnd,
                end: end,
                distance: max(0, legDistance),
                duration: max(0, leg.duration),
                isRealTime: isRealTime,
                geometry: legPoints,
                cancelled: leg.cancelled == true,
                wheelchairAccessible: leg.wheelchairAccessible == "ACCESSIBLE" ? true
                    : leg.wheelchairAccessible == "NOT_ACCESSIBLE" ? false : nil,
                tripID: leg.tripId
            )
            transitLegs.append(details)

            let instruction: String
            if kind == .walk {
                let targetName = leg.to.name == "END" ? String(localized: "Destination") : leg.to.name
                instruction = String(localized: "Walk to \(targetName)")
            } else {
                let line = details.shortName ?? kind.title
                let direction = details.headsign.map { " (\($0))" } ?? ""
                instruction = String(localized: "Take \(line)\(direction) to \(leg.to.name)")
            }
            steps.append(RouteManeuver(
                instruction: instruction,
                notice: boardingStop.platform.map { String(localized: "Platform \($0)") },
                distance: max(0, legDistance),
                geometry: legPoints,
                lanes: nil,
                source: .transitous,
                structuredKind: kind == .walk ? .straight : .depart,
                maneuverPoint: firstPoint,
                shapeIndex: nil,
                exitNumber: nil,
                roadName: details.shortName,
                roadRef: details.shortName,
                signpost: nil,
                duration: leg.duration
            ))
        }

        guard combinedGeometry.count >= 2, !transitLegs.isEmpty else { return nil }
        let lineSummary = transitLegs.compactMap { $0.isTransitVehicle ? ($0.shortName ?? $0.kind.title) : nil }
            .joined(separator: " → ")
        return LegOption(
            name: lineSummary.isEmpty ? String(localized: "Walking") : lineSummary,
            distance: totalDistance,
            duration: max(0, itinerary.duration),
            geometry: combinedGeometry,
            steps: steps,
            notices: [],
            tolls: .unavailable,
            highways: .unavailable,
            providerMetadata: RouteProviderMetadata(
                provider: .transitous,
                fallbackFrom: nil,
                dataQuality: hasRealTime ? .transitLive : .transitScheduled,
                attribution: RoutingProviderKind.transitous.attribution
            ),
            transitLegs: transitLegs
        )
    }

    private static func parseDate(_ raw: String?) -> Date? {
        TransitousHTTP.date(raw)
    }
}

private struct TransitousResponse: Decodable {
    let itineraries: [TransitousItinerary]
}

private struct TransitousItinerary: Decodable {
    let duration: Double
    let legs: [TransitousLeg]
}

private struct TransitousLeg: Decodable {
    let mode: String
    let from: TransitousPlace
    let to: TransitousPlace
    let duration: Double
    let distance: Double?
    let startTime: String?
    let endTime: String?
    let scheduledStartTime: String?
    let scheduledEndTime: String?
    let realTime: Bool?
    let headsign: String?
    let routeShortName: String?
    let routeLongName: String?
    let displayName: String?
    let routeColor: String?
    let routeTextColor: String?
    let agencyName: String?
    let intermediateStops: [TransitousPlace]?
    let legGeometry: TransitousGeometry?
    let cancelled: Bool?
    let wheelchairAccessible: String?
    let tripId: String?
}

private struct TransitousPlace: Decodable {
    let name: String
    let stopId: String?
    let lat: Double
    let lon: Double
    let arrival: String?
    let departure: String?
    let scheduledArrival: String?
    let scheduledDeparture: String?
    let track: String?
    let scheduledTrack: String?
}

private struct TransitousGeometry: Decodable {
    let points: String
    let precision: Int?
}
