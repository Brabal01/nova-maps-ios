import Foundation
import OSLog

/// One place record extracted from a Google Maps map-search response.
/// Only fields that were actually present in the response are populated.
/// The model is deliberately provider-typed: Google metadata never enters `MKMapItem` or an
/// Apple/Photon record, and it is never written to disk.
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
    let description: String?
    let priceLevel: String?
    let openingHours: GoogleOpeningHours?
    let accessibility: [String]
    let amenities: [String]
    let photoURL: URL?
    /// Decimal low half of the feature identifier, the value Google's `?cid=` page uses.
    let cid: String?

    init(
        name: String,
        subtitle: String?,
        latitude: Double,
        longitude: Double,
        featureID: String?,
        placeID: String?,
        category: String?,
        rating: Double?,
        reviewCount: Int?,
        website: String?,
        phone: String?,
        openStatus: String?,
        description: String? = nil,
        priceLevel: String? = nil,
        openingHours: GoogleOpeningHours? = nil,
        accessibility: [String] = [],
        amenities: [String] = [],
        photoURL: URL? = nil,
        cid: String? = nil
    ) {
        self.name = name
        self.subtitle = subtitle
        self.latitude = latitude
        self.longitude = longitude
        self.featureID = featureID
        self.placeID = placeID
        self.category = category
        self.rating = rating
        self.reviewCount = reviewCount
        self.website = website
        self.phone = phone
        self.openStatus = openStatus
        self.description = description
        self.priceLevel = priceLevel
        self.openingHours = openingHours
        self.accessibility = accessibility
        self.amenities = amenities
        self.photoURL = photoURL
        self.cid = cid
    }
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

/// Sanitised, bounded counters for diagnostics. No queries, coordinates or payload content.
struct GooglePlacesDiagnostics: Equatable, Sendable, Encodable {
    var searchRequests = 0
    var searchSuccesses = 0
    var searchEmpty = 0
    var searchRestricted = 0
    var transportFailures = 0
    var parserFailures = 0
    var recordsParsed = 0
    var resultsConverted = 0
    var photoRequests = 0
    var photoSuccesses = 0
    var photoFailures = 0
    var detailsUnavailableReason: String?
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
    private(set) var diagnostics = GooglePlacesDiagnostics()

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
        diagnostics.searchRequests += 1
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
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("*/*", forHTTPHeaderField: "Accept")
        request.setValue("\(configuration.languageCode)-\(configuration.regionCode),\(configuration.languageCode);q=0.9,en;q=0.8",
                         forHTTPHeaderField: "Accept-Language")
        request.setValue("https://www.google.com/", forHTTPHeaderField: "Referer")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            diagnostics.transportFailures += 1
            recordFailure(.transport)
            throw GooglePlacesError.transport
        }
        guard let http = response as? HTTPURLResponse else {
            diagnostics.transportFailures += 1
            recordFailure(.transport)
            throw GooglePlacesError.transport
        }
        try classify(http: http, data: data)

        let records = GooglePlacesParser.records(from: data)
        guard !records.isEmpty else {
            diagnostics.parserFailures += 1
            diagnostics.searchEmpty += 1
            recordFailure(.empty)
            throw GooglePlacesError.empty
        }
        diagnostics.searchSuccesses += 1
        diagnostics.recordsParsed += records.count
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
            diagnostics.searchRestricted += 1
            recordFailure(.restricted)
            throw GooglePlacesError.restricted
        default:
            diagnostics.transportFailures += 1
            recordFailure(.transport)
            throw GooglePlacesError.transport
        }

        // A consent wall, CAPTCHA or HTML error page must never be parsed as data and must never be
        // bypassed. The provider simply becomes unavailable and the caller falls back.
        let prefix = String(decoding: data.prefix(512), as: UTF8.self).lowercased()
        if prefix.contains("<!doctype") || prefix.contains("<html") ||
            prefix.contains("consent.google") || prefix.contains("unusual traffic") ||
            prefix.contains("recaptcha") || prefix.contains("captcha") {
            diagnostics.searchRestricted += 1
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

    // MARK: - Place photo gallery

    /// Fetches one page of a place's photographs from the same public gallery RPC the Maps web
    /// client uses. No account, key, cookie or fabricated consent is involved; a restricted or
    /// unsupported answer makes only the photo section unavailable.
    func photos(featureID: String, count: Int = 50, cursor: String? = nil) async throws -> GooglePhotoPage {
        let trimmed = featureID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw GooglePlacesError.malformedResponse }
        try await waitForSlot()
        diagnostics.photoRequests += 1

        let parameter = Self.photosParameter(featureID: trimmed, count: count, cursor: cursor)
        let form: [[[Any]]] = [[["hspqX", parameter, NSNull(), "generic"]]]
        guard let body = try? JSONSerialization.data(withJSONObject: form) else {
            diagnostics.photoFailures += 1
            throw GooglePlacesError.malformedResponse
        }
        let json = String(decoding: body, as: UTF8.self)
        guard var components = URLComponents(string: "https://www.google.com/maps/_/MapsWizUi/data/batchexecute") else {
            throw GooglePlacesError.malformedResponse
        }
        components.queryItems = [
            URLQueryItem(name: "rpcids", value: "hspqX"),
            URLQueryItem(name: "source-path", value: "/maps"),
            URLQueryItem(name: "hl", value: configuration.languageCode),
            URLQueryItem(name: "gl", value: configuration.regionCode),
            URLQueryItem(name: "_reqid", value: String(Int.random(in: 1_000...9_999))),
            URLQueryItem(name: "rt", value: "c")
        ]
        guard let url = components.url,
              let encoded = json.addingPercentEncoding(withAllowedCharacters: Self.formAllowed) else {
            throw GooglePlacesError.malformedResponse
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = configuration.timeout
        request.httpBody = Data("f.req=\(encoded)".utf8)
        request.setValue("application/x-www-form-urlencoded;charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.setValue("1", forHTTPHeaderField: "X-Same-Domain")
        request.setValue("CAE=", forHTTPHeaderField: "x-maps-diversion-context-bin")
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.google.com", forHTTPHeaderField: "Origin")
        request.setValue("https://www.google.com/maps/", forHTTPHeaderField: "Referer")
        request.setValue("*/*", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            diagnostics.photoFailures += 1
            throw GooglePlacesError.transport
        }
        guard let http = response as? HTTPURLResponse else {
            diagnostics.photoFailures += 1
            throw GooglePlacesError.transport
        }
        if http.statusCode == 429 {
            diagnostics.photoFailures += 1
            throw GooglePlacesError.rateLimited
        }
        guard http.statusCode == 200 else {
            diagnostics.photoFailures += 1
            throw (http.statusCode == 401 || http.statusCode == 403) ? GooglePlacesError.restricted : GooglePlacesError.transport
        }
        let prefix = String(decoding: data.prefix(512), as: UTF8.self).lowercased()
        if prefix.contains("<!doctype") || prefix.contains("<html") || prefix.contains("consent.google") {
            diagnostics.photoFailures += 1
            throw GooglePlacesError.restricted
        }
        guard let page = Self.parsePhotoResponse(data) else {
            diagnostics.photoFailures += 1
            diagnostics.detailsUnavailableReason = "gallery-response-unsupported"
            throw GooglePlacesError.malformedResponse
        }
        diagnostics.photoSuccesses += 1
        lastOutcome = "photos:\(page.photos.count)"
        return page
    }

    /// `[2,null,["{FID}",...,0],null,[null,[1200,1000],[null,{COUNT},{CURSOR},null,1],...,0],...]`
    static func photosParameter(featureID: String, count: Int, cursor: String?) -> String {
        let clamped = min(max(count, 1), 100)
        let cursorValue = cursor.map { "\"\(escapeJSON($0))\"" } ?? "null"
        let fid = escapeJSON(featureID)
        return "[2,null,[\"\(fid)\",null,null,null,null,null,null,null,0],null,"
            + "[null,[1200,1000],[null,\(clamped),\(cursorValue),null,1],null,null,null,"
            + "[[[1,0,3],[2,1,2],[2,0,3],[8,0,3],[10,0,3],[10,1,2],[10,0,4],[9,1,2]],1],null,0],"
            + "null,null,null,null,null,null,null,null,null,null,[null,1,null,1]]"
    }

    static func parsePhotoResponse(_ data: Data) -> GooglePhotoPage? {
        guard let payload = photoPayload(from: data) else { return nil }
        return parsePhotoPayload(payload)
    }

    /// The reply is `)]}'` followed by length-prefixed JSON chunks. The gallery data row is
    /// `["wrb.fr","hspqX","<payload>",...]`.
    static func photoPayload(from data: Data) -> String? {
        let text = String(decoding: data, as: UTF8.self)
        for line in text.split(whereSeparator: { $0.isNewline }) {
            let trimmed = String(line).trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("["),
                  let lineData = trimmed.data(using: .utf8),
                  let chunk = try? JSONSerialization.jsonObject(with: lineData, options: [.fragmentsAllowed]),
                  let rows = chunk as? [Any] else { continue }
            for row in rows {
                guard let values = row as? [Any], values.count >= 3,
                      let kind = values[0] as? String, kind == "wrb.fr",
                      let rpc = values[1] as? String, rpc == "hspqX",
                      let payload = values[2] as? String else { continue }
                return payload
            }
        }
        return nil
    }

    static func parsePhotoPayload(_ payload: String) -> GooglePhotoPage? {
        guard let data = payload.data(using: .utf8),
              let root = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed]),
              let values = root as? [Any] else { return nil }
        let rawPhotos = (values.first as? [Any]) ?? []
        var photos: [GooglePhoto] = []
        for raw in rawPhotos {
            guard let entry = raw as? [Any], entry.count > 6,
                  let urlBlock = entry[6] as? [Any],
                  let rawURL = urlBlock.first as? String,
                  rawURL.contains("googleusercontent.com/"),
                  let url = URL(string: rawURL), url.scheme?.lowercased() == "https" else { continue }
            let identifier = (entry.first as? String) ?? url.absoluteString
            let captured = photoDate(entry)
            photos.append(GooglePhoto(id: identifier, url: url, capturedAt: captured, author: nil))
        }
        let cursor = values.count > 5 ? values[5] as? String : nil
        return GooglePhotoPage(photos: photos, nextCursor: cursor?.isEmpty == true ? nil : cursor)
    }

    private static func photoDate(_ entry: [Any]) -> Date? {
        guard let meta = entry.count > 21 ? entry[21] as? [Any] : nil,
              let dateBlock = meta.count > 6 ? meta[6] as? [Any] : nil,
              let parts = dateBlock.count > 8 ? dateBlock[8] as? [Any] : nil,
              parts.count >= 3,
              let year = intValue(parts[0]), let month = intValue(parts[1]), let day = intValue(parts[2]) else {
            return nil
        }
        var components = DateComponents()
        components.year = year
        components.month = month
        components.day = day
        components.hour = parts.count > 3 ? intValue(parts[3]) : 0
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        return calendar.date(from: components)
    }

    private static func intValue(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, String(cString: number.objCType) != "c",
              String(cString: number.objCType) != "B" else { return nil }
        let double = number.doubleValue
        guard double.isFinite, double == double.rounded() else { return nil }
        return Int(double)
    }

    private static func escapeJSON(_ value: String) -> String {
        value
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: " ")
    }

    private static let formAllowed: CharacterSet = {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&+=?#")
        return allowed
    }()

    static let userAgent = "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/18.0 Mobile/15E148 Safari/604.1"
}
