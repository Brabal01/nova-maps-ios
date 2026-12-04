import Foundation
import Observation

struct ParkedCarLocation: Codable, Equatable, Identifiable {
    let id: UUID
    var point: GeoPoint
    var title: String
    var notes: String?
    var floor: String?
    var savedAt: Date
}

/// Small local parked-car record. It performs no background detection and never claims live
/// parking availability. A corrupt payload is ignored rather than overwriting the user's data.
@MainActor @Observable
final class ParkedCarStore {
    private static let key = "navigation.parkedCar.v1"
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var location: ParkedCarLocation? = nil

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = defaults.data(forKey: Self.key),
           let record = try? decoder.decode(ParkedCarLocation.self, from: data) {
            location = record
        }
    }

    func save(point: GeoPoint, title: String = String(localized: "Parked car"),
              notes: String? = nil, floor: String? = nil, now: Date = Date()) {
        location = ParkedCarLocation(id: location?.id ?? UUID(), point: point,
                                     title: title, notes: cleaned(notes),
                                     floor: cleaned(floor), savedAt: now)
        persist()
    }

    func update(notes: String?, floor: String?) {
        guard var location else { return }
        location.notes = cleaned(notes)
        location.floor = cleaned(floor)
        self.location = location
        persist()
    }

    func remove() {
        location = nil
        defaults.removeObject(forKey: Self.key)
    }

    private func persist() {
        guard let location else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(location) {
            defaults.set(data, forKey: Self.key)
        }
    }

    private func cleaned(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines)
        return (trimmed?.isEmpty ?? true) ? nil : String(trimmed!.prefix(300))
    }
}
