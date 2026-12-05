import Foundation

#if DEBUG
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
        let phone = phone(in: array)
        let hours = openingHours(in: array, status: openStatus, allStrings: strings)
        let description = description(in: array)
        let accessibilityAndAmenities = features(in: array)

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
            phone: phone,
            openStatus: openStatus,
            description: description,
            priceLevel: priceLevel(in: strings),
            openingHours: hours,
            accessibility: accessibilityAndAmenities.accessibility,
            amenities: accessibilityAndAmenities.amenities,
            photoURL: photoURL(in: strings),
            cid: cid(fromFeatureID: featureID)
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
            guard let pair = element as? [Any], (3...6).contains(pair.count),
                  (pair.first as? NSNull) != nil,
                  !pair.contains(where: { $0 is [Any] }),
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
            guard let values = element as? [Any], values.count >= 8,
                  let count = int(values[values.count - 1]),
                  let score = double(values[values.count - 2]),
                  count >= 1, score > 0, score <= 5 else { continue }
            return (score, count)
        }
        return nil
    }

    /// Google serves the phone numbers as `[national, [[national, 1], [international, 2]], ..., "tel:..."]`.
    /// Only a structurally valid phone block is accepted; "tel:" links alone are not used as a number.
    private static func phone(in array: [Any]) -> String? {
        for element in array {
            guard let group = element as? [Any],
                  let block = group.first as? [Any],
                  block.count >= 2,
                  let primitive = block.first as? String,
                  primitive.contains(where: \.isNumber),
                  primitive.count <= 30,
                  let variants = block[1] as? [Any] else { continue }
            var numbers: [String] = []
            for variant in variants {
                guard let pair = variant as? [Any], let value = pair.first as? String else { continue }
                let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.contains(where: \.isNumber), trimmed.count <= 30 else { continue }
                numbers.append(trimmed)
            }
            if let international = numbers.first(where: { $0.hasPrefix("+") }) { return international }
            if let national = numbers.first { return national }
        }
        return nil
    }

    /// Weekly opening hours live in a block whose first element is a list of
    /// `[localised day name, ISO weekday, date, [[time range]], ...]` entries.
    private static func openingHours(in array: [Any], status: String?,
                                     allStrings: [String]) -> GoogleOpeningHours? {
        for element in array {
            guard let group = element as? [Any], group.count >= 2,
                  let rawDays = group.first as? [Any], rawDays.count >= 5 else { continue }
            var days: [GoogleOpeningHours.Day] = []
            for rawDay in rawDays {
                guard let entry = rawDay as? [Any], entry.count >= 4,
                      let name = entry.first as? String, name.count <= 32,
                      let weekday = int(entry[1]), (1...7).contains(weekday),
                      let rawRanges = entry[3] as? [Any] else { continue }
                let ranges = rawRanges.compactMap { $0 as? [Any] }
                    .compactMap { $0.first as? String }
                    .filter { GoogleOpeningHours.parseRange($0) != nil }
                days.append(.init(weekday: weekday, name: name, ranges: ranges))
            }
            let uniqueWeekdays = Set(days.map(\.weekday))
            guard uniqueWeekdays.count >= 5 else { continue }
            let timeZone = allStrings.first { value in
                value.contains("/") && !value.hasPrefix("http") && TimeZone(identifier: value) != nil
            }
            return GoogleOpeningHours(days: days, timeZoneID: timeZone, statusText: status)
        }
        return nil
    }

    /// Editorial description block: `[ [text], [report URLs] ]` with a long, non-URL first string.
    private static func description(in array: [Any]) -> String? {
        for element in array {
            guard let group = element as? [Any], group.count >= 2,
                  let textBlock = group.first as? [Any],
                  let text = textBlock.first as? String else { continue }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard trimmed.count >= 60, trimmed.count <= 1_200, !trimmed.hasPrefix("http") else { continue }
            let isEditorial = (group[1] as? [Any])?.contains { value in
                (value as? String)?.contains("google.com/local/content") == true
            } ?? false
            guard isEditorial else { continue }
            return trimmed
        }
        return nil
    }

    /// `/geo/type/...` feature blocks carry accessibility and amenity labels.
    /// They sit inside a feature group, so nested arrays are scanned as well.
    private static func features(in array: [Any]) -> (accessibility: [String], amenities: [String]) {
        var accessibility: [String] = []
        var amenities: [String] = []
        for block in featureBlocks(in: array) {
            guard let path = block[0] as? String, let label = block[1] as? String else { continue }
            let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.count <= 80 else { continue }
            if path.contains("wheelchair") || path.contains("accessible") {
                if !accessibility.contains(trimmed) { accessibility.append(trimmed) }
            } else if !amenities.contains(trimmed) {
                amenities.append(trimmed)
            }
        }
        return (accessibility, amenities)
    }

    private static func featureBlocks(in node: Any, depth: Int = 0) -> [[Any]] {
        guard depth <= 6, let array = node as? [Any] else { return [] }
        var result: [[Any]] = []
        if array.count >= 2, let path = array[0] as? String, path.hasPrefix("/geo/type/"),
           array[1] is String {
            result.append(array)
        }
        for element in array where element is [Any] {
            result.append(contentsOf: featureBlocks(in: element, depth: depth + 1))
        }
        return result
    }

    private static func priceLevel(in strings: [String]) -> String? {
        strings.first { value in
            let trimmed = value.trimmingCharacters(in: .whitespaces)
            guard (1...4).contains(trimmed.count) else { return false }
            return trimmed.allSatisfy { $0 == "€" || $0 == "$" }
        }
    }

    private static func photoURL(in strings: [String]) -> URL? {
        guard let raw = strings.first(where: { $0.contains("googleusercontent.com/") }),
              let url = URL(string: raw), url.scheme?.lowercased() == "https" else { return nil }
        return url
    }

    /// Feature IDs are `0x<hex>:0x<hex>`; Google's `?cid=` page takes the low half as decimal.
    static func cid(fromFeatureID featureID: String?) -> String? {
        guard let featureID,
              let low = featureID.split(separator: ":").last,
              low.hasPrefix("0x") else { return nil }
        let hex = String(low.dropFirst(2))
        guard !hex.isEmpty, let value = UInt64(hex, radix: 16) else { return nil }
        return String(value)
    }

    private static func category(in array: [Any], name: String) -> String? {
        for element in array {
            guard let values = element as? [Any], values.count == 1,
                  let value = values[0] as? String else { continue }
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed != name, !trimmed.hasPrefix("http"),
                  !trimmed.allSatisfy({ $0 == "€" || $0 == "$" }),
                  trimmed.contains(where: \.isLetter) else { continue }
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
#endif
