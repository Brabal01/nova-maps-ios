import Foundation

enum TransitousHTTP {
    static let baseURL = URL(string: "https://api.transitous.org/api/v6")!
    static let sourcesURL = URL(string: "https://transitous.org/sources/")!

    static func request(to url: URL) -> URLRequest {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.0.0"
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.setValue("NovaMaps-iOS/\(version) (https://github.com/Brabal01/nova-maps-ios/issues)",
                         forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    static func retryDelay(from response: HTTPURLResponse) -> TimeInterval {
        guard let value = response.value(forHTTPHeaderField: "Retry-After"),
              let seconds = TimeInterval(value), seconds.isFinite else { return 60 }
        return max(60, seconds)
    }

    static func date(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: raw) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.date(from: raw)
    }
}

/// Shared per-host coordinator for all Transitous/MOTIS endpoints (TRANSIT-003):
/// enforces a unified Retry-After backoff, per-endpoint request budget, and in-flight
/// request coalescing for identical URLs.
actor TransitousRequestCoordinator {
    enum EndpointKind: Sendable {
        case plan
        case metadata
    }

    enum CoordinatorError: Error, Equatable, Sendable {
        case throttled
        case offline
        case httpError(Int)
        case unavailable
    }

    static let shared = TransitousRequestCoordinator()

    private let clock: @Sendable () -> Date
    private var resumeAfterThrottle = Date.distantPast
    private var planRequestTimestamps: [Date] = []
    private var nextPlanRequest = Date.distantPast
    private var inFlight: [String: Task<(Data, HTTPURLResponse?), Error>] = [:]

    init(clock: @escaping @Sendable () -> Date = { Date() }) {
        self.clock = clock
    }

    func isThrottled(at now: Date? = nil) -> Bool {
        (now ?? clock()) < resumeAfterThrottle
    }

    func fetch(
        url: URL,
        kind: EndpointKind,
        using session: URLSession
    ) async throws -> (Data, HTTPURLResponse?) {
        try Task.checkCancellation()
        let key = url.absoluteString
        if let existing = inFlight[key] {
            return try await existing.value
        }

        let now = clock()
        guard now >= resumeAfterThrottle else {
            throw CoordinatorError.throttled
        }

        if kind == .plan {
            planRequestTimestamps.removeAll { now.timeIntervalSince($0) >= 3_600 }
            let lastQuarterHour = planRequestTimestamps.filter { now.timeIntervalSince($0) < 900 }
            guard now >= nextPlanRequest, lastQuarterHour.count < 12, planRequestTimestamps.count < 24 else {
                throw CoordinatorError.throttled
            }
            planRequestTimestamps.append(now)
            nextPlanRequest = now.addingTimeInterval(2)
        }

        let request = TransitousHTTP.request(to: url)
        let task = Task<(Data, HTTPURLResponse?), Error> {
            let (data, response) = try await session.data(for: request)
            return (data, response as? HTTPURLResponse)
        }
        inFlight[key] = task
        defer { inFlight[key] = nil }

        do {
            let (data, http) = try await task.value
            try Task.checkCancellation()
            if let http {
                if http.statusCode == 429 {
                    let retryAt = clock().addingTimeInterval(TransitousHTTP.retryDelay(from: http))
                    resumeAfterThrottle = max(resumeAfterThrottle, retryAt)
                    throw CoordinatorError.throttled
                }
                guard (200...299).contains(http.statusCode) else {
                    throw CoordinatorError.httpError(http.statusCode)
                }
            }
            return (data, http)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as CoordinatorError {
            throw error
        } catch {
            let ns = error as NSError
            if ns.domain == NSURLErrorDomain && [
                NSURLErrorNotConnectedToInternet, NSURLErrorNetworkConnectionLost
            ].contains(ns.code) {
                throw CoordinatorError.offline
            }
            throw CoordinatorError.unavailable
        }
    }
}
