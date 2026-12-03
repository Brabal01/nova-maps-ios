import Foundation

/// Shape-based parser for Google Maps map-search responses.
///
/// Google does not publish this response format and its field positions change. Rather than pinning
/// integer offsets copied from another project, each place is recognised by structure: an array that
/// directly contains a feature identifier, a human-readable name and a valid latitude/longitude pair.
/// Unknown or missing fields stay `nil` — nothing is invented.
enum GooglePlacesParser {
    static func records(from data: Data) -> [GooglePlaceRecord] {
        guard let root = decode(data) else { return [] }
        var arrays: [[Any]] = []
        collect(from: root, into: &arrays)

        var seen = Set<String>()
        var records: [GooglePlaceRecord] = []
        for array in arrays {
            guard let record = makeRecord(array) else { continue }
            let key = record.featureID ?? "\(record.name)|\(record.latitude)|\(record.longitude)"
            if seen.insert(key).inserted { records.append(record) }
        }
        return records
    }

    // MARK: - Decoding

    private static func decode(_ data: Data) -> Any? {
        guard !data.isEmpty else { return nil }
        // The payload is JSON prefixed with an anti-JSON-hijacking guard such as `)]}'`.
        guard let start = data.firstIndex(where: { $0 == UInt8(ascii: "[") || $0 == UInt8(ascii: "{") }) else {
            return nil
        }
        let json = data[start...]
        return try? JSONSerialization.jsonObject(with: Data(json), options: [.fragmentsAllowed])
    }

    // MARK: - Tree walk

    private static func collect(from node: Any, into output: inout [[Any]]) {
        guard let array = node as? [Any] else { return }
        if makeRecord(array) != nil {
            output.append(array)
            return
        }
        for element in array {
            collect(from: element, into: &output)
        }
    }

    // MARK: - Record recognition

    private static func makeRecord(_ array: [Any]) -> GooglePlaceRecord? {
        guard let featureIndex = array.firstIndex(where: { ($0 as? String).map(isFeatureID) == true }),
              let featureID = array[featureIndex] as? String,
              let name = name(in: array, after: featureIndex),
              let coordinate = coordinate(in: array) else { return nil }

        let strings = allStrings(in: array)
        let placeID = strings.lazy.compactMap { placeID(from: $0) }.first
        let website = strings.first { value in
            value.hasPrefix("https://") && !value.contains("google.") && !value.contains("googleusercontent")
        }
        let address = address(in: array, name: name)
        let rating = rating(in: array)
        let category = category(in: array, name: name)
        let openStatus = strings.first { value in
            let lower = value.lowercased()
            return lower.hasPrefix("otevřeno") || lower.hasPrefix("zavřeno")
                || lower.hasPrefix("open") || lower.hasPrefix("closed") || lower.hasPrefix("opens") || lower.hasPrefix("closes")
        }

        let subtitle = address ?? strings.first { value in
            value.count > name.count + 4 && value.hasPrefix(name + ",")
        }?.replacingOccurrences(of: name + ", ", with: "")

        return GooglePlaceRecord(
            name: name,
            subtitle: subtitle,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            featureID: featureID,
            placeID: placeID,
            category: category,
            rating: rating?.rating,
            reviewCount: rating?.count,
            website: website,
            phone: nil,
            openStatus: openStatus
        )
    }

    private static func isFeatureID(_ value: String) -> Bool {
        guard value.count >= 7, value.hasPrefix("0x") else { return false }
        let parts = value.split(separator: ":")
        return parts.count == 2 && parts.allSatisfy { $0.hasPrefix("0x") }
    }

    private static func name(in array: [Any], after index: Int) -> String? {
        guard index + 1 < array.count else { return nil }
        for element in array[(index + 1)...] {
            guard let value = element as? String else { continue }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.count <= 160 else { continue }
            guard !isFeatureID(trimmed), !trimmed.hasPrefix("http"), !trimmed.hasPrefix("0x") else { continue }
            return trimmed
        }
        return nil
    }

    private static func coordinate(in array: [Any]) -> (latitude: Double, longitude: Double)? {
        for element in array {
            guard let pair = element as? [Any], pair.count >= 4,
                  let latitude = double(pair[pair.count - 2]),
                  let longitude = double(pair[pair.count - 1]),
                  abs(latitude) <= 90, abs(longitude) <= 180,
                  !(latitude == 0 && longitude == 0) else { continue }
            return (latitude, longitude)
        }
        return nil
    }

    private static func address(in array: [Any], name: String) -> String? {
        for element in array {
            guard let parts = element as? [Any], parts.count == 2,
                  let street = parts[0] as? String, let locality = parts[1] as? String else { continue }
            let trimmedStreet = street.trimmingCharacters(in: .whitespacesAndNewlines)
            let trimmedLocality = locality.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedStreet.isEmpty, !trimmedLocality.isEmpty,
                  trimmedStreet != name, trimmedLocality != name,
                  trimmedStreet.count <= 120, trimmedLocality.count <= 120,
                  trimmedStreet.contains(where: \.isNumber) || trimmedLocality.contains(where: \.isNumber)
            else { continue }
            return "\(trimmedStreet), \(trimmedLocality)"
        }
        return nil
    }

    private static func rating(in array: [Any]) -> (rating: Double, count: Int)? {
        for element in array {
            guard let values = element as? [Any], values.count >= 5,
                  let count = int(values[values.count - 1]),
                  let score = double(values[values.count - 2]),
                  count >= 1, score >= 0, score <= 5 else { continue }
            return (score, count)
        }
        return nil
    }

    private static func category(in array: [Any], name: String) -> String? {
        for element in array {
            guard let values = element as? [Any], values.count == 1,
                  let value = values[0] as? String else { continue }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed != name, !trimmed.hasPrefix("http") else { continue }
            return trimmed
        }
        return nil
    }

    private static func placeID(from value: String) -> String? {
        guard let range = value.range(of: "placeid=") else { return nil }
        let tail = value[range.upperBound...]
        let candidate = tail.prefix { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }
        return candidate.count >= 10 ? String(candidate) : nil
    }

    private static func allStrings(in node: Any) -> [String] {
        if let value = node as? String { return [value] }
        guard let array = node as? [Any] else { return [] }
        return array.flatMap { allStrings(in: $0) }
    }

    // MARK: - Numeric helpers

    private static func double(_ value: Any?) -> Double? {
        guard let number = value as? NSNumber, !isBoolean(number) else { return nil }
        let result = number.doubleValue
        return result.isFinite ? result : nil
    }

    private static func int(_ value: Any?) -> Int? {
        guard let number = value as? NSNumber, !isBoolean(number) else { return nil }
        let result = number.doubleValue
        guard result.isFinite, result == result.rounded(),
              abs(result) <= Double(Int.max) else { return nil }
        return Int(result)
    }

    /// JSON booleans bridge to `NSNumber` as well; they must never be read as coordinates or counts.
    private static func isBoolean(_ number: NSNumber) -> Bool {
        let type = String(cString: number.objCType)
        return type == "c" || type == "B"
    }
}
