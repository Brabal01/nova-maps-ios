import Foundation
import OSLog

/// Reason why a local persistence snapshot backup was created.
/// Never store or log raw user addresses, names, or coordinates in diagnostics.
enum BackupReason: String, Codable, Sendable, Equatable {
    case preMigration
    case preImport
    case preReplace
    case corruptionQuarantine
    case futureSchemaQuarantine
}

struct BackupSnapshotMetadata: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let createdAt: Date
    let reason: BackupReason
    let schemaVersion: Int?
    let itemCount: Int
    let collectionCount: Int?
}

struct StoredBackupEntry: Codable, Sendable {
    let metadata: BackupSnapshotMetadata
    let rawPayload: Data
}

/// Health status of a local persisted store.
/// When `isWriteProtected` is true, normal mutating writes refuse to overwrite primary storage
/// so corrupted or future-schema blobs are never silently destroyed.
enum PersistenceHealthState: Equatable, Sendable {
    case healthy
    case recoveredPartial(recoveredCount: Int, droppedCount: Int, backupID: UUID)
    case writeProtectedCorrupted(backupID: UUID)
    case writeProtectedFutureSchema(foundVersion: Int, supportedVersion: Int, backupID: UUID)

    var isWriteProtected: Bool {
        switch self {
        case .healthy, .recoveredPartial:
            false
        case .writeProtectedCorrupted, .writeProtectedFutureSchema:
            true
        }
    }
}

struct VersionedStorageEnvelope<Payload: Codable>: Codable {
    let schemaVersion: Int
    let savedAt: Date
    let payload: Payload
}

struct SchemaVersionProbe: Decodable {
    let schemaVersion: Int
}

/// Manages a capped automatic backup ring (max 5 snapshots) alongside a protected
/// quarantine slot that ring rotation never evicts.
enum PersistenceBackupStore {
    static let maxRingBackups = 5

    private static func ringKey(for namespace: String) -> String {
        "\(namespace).backups.v1"
    }

    private static func quarantineKey(for namespace: String) -> String {
        "\(namespace).quarantine.v1"
    }

    @discardableResult
    static func saveBackup(
        rawPayload: Data,
        reason: BackupReason,
        schemaVersion: Int?,
        itemCount: Int,
        collectionCount: Int? = nil,
        namespace: String,
        defaults: UserDefaults,
        now: Date = Date()
    ) -> BackupSnapshotMetadata {
        let metadata = BackupSnapshotMetadata(
            id: UUID(),
            createdAt: now,
            reason: reason,
            schemaVersion: schemaVersion,
            itemCount: itemCount,
            collectionCount: collectionCount
        )
        let entry = StoredBackupEntry(metadata: metadata, rawPayload: rawPayload)
        var ring = loadRingEntries(namespace: namespace, defaults: defaults)
        ring.insert(entry, at: 0)
        if ring.count > maxRingBackups {
            ring = Array(ring.prefix(maxRingBackups))
        }
        saveRingEntries(ring, namespace: namespace, defaults: defaults)
        return metadata
    }

    @discardableResult
    static func saveQuarantine(
        rawPayload: Data,
        reason: BackupReason,
        schemaVersion: Int?,
        namespace: String,
        defaults: UserDefaults,
        now: Date = Date()
    ) -> BackupSnapshotMetadata {
        let metadata = BackupSnapshotMetadata(
            id: UUID(),
            createdAt: now,
            reason: reason,
            schemaVersion: schemaVersion,
            itemCount: 0,
            collectionCount: nil
        )
        let entry = StoredBackupEntry(metadata: metadata, rawPayload: rawPayload)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let encoded = try? encoder.encode(entry) {
            defaults.set(encoded, forKey: quarantineKey(for: namespace))
        }
        return metadata
    }

    static func listBackups(namespace: String, defaults: UserDefaults) -> [BackupSnapshotMetadata] {
        loadRingEntries(namespace: namespace, defaults: defaults).map(\.metadata)
    }

    static func loadBackupPayload(id: UUID, namespace: String, defaults: UserDefaults) -> Data? {
        if let match = loadRingEntries(namespace: namespace, defaults: defaults).first(where: { $0.metadata.id == id }) {
            return match.rawPayload
        }
        if let quarantine = loadQuarantine(namespace: namespace, defaults: defaults), quarantine.metadata.id == id {
            return quarantine.rawPayload
        }
        return nil
    }

    static func loadQuarantine(namespace: String, defaults: UserDefaults) -> StoredBackupEntry? {
        guard let data = defaults.data(forKey: quarantineKey(for: namespace)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(StoredBackupEntry.self, from: data)
    }

    private static func loadRingEntries(namespace: String, defaults: UserDefaults) -> [StoredBackupEntry] {
        guard let data = defaults.data(forKey: ringKey(for: namespace)) else { return [] }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return (try? decoder.decode([StoredBackupEntry].self, from: data)) ?? []
    }

    private static func saveRingEntries(_ entries: [StoredBackupEntry], namespace: String, defaults: UserDefaults) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(entries) {
            defaults.set(data, forKey: ringKey(for: namespace))
        }
    }
}

/// Decodes a JSON array element-by-element so a single corrupted item never drops valid siblings.
enum LossyArrayDecoder {
    struct Result<Element> {
        let valid: [Element]
        let droppedCount: Int
        let parsedAsArray: Bool
    }

    static func decode<Element: Decodable>(
        _ type: Element.Type,
        from data: Data,
        decoder: JSONDecoder = JSONDecoder()
    ) -> Result<Element> {
        guard let json = try? JSONSerialization.jsonObject(with: data),
              let array = json as? [Any] else {
            return Result(valid: [], droppedCount: 0, parsedAsArray: false)
        }
        return decodeArray(type, from: array, decoder: decoder)
    }

    static func decodeArray<Element: Decodable>(
        _ type: Element.Type,
        from array: [Any],
        decoder: JSONDecoder = JSONDecoder()
    ) -> Result<Element> {
        var valid: [Element] = []
        valid.reserveCapacity(array.count)
        var dropped = 0
        for rawElement in array {
            guard JSONSerialization.isValidJSONObject(rawElement),
                  let itemData = try? JSONSerialization.data(withJSONObject: rawElement),
                  let decoded = try? decoder.decode(Element.self, from: itemData) else {
                dropped += 1
                continue
            }
            valid.append(decoded)
        }
        return Result(valid: valid, droppedCount: dropped, parsedAsArray: true)
    }
}
