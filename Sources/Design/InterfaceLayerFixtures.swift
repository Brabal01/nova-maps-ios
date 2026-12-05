#if DEBUG
import Foundation

enum InterfaceLayerFixtures {
    @MainActor static var enabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--nova-uitest-layer-fixtures") && InterfaceFixtures.enabled
    }

    struct Radars: RadarDataProviding {
        func load(_ request: RadarRequest) async throws -> RadarFetchResult {
            let now = Date()
            let fixtures: [(SpeedCameraEncounter.Kind, RadarEnforcementMarker.Role, Double, Double)] = [
                (.fixedSpeed, .device, 49.5951, 17.2488),
                (.redLight, .device, 49.5968, 17.2552),
                (.combinedSpeedAndRedLight, .device, 49.5933, 17.2530),
                (.averageSpeed, .sectionStart, 49.5920, 17.2470),
                (.averageSpeed, .sectionEnd, 49.5895, 17.2480)
            ]
            let markers = fixtures.enumerated().compactMap { index, fixture -> RadarEnforcementMarker? in
                let (kind, role, latitude, longitude) = fixture
                guard let point = GeoPoint(latitude: latitude, longitude: longitude),
                      request.bounds.contains(point) else { return nil }
                return RadarEnforcementMarker(id: "fixture-radar-\(index)", kind: kind, role: role, point: point,
                    limit: role == .device && kind != .redLight ? .kilometers(50) : nil,
                    directionDegrees: nil, directionRaw: nil, osmType: "fixture",
                    osmID: Int64(index), relationID: nil, sourceUpdatedAt: now,
                    evidence: role == .device ? .mappedNode : .sectionBoundary, sectionLength: nil)
            }
            return RadarFetchResult(markers: markers, osmBase: now, fetchedAt: now,
                                    receivedElements: markers.count, parsedCandidates: markers.count,
                                    deduplicatedCount: 0, rejectedCount: 0, source: "Test fixture")
        }

        func cachedBytes() async -> Int { 0 }
        func clear() async {}
    }

    static func transitService() -> TransitousService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [TransitProtocol.self]
        return TransitousService(session: URLSession(configuration: configuration))
    }

    private final class TransitProtocol: URLProtocol {
        private static let boardTime = Date()

        override class func canInit(with request: URLRequest) -> Bool { true }
        override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
        override func stopLoading() {}

        override func startLoading() {
            guard let url = request.url else { return }
            let formatter = ISO8601DateFormatter()
            let scheduled = formatter.string(from: Self.boardTime.addingTimeInterval(300))
            let predicted = formatter.string(from: Self.boardTime.addingTimeInterval(480))
            let arrival = formatter.string(from: Self.boardTime.addingTimeInterval(1_200))
            let stop = """
                {"stopId":"fixture-station","name":"Fixture Central","lat":49.5942,"lon":17.2506,"tz":"Europe/Prague","modes":["TRAM"]}
                """
            let boarding = """
                {"stopId":"fixture-station","name":"Fixture Central","lat":49.5942,"lon":17.2506,"tz":"Europe/Prague","track":"2","scheduledDeparture":"\(scheduled)","departure":"\(predicted)","departureTimestampReason":"PREDICTED"}
                """
            let end = """
                {"stopId":"fixture-terminus","name":"Fixture Terminus","lat":49.5992,"lon":17.2586,"tz":"Europe/Prague","scheduledArrival":"\(arrival)"}
                """
            let body: String
            let status: Int
            switch url.path {
            case "/api/v6/map/stops":
                body = "[\(stop)]"
                status = 200
            case "/api/v6/stoptimes":
                body = """
                    {"stopTimes":[{"place":\(boarding),"tripId":"fixture-trip","routeId":"fixture-route","mode":"TRAM","routeShortName":"T2","headsign":"Fixture Terminus","realTime":true}]}
                    """
                status = 200
            case "/api/v6/stop":
                body = """
                    {"place":\(stop),"routes":[{"routeId":"fixture-route","routeShortName":"T2","mode":"TRAM","agencyName":"Fixture Transit"}]}
                    """
                status = 200
            case "/api/v6/trip":
                body = """
                    {"legs":[{"tripId":"fixture-trip","mode":"TRAM","routeShortName":"T2","agencyName":"Fixture Transit","from":\(boarding),"to":\(end),"intermediateStops":[],"cancelled":false}]}
                    """
                status = 200
            default:
                body = "{}"
                status = 404
            }
            guard let response = HTTPURLResponse(url: url, statusCode: status,
                                                 httpVersion: "HTTP/1.1",
                                                 headerFields: ["Content-Type": "application/json"]) else { return }
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        }
    }
}
#endif
