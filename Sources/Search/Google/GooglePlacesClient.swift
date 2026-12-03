import Foundation
import OSLog

/// One place record extracted from a Google Maps map-search response.
/// Only fields that were actually present in the response are populated.
struct GooglePlaceRecord: Sendable, Hashable {
    let name: String
    let subtitle: String?
    let latitude: Double
    let longitude: Double
    let featureID: String?
    let placeID: String?
    let category: String?
    let rating: Double?
    let reviewCount: Int?
    let website: String?
    let phone: String?
    let openStatus: String?
}

enum GooglePlacesAvailability: String, Sendable {
    case unknown
    case available
    case unavailable
    case restricted
}

enum GooglePlacesError: Error, Equatable {
    case restricted
    case malformedResponse
    case rateLimited
    case transport
    case empty
}

/// Minimal, clean-room HTTP client for the public Google Maps web search interface.
///
/// This deliberately does **not** reuse the GPL client code from Kite Maps or Vela Maps: the
/// request parameter below is a compact form derived from observed request/response behaviour, and
/// the parser works on shape rather than on positional field constants copied from those projects.
///
/// It never fabricates consent cookies, never bypasses a consent wall, CAPTCHA or authentication,
/// and treats any such page as `restricted`.
actor GooglePlacesClient {
    struct Configuration: Sendable {
        var languageCode: String = "cs"
        var regionCode: String = "CZ"
        var timeout: TimeInterval = 12
        var minimumRequestInterval: TimeInterval = 0.45
        var maximumSpanMeters: Double = 400_000
        var circuitBreakerThreshold = 3
        var circuitBreakerCooldown: TimeInterval = 60
    }

    private let configuration: Configuration
    private let session: URLSession
    private var lastRequestAt = Date.distantPast
    private var consecutiveFailures = 0
    private var blockedUntil: Date?
    private(set) var availability: GooglePlacesAvailability = .unknown
    private(set) var lastOutcome: String?

    init(configuration: Configuration = Configuration()) {
        self.configuration = configuration
        let sessionConfiguration = URLSessionConfiguration.ephemeral
        sessionConfiguration.timeoutIntervalForRequest = configuration.timeout
        sessionConfiguration.timeoutIntervalForResource = configuration.timeout
        sessionConfiguration.httpCookieStorage = nil
        sessionConfiguration.httpShouldSetCookies = false
        sessionConfiguration.requestCachePolicy = .reloadIgnoringLocalCacheData
        sessionConfiguration.urlCache = nil
        session = URLSession(configuration: sessionConfiguration)
    }

    func search(query: String, near: GeoPoint, spanMeters: Double) async throws -> [GooglePlaceRecord] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw GooglePlacesError.empty }
        return try await perform(parameter: Self.searchParameter(query: trimmed, center: near, spanMeters: spanMeters))
    }

    // MARK: - Transport

    private func perform(parameter: String) async throws -> [GooglePlaceRecord] {
        try await waitForSlot()

        var components = URLComponents()
        components.scheme = "https"
        components.host = "www.google.com"
        components.path = "/search"
        components.queryItems = [
            URLQueryItem(name: "tbm", value: "map"),
            URLQueryItem(name: "authuser", value: "0"),
            URLQueryItem(name: "hl", value: configuration.languageCode),
            URLQueryItem(name: "gl", value: configuration.regionCode),
            URLQueryItem(name: "q", value: Self.queryValue(fromParameter: parameter)),
            URLQueryItem(name: "pb", value: parameter)
        ]
        guard let url = components.url else { throw GooglePlacesError.malformedResponse }

        var request = URLRequest(url: url)
        request.timeoutInterval = configuration.timeout
        request.httpMethod = "GET"
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("\(configuration.languageCode)-\(configuration.regionCode),\(configuration.languageCode);q=0.9,en;q=0.8",
                         forHTTPHeaderField: "Accept-Language")
        request.setValue("https://www.google.com/", forHTTPHeaderField: "Referer")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            recordFailure(.transport)
            throw GooglePlacesError.transport
        }
        guard let http = response as? HTTPURLResponse else {
            recordFailure(.transport)
            throw GooglePlacesError.transport
        }
        try classify(http: http, data: data)

        let records = GooglePlacesParser.records(from: data)
        guard !records.isEmpty else {
            recordFailure(.empty)
            throw GooglePlacesError.empty
        }
        consecutiveFailures = 0
        availability = .available
        lastOutcome = "ok:\(records.count)"
        return records
    }

    private func classify(http: HTTPURLResponse, data: Data) throws {
        switch http.statusCode {
        case 200:
            break
        case 429:
            recordFailure(.rateLimited)
            throw GooglePlacesError.rateLimited
        case 401, 403:
            recordFailure(.restricted)
            throw GooglePlacesError.restricted
        default:
            recordFailure(.transport)
            throw GooglePlacesError.transport
        }

        // A consent wall, CAPTCHA or HTML error page must never be parsed as data and must never be
        // bypassed. The provider simply becomes unavailable and the caller falls back.
        let prefix = String(decoding: data.prefix(512), as: UTF8.self).lowercased()
        if prefix.contains("<!doctype") || prefix.contains("<html") ||
            prefix.contains("consent.google") || prefix.contains("unusual traffic") ||
            prefix.contains("recaptcha") || prefix.contains("captcha") {
            recordFailure(.restricted)
            throw GooglePlacesError.restricted
        }
    }

    private func waitForSlot() async throws {
        if let blockedUntil, blockedUntil > Date() {
            throw GooglePlacesError.rateLimited
        }
        let elapsed = Date().timeIntervalSince(lastRequestAt)
        let remaining = configuration.minimumRequestInterval - elapsed
        if remaining > 0 {
            let nanoseconds = UInt64(min(remaining, 2) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
        }
        lastRequestAt = Date()
    }

    private func recordFailure(_ error: GooglePlacesError) {
        consecutiveFailures += 1
        lastOutcome = "error:\(error)"
        if error == .restricted {
            availability = .restricted
        } else {
            availability = .unavailable
        }
        if consecutiveFailures >= configuration.circuitBreakerThreshold {
            blockedUntil = Date().addingTimeInterval(configuration.circuitBreakerCooldown)
            consecutiveFailures = 0
        }
    }

    // MARK: - Request parameter

    /// Compact search parameter built independently from the observed interface.
    /// The `!1s` field carries the query; `!1d/!2d/!3d` carry the map span and centre.
    static func searchParameter(query: String, center: GeoPoint, spanMeters: Double) -> String {
        let span = spanMeters.isFinite ? min(max(spanMeters, 1_000), 400_000) : 25_000
        let sanitized = query.replacingOccurrences(of: "!", with: " ")
        return "!1s\(sanitized)"
            + "!4m8!1m3!1d\(number(span))!2d\(number(center.longitude))!3d\(number(center.latitude))"
            + "!3m2!1i1024!2i768!4f13.1!7i20!10b1"
    }

    private static func queryValue(fromParameter parameter: String) -> String {
        guard let start = parameter.range(of: "!1s"),
              let end = parameter.range(of: "!4m8", range: start.upperBound..<parameter.endIndex) else {
            return ""
        }
        return String(parameter[start.upperBound..<end.lowerBound])
    }

    private static func number(_ value: Double) -> String {
        guard value.isFinite else { return "0" }
        return String(format: "%.6f", locale: Locale(identifier: "en_US_POSIX"), value)
    }
}
