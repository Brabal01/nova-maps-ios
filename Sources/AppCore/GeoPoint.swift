import CoreLocation
import Foundation

struct GeoPoint: Codable, Equatable, Sendable {
    let latitude: Double
    let longitude: Double

    init?(latitude: Double, longitude: Double) {
        guard latitude.isFinite, longitude.isFinite,
              (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.latitude = latitude
        self.longitude = longitude
    }

    init?(coordinate: CLLocationCoordinate2D) {
        self.init(latitude: coordinate.latitude, longitude: coordinate.longitude)
    }

    private enum CodingKeys: String, CodingKey {
        case latitude, longitude
    }

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let latitude = try container.decode(Double.self, forKey: .latitude)
        let longitude = try container.decode(Double.self, forKey: .longitude)
        guard let point = GeoPoint(latitude: latitude, longitude: longitude) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                    debugDescription: "Invalid geographic coordinates"))
        }
        self = point
    }

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var copyText: String {
        String(format: "%.6f, %.6f", locale: Locale(identifier: "en_US_POSIX"), latitude, longitude)
    }

    func displayText(locale: Locale) -> String {
        let format = FloatingPointFormatStyle<Double>.number
            .precision(.fractionLength(6))
            .grouping(.never)
            .locale(locale)
        return "\(latitude.formatted(format)) · \(longitude.formatted(format))"
    }

    static func parse(_ text: String) -> GeoPoint? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "−", with: "-")
        let parts: [String]
        if text.contains(";") {
            parts = text.components(separatedBy: ";")
                .map { $0.replacingOccurrences(of: ",", with: ".") }
        } else if text.range(of: #"^\S+\s+\S+$"#, options: .regularExpression) != nil,
                  !text.contains(", ") {
            parts = text.components(separatedBy: .whitespacesAndNewlines)
                .filter { !$0.isEmpty }
                .map { $0.replacingOccurrences(of: ",", with: ".") }
        } else {
            parts = text.components(separatedBy: ",")
        }
        let numbers = parts.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        guard numbers.count == 2,
              numbers.allSatisfy({ $0.range(of: #"^[+-]?\d+(\.\d+)?$"#, options: .regularExpression) != nil }),
              let latitude = Double(numbers[0]), let longitude = Double(numbers[1]) else { return nil }
        return GeoPoint(latitude: latitude, longitude: longitude)
    }

    func distance(to other: GeoPoint) -> CLLocationDistance {
        CLLocation(latitude: latitude, longitude: longitude)
            .distance(from: CLLocation(latitude: other.latitude, longitude: other.longitude))
    }
}
