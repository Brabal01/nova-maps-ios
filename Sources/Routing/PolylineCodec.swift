import Foundation

enum PolylineCodec {
    static func decode(_ encoded: String, precision: Int = 6) -> [GeoPoint] {
        guard !encoded.isEmpty, (4...8).contains(precision) else { return [] }
        let factor = pow(10.0, Double(precision))
        let bytes = Array(encoded.utf8)
        var index = 0
        var lat = 0
        var lon = 0
        var points: [GeoPoint] = []
        points.reserveCapacity(max(2, bytes.count / 4))

        while index < bytes.count {
            guard let dLat = decodeComponent(bytes, index: &index),
                  let dLon = decodeComponent(bytes, index: &index) else { break }
            lat += dLat
            lon += dLon
            if let point = GeoPoint(latitude: Double(lat) / factor, longitude: Double(lon) / factor) {
                points.append(point)
            }
        }
        return points
    }

    private static func decodeComponent(_ bytes: [UInt8], index: inout Int) -> Int? {
        var result = 0
        var shift = 0
        while index < bytes.count {
            let value = Int(bytes[index]) - 63
            index += 1
            guard value >= 0 else { return nil }
            result |= (value & 0x1f) << shift
            shift += 5
            if value < 0x20 {
                return (result & 1) != 0 ? ~(result >> 1) : (result >> 1)
            }
            if shift > 40 { return nil }
        }
        return nil
    }
}
