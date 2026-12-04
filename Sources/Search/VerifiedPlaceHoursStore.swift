import Foundation

/// Session-local cache of verified opening hours captured from exact-identity OSM enrichment.
///
/// It never performs a network request and never matches by name or proximity. A saved itinerary
/// copies the snapshot into its waypoint metadata so the plan remains usable offline. The cache is
/// intentionally small and is not a general place database.
@MainActor
enum VerifiedPlaceHoursStore {
    private static var storage: [String: WaypointOpeningHours] = [:]
    private static var order: [String] = []
    private static let maximumEntries = 64

    static func store(_ hours: ParsedOpeningHours?, for selection: MapSelection) {
        guard let key = key(provider: selection.provider, externalID: selection.externalID) else { return }
        store(hours, key: key)
    }

    static func store(_ hours: ParsedOpeningHours?, for place: PlaceResult) {
        guard let key = key(provider: place.provider, externalID: place.externalID) else { return }
        store(hours, key: key)
    }

    static func hours(for selection: MapSelection) -> WaypointOpeningHours? {
        guard let key = key(provider: selection.provider, externalID: selection.externalID) else { return nil }
        return storage[key]
    }

    static func hours(for place: PlaceResult) -> WaypointOpeningHours? {
        guard let key = key(provider: place.provider, externalID: place.externalID) else { return nil }
        return storage[key]
    }

    private static func store(_ hours: ParsedOpeningHours?, key: String) {
        guard let converted = hours?.waypointHours else {
            storage.removeValue(forKey: key)
            order.removeAll { $0 == key }
            return
        }
        storage[key] = converted
        order.removeAll { $0 == key }
        order.append(key)
        while order.count > maximumEntries {
            let evicted = order.removeFirst()
            storage.removeValue(forKey: evicted)
        }
    }

    private static func key(provider: PlaceProviderKind,
                            externalID: PlaceIdentifier?) -> String? {
        guard provider == .photonOSM,
              let externalID,
              externalID.provider == .photonOSM else { return nil }
        let raw = externalID.rawValue.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard let prefix = raw.first,
              ["N", "W", "R"].contains(String(prefix)),
              let id = Int64(raw.dropFirst()), id > 0 else { return nil }
        return raw
    }
}
