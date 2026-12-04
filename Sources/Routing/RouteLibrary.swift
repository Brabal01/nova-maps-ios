import Foundation
import Observation
import OSLog

struct RouteRecord: Codable, Equatable, Identifiable {
    let id: UUID
    let itinerary: RouteItinerary
    var name: String
    let createdAt: Date
    var lastUsedAt: Date
    /// Optional V6.8 metadata; older records decode as nil.
    var isFavorite: Bool? = nil
    var notes: String? = nil

    var favorite: Bool { isFavorite == true }
}

struct RouteLibraryPayload: Codable, Equatable {
    let saved: [RouteRecord]
    let recent: [RouteRecord]
}

enum RouteLibrarySchema {
    static let currentVersion = 2
    static let storeKey = "routing.store.v2"
    static let legacySavedKey = "routing.saved.v1"
    static let legacyRecentKey = "routing.recent.v1"
    static let preferencesKey = "routing.preferences.v1"
    static let historyEnabledKey = "routing.historyEnabled"
    static let backupNamespace = "library.routes"
}

@MainActor @Observable
final class RouteLibrary {
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var saved: [RouteRecord]
    private(set) var recent: [RouteRecord]
    private(set) var healthState: PersistenceHealthState = .healthy
    var preferences: RoutePreferences {
        didSet { storePreferences(preferences) }
    }
    var historyEnabled: Bool {
        didSet { defaults.set(historyEnabled, forKey: RouteLibrarySchema.historyEnabledKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        saved = []
        recent = []
        preferences = Self.readPreferences(from: defaults)
        historyEnabled = defaults.object(forKey: RouteLibrarySchema.historyEnabledKey) as? Bool ?? true
        loadInitialState()
    }

    private func loadInitialState() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        if let storeData = defaults.data(forKey: RouteLibrarySchema.storeKey) {
            if let probe = try? decoder.decode(SchemaVersionProbe.self, from: storeData),
               probe.schemaVersion > RouteLibrarySchema.currentVersion {
                let meta = PersistenceBackupStore.saveQuarantine(
                    rawPayload: storeData,
                    reason: .futureSchemaQuarantine,
                    schemaVersion: probe.schemaVersion,
                    namespace: RouteLibrarySchema.backupNamespace,
                    defaults: defaults
                )
                healthState = .writeProtectedFutureSchema(
                    foundVersion: probe.schemaVersion,
                    supportedVersion: RouteLibrarySchema.currentVersion,
                    backupID: meta.id
                )
                Diagnostics.persistence.error("RouteLibrary detected unsupported future schema version \(probe.schemaVersion, privacy: .public)")
                return
            }

            if let envelope = try? decoder.decode(VersionedStorageEnvelope<RouteLibraryPayload>.self, from: storeData) {
                saved = envelope.payload.saved
                recent = envelope.payload.recent
                healthState = .healthy
                return
            }

            let quarantine = PersistenceBackupStore.saveQuarantine(
                rawPayload: storeData,
                reason: .corruptionQuarantine,
                schemaVersion: RouteLibrarySchema.currentVersion,
                namespace: RouteLibrarySchema.backupNamespace,
                defaults: defaults
            )
            healthState = .writeProtectedCorrupted(backupID: quarantine.id)
            Diagnostics.persistence.error("RouteLibrary entered write-protected mode due to corrupted store")
            return
        }

        // Safe migration from legacy v1 keys (`routing.saved.v1` + `routing.recent.v1`)
        let legacySaved = defaults.data(forKey: RouteLibrarySchema.legacySavedKey)
        let legacyRecent = defaults.data(forKey: RouteLibrarySchema.legacyRecentKey)
        guard legacySaved != nil || legacyRecent != nil else {
            healthState = .healthy
            return
        }

        let legacyDecoder = JSONDecoder()
        var decodedSaved: [RouteRecord] = []
        var decodedRecent: [RouteRecord] = []
        var dropped = 0
        var corrupt = false

        if let legacySaved {
            if let exact = try? legacyDecoder.decode([RouteRecord].self, from: legacySaved) {
                decodedSaved = exact
            } else {
                let lossy = LossyArrayDecoder.decode(RouteRecord.self, from: legacySaved, decoder: legacyDecoder)
                if lossy.parsedAsArray {
                    decodedSaved = lossy.valid
                    dropped += lossy.droppedCount
                } else {
                    corrupt = true
                }
            }
        }

        if let legacyRecent {
            if let exact = try? legacyDecoder.decode([RouteRecord].self, from: legacyRecent) {
                decodedRecent = exact
            } else {
                let lossy = LossyArrayDecoder.decode(RouteRecord.self, from: legacyRecent, decoder: legacyDecoder)
                if lossy.parsedAsArray {
                    decodedRecent = lossy.valid
                    dropped += lossy.droppedCount
                } else {
                    corrupt = true
                }
            }
        }

        if corrupt {
            let quarantine = PersistenceBackupStore.saveQuarantine(
                rawPayload: legacySaved ?? legacyRecent ?? Data(),
                reason: .corruptionQuarantine,
                schemaVersion: 1,
                namespace: RouteLibrarySchema.backupNamespace,
                defaults: defaults
            )
            if !decodedSaved.isEmpty || !decodedRecent.isEmpty {
                saved = decodedSaved
                recent = decodedRecent
                healthState = .recoveredPartial(
                    recoveredCount: decodedSaved.count + decodedRecent.count,
                    droppedCount: max(1, dropped),
                    backupID: quarantine.id
                )
            } else {
                healthState = .writeProtectedCorrupted(backupID: quarantine.id)
            }
            return
        }

        if let backupData = legacySaved ?? legacyRecent {
            _ = PersistenceBackupStore.saveBackup(
                rawPayload: backupData,
                reason: .preMigration,
                schemaVersion: 1,
                itemCount: decodedSaved.count + decodedRecent.count,
                namespace: RouteLibrarySchema.backupNamespace,
                defaults: defaults
            )
        }

        saved = decodedSaved
        recent = decodedRecent
        if dropped > 0 {
            let quarantine = PersistenceBackupStore.saveQuarantine(
                rawPayload: legacySaved ?? legacyRecent ?? Data(),
                reason: .corruptionQuarantine,
                schemaVersion: 1,
                namespace: RouteLibrarySchema.backupNamespace,
                defaults: defaults
            )
            healthState = .recoveredPartial(
                recoveredCount: decodedSaved.count + decodedRecent.count,
                droppedCount: dropped,
                backupID: quarantine.id
            )
        } else {
            healthState = .healthy
        }
        persistStore(saved: saved, recent: recent)
    }

    @discardableResult
    func save(_ itinerary: RouteItinerary, name: String, replacing id: UUID? = nil, now: Date = Date()) -> UUID? {
        guard !healthState.isWriteProtected else { return nil }
        let name = Self.cleanName(name)
        guard !name.isEmpty else { return nil }
        let existing = id.flatMap { id in saved.first { $0.id == id } }
            ?? saved.first { $0.itinerary.matchesTrip(itinerary) && $0.name == name }
        let record = RouteRecord(id: existing?.id ?? UUID(), itinerary: itinerary, name: name,
                                 createdAt: existing?.createdAt ?? now, lastUsedAt: now,
                                 isFavorite: existing?.isFavorite, notes: existing?.notes)
        let nextSaved = [record] + saved.filter { $0.id != record.id }
        persistStore(saved: nextSaved, recent: recent)
        return record.id
    }

    func setFavorite(_ id: UUID, _ favorite: Bool) {
        guard !healthState.isWriteProtected, let index = saved.firstIndex(where: { $0.id == id }) else { return }
        var nextSaved = saved
        nextSaved[index].isFavorite = favorite
        persistStore(saved: nextSaved, recent: recent)
    }

    func updateNotes(_ id: UUID, notes: String?) {
        guard !healthState.isWriteProtected, let index = saved.firstIndex(where: { $0.id == id }) else { return }
        var nextSaved = saved
        let trimmed = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        nextSaved[index].notes = (trimmed?.isEmpty ?? true) ? nil : String(trimmed!.prefix(500))
        persistStore(saved: nextSaved, recent: recent)
    }

    /// Creates a new saved trip with a distinct identity. Never overwrites the source record.
    @discardableResult
    func duplicate(_ id: UUID, now: Date = Date()) -> UUID? {
        guard !healthState.isWriteProtected, let source = saved.first(where: { $0.id == id }) else {
            return nil
        }
        let baseName = source.name.isEmpty ? String(localized: "Trip") : source.name
        var candidate = "\(baseName) \(String(localized: "Copy"))"
        var suffix = 2
        let existingNames = Set(saved.map(\.name))
        while existingNames.contains(candidate) {
            candidate = "\(baseName) \(String(localized: "Copy")) \(suffix)"
            suffix += 1
        }
        let record = RouteRecord(id: UUID(), itinerary: source.itinerary, name: candidate,
                                 createdAt: now, lastUsedAt: now,
                                 isFavorite: nil, notes: source.notes)
        persistStore(saved: [record] + saved, recent: recent)
        return record.id
    }

    func rename(_ id: UUID, to value: String) {
        guard !healthState.isWriteProtected else { return }
        let name = Self.cleanName(value)
        guard !name.isEmpty, let index = saved.firstIndex(where: { $0.id == id }) else { return }
        var nextSaved = saved
        nextSaved[index].name = name
        persistStore(saved: nextSaved, recent: recent)
    }

    func markOpened(_ id: UUID, at date: Date = Date()) {
        guard !healthState.isWriteProtected else { return }
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        var nextSaved = saved
        var record = nextSaved.remove(at: index)
        record.lastUsedAt = date
        nextSaved.insert(record, at: 0)
        persistStore(saved: nextSaved, recent: recent)
    }

    func removeSaved(_ id: UUID) {
        guard !healthState.isWriteProtected else { return }
        let nextSaved = saved.filter { $0.id != id }
        persistStore(saved: nextSaved, recent: recent)
    }

    func record(_ itinerary: RouteItinerary, now: Date = Date()) {
        guard historyEnabled, !healthState.isWriteProtected else { return }
        let existing = recent.first { $0.itinerary.matchesTrip(itinerary) }
        let record = RouteRecord(id: existing?.id ?? UUID(), itinerary: itinerary, name: "",
                                 createdAt: existing?.createdAt ?? now, lastUsedAt: now)
        let nextRecent = [record] + recent.filter { !$0.itinerary.matchesTrip(itinerary) }.prefix(19)
        persistStore(saved: saved, recent: nextRecent)
    }

    func removeRecent(_ id: UUID) {
        guard !healthState.isWriteProtected else { return }
        let nextRecent = recent.filter { $0.id != id }
        persistStore(saved: saved, recent: nextRecent)
    }

    func clearHistory() {
        guard !healthState.isWriteProtected else { return }
        persistStore(saved: saved, recent: [])
        defaults.removeObject(forKey: RouteLibrarySchema.legacyRecentKey)
    }

    private static func cleanName(_ text: String) -> String {
        String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
    }

    private static func readPreferences(from defaults: UserDefaults) -> RoutePreferences {
        guard let data = defaults.data(forKey: RouteLibrarySchema.preferencesKey),
              let decoded = try? JSONDecoder().decode(RoutePreferences.self, from: data) else {
            return RoutePreferences()
        }
        return decoded
    }

    private func storePreferences(_ value: RoutePreferences) {
        if let data = try? JSONEncoder().encode(value) {
            defaults.set(data, forKey: RouteLibrarySchema.preferencesKey)
        }
    }

    private func persistStore(saved nextSaved: [RouteRecord], recent nextRecent: [RouteRecord]) {
        guard !healthState.isWriteProtected else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let envelope = VersionedStorageEnvelope(
            schemaVersion: RouteLibrarySchema.currentVersion,
            savedAt: Date(),
            payload: RouteLibraryPayload(saved: nextSaved, recent: nextRecent)
        )
        do {
            let encoded = try encoder.encode(envelope)
            defaults.set(encoded, forKey: RouteLibrarySchema.storeKey)
            saved = nextSaved
            recent = nextRecent
        } catch {
            Diagnostics.persistence.error("Unable to encode RouteLibrary store")
        }
    }
}
