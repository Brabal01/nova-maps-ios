import Foundation
import Observation

struct RouteRecord: Codable, Equatable, Identifiable {
    let id: UUID
    let itinerary: RouteItinerary
    var name: String
    let createdAt: Date
    var lastUsedAt: Date
}

@MainActor @Observable
final class RouteLibrary {
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var saved: [RouteRecord]
    private(set) var recent: [RouteRecord]
    var preferences: RoutePreferences {
        didSet { store(preferences, key: "routing.preferences.v1") }
    }
    var historyEnabled: Bool {
        didSet { defaults.set(historyEnabled, forKey: "routing.historyEnabled") }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        saved = Self.read([RouteRecord].self, from: defaults, key: "routing.saved.v1") ?? []
        recent = Self.read([RouteRecord].self, from: defaults, key: "routing.recent.v1") ?? []
        preferences = Self.read(RoutePreferences.self, from: defaults, key: "routing.preferences.v1") ?? RoutePreferences()
        historyEnabled = defaults.object(forKey: "routing.historyEnabled") as? Bool ?? true
    }

    @discardableResult
    func save(_ itinerary: RouteItinerary, name: String, replacing id: UUID? = nil, now: Date = Date()) -> UUID? {
        let name = Self.cleanName(name)
        guard !name.isEmpty else { return nil }
        let existing = id.flatMap { id in saved.first { $0.id == id } }
            ?? saved.first { $0.itinerary.matchesTrip(itinerary) && $0.name == name }
        let record = RouteRecord(id: existing?.id ?? UUID(), itinerary: itinerary, name: name,
                                 createdAt: existing?.createdAt ?? now, lastUsedAt: now)
        saved = [record] + saved.filter { $0.id != record.id }
        store(saved, key: "routing.saved.v1")
        return record.id
    }

    func rename(_ id: UUID, to value: String) {
        let name = Self.cleanName(value)
        guard !name.isEmpty, let index = saved.firstIndex(where: { $0.id == id }) else { return }
        saved[index].name = name
        store(saved, key: "routing.saved.v1")
    }

    func markOpened(_ id: UUID, at date: Date = Date()) {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        var record = saved.remove(at: index)
        record.lastUsedAt = date
        saved.insert(record, at: 0)
        store(saved, key: "routing.saved.v1")
    }

    func removeSaved(_ id: UUID) {
        saved.removeAll { $0.id == id }
        store(saved, key: "routing.saved.v1")
    }

    func record(_ itinerary: RouteItinerary, now: Date = Date()) {
        guard historyEnabled else { return }
        let existing = recent.first { $0.itinerary.matchesTrip(itinerary) }
        let record = RouteRecord(id: existing?.id ?? UUID(), itinerary: itinerary, name: "",
                                 createdAt: existing?.createdAt ?? now, lastUsedAt: now)
        recent = [record] + recent.filter { !$0.itinerary.matchesTrip(itinerary) }.prefix(19)
        store(recent, key: "routing.recent.v1")
    }

    func removeRecent(_ id: UUID) {
        recent.removeAll { $0.id == id }
        store(recent, key: "routing.recent.v1")
    }

    func clearHistory() {
        recent = []
        defaults.removeObject(forKey: "routing.recent.v1")
    }

    private static func cleanName(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
    }

    private static func read<Value: Decodable>(_ type: Value.Type, from defaults: UserDefaults,
                                                key: String) -> Value? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    private func store<Value: Encodable>(_ value: Value, key: String) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: key)
        }
    }
}
