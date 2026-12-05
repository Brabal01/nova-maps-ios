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
