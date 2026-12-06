import Foundation
import Observation
import OSLog
import SwiftUI

enum SavedPinRole: String, CaseIterable, Codable, Sendable {
    case favorite, home, work

    var title: LocalizedStringKey {
        switch self {
        case .favorite: "Favorite"
        case .home: "Home"
        case .work: "Work"
        }
    }

    var symbol: String {
        switch self {
        case .favorite: "star"
        case .home: "house"
        case .work: "briefcase"
        }
    }
}

enum SavedPinReference: Codable, Equatable, Sendable {
    case coordinate(GeoPoint)
    case apple(String)
    case openPlace(provider: PlaceProviderKind, id: String, point: GeoPoint)

    var coordinateHint: GeoPoint? {
        switch self {
        case let .coordinate(point): point
        case let .openPlace(_, _, point): point
        case .apple: nil
        }
    }

    var isValid: Bool {
        switch self {
        case let .coordinate(point):
            return Self.isFiniteValid(point)
        case let .apple(rawID):
            return !rawID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case let .openPlace(_, id, point):
            return !id.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && Self.isFiniteValid(point)
        }
    }

    private static func isFiniteValid(_ point: GeoPoint) -> Bool {
        point.latitude.isFinite && point.longitude.isFinite &&
            abs(point.latitude) <= 90 && abs(point.longitude) <= 180
    }
}

struct SavedCollection: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var name: String
    var icon: String
    var colorHex: String
    var isVisibleOnMap: Bool
    let createdAt: Date

    static let defaultIcons: [String] = [
        "bookmark.fill", "fork.knife", "cup.and.saucer.fill", "mountain.2.fill",
        "car.fill", "bag.fill", "camera.fill", "heart.fill", "flag.fill", "bed.double.fill"
    ]

    static let defaultColorHexes: [String] = [
        "0A84FF", "FF9F0A", "34C759", "FF3B30", "AF52DE", "FF2D55", "5AC8FA", "FFCC00"
    ]

    init(
        id: UUID = UUID(),
        name: String,
        icon: String = "bookmark.fill",
        colorHex: String = "0A84FF",
        isVisibleOnMap: Bool = true,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.icon = icon
        self.colorHex = colorHex
        self.isVisibleOnMap = isVisibleOnMap
        self.createdAt = createdAt
    }
}

struct SavedPin: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let reference: SavedPinReference
    let name: String
    let role: SavedPinRole
    let note: String?
    let collectionID: UUID?
    let coordinate: GeoPoint?
    let createdAt: Date?
    let provider: PlaceProviderKind?

    var resolvedCoordinate: GeoPoint? {
        coordinate ?? reference.coordinateHint
    }

    init(
        id: UUID,
        reference: SavedPinReference,
        name: String,
        role: SavedPinRole,
        note: String? = nil,
        collectionID: UUID? = nil,
        coordinate: GeoPoint? = nil,
        createdAt: Date? = Date(),
        provider: PlaceProviderKind? = nil
    ) {
        self.id = id
        self.reference = reference
        self.name = name
        self.role = role
        self.note = note
        self.collectionID = collectionID
        self.coordinate = coordinate ?? reference.coordinateHint
        self.createdAt = createdAt
        self.provider = provider
    }

    private enum CodingKeys: String, CodingKey {
        case id, reference, name, role, note, collectionID, coordinate, createdAt, provider
    }

    /// Backward-compatible decoder supporting V1–V5.2 saved pins without note/collectionID/coordinate/createdAt/provider.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        reference = try container.decode(SavedPinReference.self, forKey: .reference)
        name = try container.decode(String.self, forKey: .name)
        role = try container.decode(SavedPinRole.self, forKey: .role)
        note = try container.decodeIfPresent(String.self, forKey: .note)
        collectionID = try container.decodeIfPresent(UUID.self, forKey: .collectionID)
        coordinate = try container.decodeIfPresent(GeoPoint.self, forKey: .coordinate) ?? reference.coordinateHint
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt)
        provider = try container.decodeIfPresent(PlaceProviderKind.self, forKey: .provider)
        guard reference.isValid else {
            throw DecodingError.dataCorruptedError(forKey: .reference, in: container, debugDescription: "Invalid pin reference")
        }
        if let coord = coordinate, (!coord.latitude.isFinite || !coord.longitude.isFinite || abs(coord.latitude) > 90 || abs(coord.longitude) > 180) {
            throw DecodingError.dataCorruptedError(forKey: .coordinate, in: container, debugDescription: "Invalid coordinate")
        }
    }
}

struct SavedLibraryArchive: Codable, Sendable {
    let version: Int
    let exportedAt: Date
    let collections: [SavedCollection]
    let pins: [SavedPin]
}

struct LocalLibraryPayload: Codable, Equatable, Sendable {
    let pins: [SavedPin]
    let collections: [SavedCollection]
}

struct RecentPlaceEntry: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let title: String
    let subtitle: String?
    let point: GeoPoint
    let provider: PlaceProviderKind
    let externalID: PlaceIdentifier?
    let visitedAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        subtitle: String? = nil,
        point: GeoPoint,
        provider: PlaceProviderKind = .appleMaps,
        externalID: PlaceIdentifier? = nil,
        visitedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.point = point
        self.provider = provider
        self.externalID = externalID
        self.visitedAt = visitedAt
    }
}

enum LocalLibrarySchema {
    static let currentVersion = 2
    static let storeKey = "library.store.v2"
    static let legacyPinsKey = "library.pins.v1"
    static let legacyCollectionsKey = "library.collections.v1"
    static let historyKey = "library.history.v1"
    static let recentPlacesKey = "library.recentPlaces.v1"
    static let pinnedDestinationIDsKey = "library.pinnedDestinations.v1"
    static let backupNamespace = "library.local"
}

enum LocalLibraryBackupError: Error, Equatable {
    case backupNotFound
    case corruptedBackup
    case unsupportedFutureSchema(Int)
}

@MainActor @Observable
final class LocalLibrary {
    @ObservationIgnored let defaults: UserDefaults
    private(set) var pins: [SavedPin]
    private(set) var collections: [SavedCollection]
    private(set) var history: [String]
    private(set) var recentPlaces: [RecentPlaceEntry]
    private(set) var pinnedDestinationIDs: [UUID]
    private(set) var healthState: PersistenceHealthState = .healthy
    private(set) var backups: [BackupSnapshotMetadata] = []

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        history = defaults.stringArray(forKey: LocalLibrarySchema.historyKey) ?? []
        if let rawRecent = defaults.data(forKey: LocalLibrarySchema.recentPlacesKey),
           let decoded = try? Self.makeDecoder().decode([RecentPlaceEntry].self, from: rawRecent) {
            recentPlaces = decoded
        } else {
            recentPlaces = []
        }
        if let rawPinned = defaults.data(forKey: LocalLibrarySchema.pinnedDestinationIDsKey),
           let decoded = try? Self.makeDecoder().decode([UUID].self, from: rawPinned) {
            pinnedDestinationIDs = decoded
        } else {
            pinnedDestinationIDs = []
        }
        pins = []
        collections = []
        loadInitialState()
        pruneStalePinnedDestinationIDs()
        backups = PersistenceBackupStore.listBackups(namespace: LocalLibrarySchema.backupNamespace, defaults: defaults)
    }

    private func loadInitialState() {
        let decoder = Self.makeDecoder()

        // 1. Prefer current versioned v2 envelope when present.
        if let storeData = defaults.data(forKey: LocalLibrarySchema.storeKey) {
            if let probe = try? decoder.decode(SchemaVersionProbe.self, from: storeData) {
                if probe.schemaVersion > LocalLibrarySchema.currentVersion {
                    let meta = PersistenceBackupStore.saveQuarantine(
                        rawPayload: storeData,
                        reason: .futureSchemaQuarantine,
                        schemaVersion: probe.schemaVersion,
                        namespace: LocalLibrarySchema.backupNamespace,
                        defaults: defaults
                    )
                    healthState = .writeProtectedFutureSchema(
                        foundVersion: probe.schemaVersion,
                        supportedVersion: LocalLibrarySchema.currentVersion,
                        backupID: meta.id
                    )
                    Diagnostics.persistence.error("LocalLibrary detected unsupported future schema version \(probe.schemaVersion, privacy: .public)")
                    return
                }
            }

            if let envelope = try? decoder.decode(VersionedStorageEnvelope<LocalLibraryPayload>.self, from: storeData) {
                let sanitized = Self.sanitizeConsistency(pins: envelope.payload.pins, collections: envelope.payload.collections)
                pins = sanitized.pins
                collections = sanitized.collections
                healthState = .healthy
                return
            }

            // Corrupted v2 store: quarantine raw blob first and attempt partial item recovery.
            let quarantine = PersistenceBackupStore.saveQuarantine(
                rawPayload: storeData,
                reason: .corruptionQuarantine,
                schemaVersion: LocalLibrarySchema.currentVersion,
                namespace: LocalLibrarySchema.backupNamespace,
                defaults: defaults
            )
            if let recovered = Self.attemptPartialEnvelopeRecovery(from: storeData, decoder: decoder) {
                let sanitized = Self.sanitizeConsistency(pins: recovered.pins, collections: recovered.collections)
                pins = sanitized.pins
                collections = sanitized.collections
                healthState = .recoveredPartial(
                    recoveredCount: sanitized.pins.count + sanitized.collections.count,
                    droppedCount: recovered.droppedCount,
                    backupID: quarantine.id
                )
                Diagnostics.persistence.error("LocalLibrary partially recovered \(sanitized.pins.count, privacy: .public) pins after corruption")
            } else {
                healthState = .writeProtectedCorrupted(backupID: quarantine.id)
                Diagnostics.persistence.error("LocalLibrary entered write-protected mode due to unrecoverable corrupted store")
            }
            return
        }

        // 2. Migrate legacy V1 keys (`library.pins.v1` + `library.collections.v1`) safely.
        let legacyPinsData = defaults.data(forKey: LocalLibrarySchema.legacyPinsKey)
        let legacyCollectionsData = defaults.data(forKey: LocalLibrarySchema.legacyCollectionsKey)
        guard legacyPinsData != nil || legacyCollectionsData != nil else {
            healthState = .healthy
            return
        }

        // Preserve raw legacy payload in backup ring before attempting migration.
        if let rawLegacyBackup = Self.makeLegacyBackupBlob(pinsData: legacyPinsData, collectionsData: legacyCollectionsData) {
            _ = PersistenceBackupStore.saveBackup(
                rawPayload: rawLegacyBackup,
                reason: .preMigration,
                schemaVersion: 1,
                itemCount: 0,
                collectionCount: nil,
                namespace: LocalLibrarySchema.backupNamespace,
                defaults: defaults
            )
        }

        let legacyDecoder = JSONDecoder()
        var decodedPins: [SavedPin] = []
        var decodedCollections: [SavedCollection] = []
        var totalDropped = 0
        var pinsCorrupt = false
        var collectionsCorrupt = false

        if let legacyPinsData {
            if let exact = try? legacyDecoder.decode([SavedPin].self, from: legacyPinsData) {
                decodedPins = exact
            } else {
                let lossy = LossyArrayDecoder.decode(SavedPin.self, from: legacyPinsData, decoder: legacyDecoder)
                if lossy.parsedAsArray {
                    decodedPins = lossy.valid
                    totalDropped += lossy.droppedCount
                } else {
                    pinsCorrupt = true
                }
            }
        }

        if let legacyCollectionsData {
            if let exact = try? legacyDecoder.decode([SavedCollection].self, from: legacyCollectionsData) {
                decodedCollections = exact
            } else {
                let lossy = LossyArrayDecoder.decode(SavedCollection.self, from: legacyCollectionsData, decoder: legacyDecoder)
                if lossy.parsedAsArray {
                    decodedCollections = lossy.valid
                    totalDropped += lossy.droppedCount
                } else {
                    collectionsCorrupt = true
                }
            }
        }

        if pinsCorrupt || collectionsCorrupt {
            let rawQuarantine = legacyPinsData ?? legacyCollectionsData ?? Data()
            let quarantine = PersistenceBackupStore.saveQuarantine(
                rawPayload: rawQuarantine,
                reason: .corruptionQuarantine,
                schemaVersion: 1,
                namespace: LocalLibrarySchema.backupNamespace,
                defaults: defaults
            )
            if !decodedPins.isEmpty || !decodedCollections.isEmpty {
                let sanitized = Self.sanitizeConsistency(pins: decodedPins, collections: decodedCollections)
                pins = sanitized.pins
                collections = sanitized.collections
                healthState = .recoveredPartial(
                    recoveredCount: sanitized.pins.count + sanitized.collections.count,
                    droppedCount: max(1, totalDropped),
                    backupID: quarantine.id
                )
            } else {
                healthState = .writeProtectedCorrupted(backupID: quarantine.id)
                Diagnostics.persistence.error("LocalLibrary quarantined unparseable legacy pin blob; original data preserved")
            }
            return
        }

        let sanitized = Self.sanitizeConsistency(pins: decodedPins, collections: decodedCollections)
        pins = sanitized.pins
        collections = sanitized.collections

        if totalDropped > 0 {
            let rawQuarantine = legacyPinsData ?? legacyCollectionsData ?? Data()
            let quarantine = PersistenceBackupStore.saveQuarantine(
                rawPayload: rawQuarantine,
                reason: .corruptionQuarantine,
                schemaVersion: 1,
                namespace: LocalLibrarySchema.backupNamespace,
                defaults: defaults
            )
            healthState = .recoveredPartial(
                recoveredCount: sanitized.pins.count + sanitized.collections.count,
                droppedCount: totalDropped,
                backupID: quarantine.id
            )
        } else {
            healthState = .healthy
        }

        // Write migrated v2 store atomically; leave legacy keys untouched if encoding fails.
        _ = persistStore(pins: pins, collections: collections)
    }

    func save(
        reference: SavedPinReference,
        name: String,
        role: SavedPinRole,
        coordinate: GeoPoint? = nil,
        note: String? = nil,
        collectionID: UUID? = nil,
        provider: PlaceProviderKind? = nil
    ) {
        guard !healthState.isWriteProtected else { return }
        guard reference.isValid else { return }
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let cleanNote = note.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(280)) }
        let normalizedNote = (cleanNote?.isEmpty == true) ? nil : cleanNote
        let validCollection = (role == .favorite && collectionID.map { id in collections.contains { $0.id == id } } == true)
            ? collectionID : nil
        let updated = pins.filter {
            $0.role != role || (role == .favorite && $0.reference != reference)
        }
        let pin = SavedPin(
            id: UUID(),
            reference: reference,
            name: cleanName,
            role: role,
            note: normalizedNote,
            collectionID: validCollection,
            coordinate: coordinate ?? reference.coordinateHint,
            createdAt: Date(),
            provider: provider
        )
        _ = persistStore(pins: [pin] + updated, collections: collections)
    }

    func updatePin(_ pin: SavedPin, name: String, note: String?, role: SavedPinRole, collectionID: UUID?) {
        guard !healthState.isWriteProtected else { return }
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let cleanNote = note.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(280)) }
        let normalizedNote = (cleanNote?.isEmpty == true) ? nil : cleanNote
        let validCollection = (role == .favorite && collectionID.map { id in collections.contains { $0.id == id } } == true)
            ? collectionID : nil

        let updated = pins.compactMap { existing -> SavedPin? in
            if existing.id == pin.id {
                return SavedPin(
                    id: existing.id,
                    reference: existing.reference,
                    name: cleanName,
                    role: role,
                    note: normalizedNote,
                    collectionID: validCollection,
                    coordinate: existing.coordinate,
                    createdAt: existing.createdAt,
                    provider: existing.provider
                )
            }
            if role != .favorite && existing.role == role {
                return nil
            }
            return existing
        }
        _ = persistStore(pins: updated, collections: collections)
    }

    func movePin(_ pin: SavedPin, toCollectionID collectionID: UUID?) {
        updatePin(pin, name: pin.name, note: pin.note, role: .favorite, collectionID: collectionID)
    }

    func remove(_ pin: SavedPin) {
        guard !healthState.isWriteProtected else { return }
        _ = persistStore(pins: pins.filter { $0.id != pin.id }, collections: collections)
        if pinnedDestinationIDs.contains(pin.id) {
            unpinDestination(pin.id)
        }
    }

    // MARK: - Feature A: Pinned Destinations for Search

    static let maxPinnedDestinations = 4

    /// Up to 4 real saved pins pinned for fast Search access (explicitly pinned IDs first,
    /// supplemented by existing Home/Work pins if set). Empty when the user has none.
    var pinnedDestinations: [SavedPin] {
        let byID = Dictionary(uniqueKeysWithValues: pins.map { ($0.id, $0) })
        var ordered: [SavedPin] = []
        var seen = Set<UUID>()
        for id in pinnedDestinationIDs {
            if let pin = byID[id], seen.insert(pin.id).inserted {
                ordered.append(pin)
                if ordered.count >= Self.maxPinnedDestinations { return ordered }
            }
        }
        for pin in pins where (pin.role == .home || pin.role == .work) {
            if seen.insert(pin.id).inserted {
                ordered.append(pin)
                if ordered.count >= Self.maxPinnedDestinations { break }
            }
        }
        return ordered
    }

    func isPinnedDestination(_ pinID: UUID) -> Bool {
        pinnedDestinationIDs.contains(pinID)
    }

    func pinDestination(_ pinID: UUID) {
        guard pins.contains(where: { $0.id == pinID }) else { return }
        var updated = pinnedDestinationIDs.filter { $0 != pinID }
        updated.insert(pinID, at: 0)
        if updated.count > Self.maxPinnedDestinations {
            updated = Array(updated.prefix(Self.maxPinnedDestinations))
        }
        pinnedDestinationIDs = updated
        savePinnedDestinationIDs()
    }

    func unpinDestination(_ pinID: UUID) {
        pinnedDestinationIDs.removeAll { $0 == pinID }
        savePinnedDestinationIDs()
    }

    func togglePinnedDestination(_ pinID: UUID) {
        if isPinnedDestination(pinID) {
            unpinDestination(pinID)
        } else {
            pinDestination(pinID)
        }
    }

    func existingPin(for reference: SavedPinReference?) -> SavedPin? {
        guard let reference else { return nil }
        return pins.first { $0.reference == reference }
    }

    private func pruneStalePinnedDestinationIDs() {
        let validIDs = Set(pins.map(\.id))
        let pruned = pinnedDestinationIDs.filter { validIDs.contains($0) }
        if pruned != pinnedDestinationIDs {
            pinnedDestinationIDs = pruned
            savePinnedDestinationIDs()
        }
    }

    private func savePinnedDestinationIDs() {
        if let encoded = try? Self.makeEncoder().encode(pinnedDestinationIDs) {
            defaults.set(encoded, forKey: LocalLibrarySchema.pinnedDestinationIDsKey)
        }
    }

    @discardableResult
    func createCollection(
        name: String,
        icon: String = "bookmark.fill",
        colorHex: String = "0A84FF",
        isVisibleOnMap: Bool = true
    ) -> SavedCollection {
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(48))
        let collection = SavedCollection(
            name: cleanName.isEmpty ? String(localized: "Collection") : cleanName,
            icon: icon,
            colorHex: colorHex,
            isVisibleOnMap: isVisibleOnMap
        )
        guard !healthState.isWriteProtected else { return collection }
        _ = persistStore(pins: pins, collections: collections + [collection])
        return collection
    }

    func updateCollection(_ collection: SavedCollection) {
        guard !healthState.isWriteProtected else { return }
        let updated = collections.map { $0.id == collection.id ? collection : $0 }
        _ = persistStore(pins: pins, collections: updated)
    }

    func toggleCollectionOnMap(_ collectionID: UUID) {
        guard !healthState.isWriteProtected else { return }
        let updated = collections.map { item -> SavedCollection in
            guard item.id == collectionID else { return item }
            var copy = item
            copy.isVisibleOnMap.toggle()
            return copy
        }
        _ = persistStore(pins: pins, collections: updated)
    }

    func deleteCollection(_ collection: SavedCollection) {
        guard !healthState.isWriteProtected else { return }
        let nextCollections = collections.filter { $0.id != collection.id }
        let updatedPins = pins.map { pin -> SavedPin in
            guard pin.collectionID == collection.id else { return pin }
            return SavedPin(
                id: pin.id,
                reference: pin.reference,
                name: pin.name,
                role: pin.role,
                note: pin.note,
                collectionID: nil,
                coordinate: pin.coordinate,
                createdAt: pin.createdAt,
                provider: pin.provider
            )
        }
        _ = persistStore(pins: updatedPins, collections: nextCollections)
    }

    func collection(for id: UUID?) -> SavedCollection? {
        guard let id else { return nil }
        return collections.first { $0.id == id }
    }

    var mapVisiblePins: [SavedPin] {
        let visibleCollectionIDs = Set(collections.filter(\.isVisibleOnMap).map(\.id))
        return pins.filter { pin in
            guard pin.resolvedCoordinate != nil else { return false }
            if pin.role == .home || pin.role == .work { return true }
            if let collectionID = pin.collectionID {
                return visibleCollectionIDs.contains(collectionID)
            }
            return false
        }
    }

    // MARK: - Backups & Recovery

    @discardableResult
    func createSafetyBackup(reason: BackupReason) -> BackupSnapshotMetadata? {
        let encoder = Self.makeEncoder()
        let envelope = VersionedStorageEnvelope(
            schemaVersion: LocalLibrarySchema.currentVersion,
            savedAt: Date(),
            payload: LocalLibraryPayload(pins: pins, collections: collections)
        )
        guard let data = try? encoder.encode(envelope) else { return nil }
        let meta = PersistenceBackupStore.saveBackup(
            rawPayload: data,
            reason: reason,
            schemaVersion: LocalLibrarySchema.currentVersion,
            itemCount: pins.count,
            collectionCount: collections.count,
            namespace: LocalLibrarySchema.backupNamespace,
            defaults: defaults
        )
        refreshBackupList()
        return meta
    }

    func restoreBackup(id: UUID) throws {
        guard let rawData = PersistenceBackupStore.loadBackupPayload(
            id: id,
            namespace: LocalLibrarySchema.backupNamespace,
            defaults: defaults
        ) else {
            throw LocalLibraryBackupError.backupNotFound
        }

        let decoder = Self.makeDecoder()
        if let probe = try? decoder.decode(SchemaVersionProbe.self, from: rawData),
           probe.schemaVersion > LocalLibrarySchema.currentVersion {
            throw LocalLibraryBackupError.unsupportedFutureSchema(probe.schemaVersion)
        }

        let restored: LocalLibraryPayload
        if let envelope = try? decoder.decode(VersionedStorageEnvelope<LocalLibraryPayload>.self, from: rawData) {
            restored = envelope.payload
        } else if let legacy = try? JSONDecoder().decode(LocalLibraryPayload.self, from: rawData) {
            restored = legacy
        } else {
            throw LocalLibraryBackupError.corruptedBackup
        }

        let sanitized = Self.sanitizeConsistency(pins: restored.pins, collections: restored.collections)
        healthState = .healthy
        _ = persistStore(pins: sanitized.pins, collections: sanitized.collections)
        refreshBackupList()
    }

    /// Explicitly clears corrupted/unrecoverable active storage while keeping quarantine backup intact.
    func acknowledgeAndResetCorruptedStorage() {
        healthState = .healthy
        _ = persistStore(pins: [], collections: [])
        refreshBackupList()
    }

    func refreshBackupList() {
        backups = PersistenceBackupStore.listBackups(namespace: LocalLibrarySchema.backupNamespace, defaults: defaults)
    }

    // MARK: - Search History

    func record(_ query: String) {
        let value = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(180))
        guard !value.isEmpty else { return }
        let rest = history.filter { $0.compare(value, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame }
        history = [value] + rest.prefix(11)
        defaults.set(history, forKey: LocalLibrarySchema.historyKey)
    }

    func removeHistoryItem(_ query: String) {
        history.removeAll { $0.compare(query, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame }
        defaults.set(history, forKey: LocalLibrarySchema.historyKey)
    }

    func recordRecentPlace(
        title: String,
        subtitle: String?,
        point: GeoPoint,
        provider: PlaceProviderKind = .appleMaps,
        externalID: PlaceIdentifier? = nil
    ) {
        let cleanTitle = String(title.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140))
        guard !cleanTitle.isEmpty else { return }
        // Respect provider storage terms: store only permitted identifier + title/coordinate snapshot.
        let rest = recentPlaces.filter { existing in
            let sameTitle = existing.title.compare(cleanTitle, options: [.caseInsensitive, .diacriticInsensitive]) == .orderedSame
            return !(sameTitle && existing.point.distance(to: point) < 40)
        }
        let entry = RecentPlaceEntry(
            title: cleanTitle,
            subtitle: subtitle,
            point: point,
            provider: provider,
            externalID: externalID
        )
        recentPlaces = [entry] + rest.prefix(9)
        if let data = try? Self.makeEncoder().encode(recentPlaces) {
            defaults.set(data, forKey: LocalLibrarySchema.recentPlacesKey)
        }
    }

    func removeRecentPlace(id: UUID) {
        recentPlaces.removeAll { $0.id == id }
        if let data = try? Self.makeEncoder().encode(recentPlaces) {
            defaults.set(data, forKey: LocalLibrarySchema.recentPlacesKey)
        }
    }

    func clearRecentPlaces() {
        recentPlaces = []
        defaults.removeObject(forKey: LocalLibrarySchema.recentPlacesKey)
    }

    func clearHistory() {
        history = []
        recentPlaces = []
        defaults.removeObject(forKey: LocalLibrarySchema.historyKey)
        defaults.removeObject(forKey: LocalLibrarySchema.recentPlacesKey)
    }

    // MARK: - Atomic Persistence

    @discardableResult
    func commitValidatedPayload(pins nextPins: [SavedPin], collections nextCollections: [SavedCollection]) -> Bool {
        let sanitized = Self.sanitizeConsistency(pins: nextPins, collections: nextCollections)
        return persistStore(pins: sanitized.pins, collections: sanitized.collections)
    }

    @discardableResult
    private func persistStore(pins nextPins: [SavedPin], collections nextCollections: [SavedCollection]) -> Bool {
        guard !healthState.isWriteProtected else { return false }
        let encoder = Self.makeEncoder()
        let envelope = VersionedStorageEnvelope(
            schemaVersion: LocalLibrarySchema.currentVersion,
            savedAt: Date(),
            payload: LocalLibraryPayload(pins: nextPins, collections: nextCollections)
        )
        do {
            let encoded = try encoder.encode(envelope)
            defaults.set(encoded, forKey: LocalLibrarySchema.storeKey)
            pins = nextPins
            collections = nextCollections
            return true
        } catch {
            Diagnostics.persistence.error("Unable to encode the local library store")
            return false
        }
    }

    static func sanitizeConsistency(pins: [SavedPin], collections: [SavedCollection]) -> LocalLibraryPayload {
        var seenCollectionIDs = Set<UUID>()
        let uniqueCollections = collections.filter { seenCollectionIDs.insert($0.id).inserted }
        var seenPinIDs = Set<UUID>()
        var hasHome = false
        var hasWork = false
        var cleanedPins: [SavedPin] = []
        cleanedPins.reserveCapacity(pins.count)

        for pin in pins {
            guard pin.reference.isValid, seenPinIDs.insert(pin.id).inserted else { continue }
            if pin.role == .home {
                if hasHome { continue }
                hasHome = true
            } else if pin.role == .work {
                if hasWork { continue }
                hasWork = true
            }
            let validCollectionID: UUID? = if pin.role == .favorite, let cid = pin.collectionID, seenCollectionIDs.contains(cid) {
                cid
            } else {
                nil
            }
            cleanedPins.append(SavedPin(
                id: pin.id,
                reference: pin.reference,
                name: pin.name,
                role: pin.role,
                note: pin.note,
                collectionID: validCollectionID,
                coordinate: pin.coordinate,
                createdAt: pin.createdAt,
                provider: pin.provider
            ))
        }
        return LocalLibraryPayload(pins: cleanedPins, collections: uniqueCollections)
    }

    private static func attemptPartialEnvelopeRecovery(
        from data: Data,
        decoder: JSONDecoder
    ) -> (pins: [SavedPin], collections: [SavedCollection], droppedCount: Int)? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payloadObj = root["payload"] as? [String: Any] else { return nil }
        let rawPins = payloadObj["pins"] as? [Any] ?? []
        let rawCollections = payloadObj["collections"] as? [Any] ?? []
        let pinResult = LossyArrayDecoder.decodeArray(SavedPin.self, from: rawPins, decoder: decoder)
        let colResult = LossyArrayDecoder.decodeArray(SavedCollection.self, from: rawCollections, decoder: decoder)
        let totalRecovered = pinResult.valid.count + colResult.valid.count
        guard totalRecovered > 0 else { return nil }
        return (pinResult.valid, colResult.valid, pinResult.droppedCount + colResult.droppedCount)
    }

    private static func makeLegacyBackupBlob(pinsData: Data?, collectionsData: Data?) -> Data? {
        var obj: [String: Any] = [:]
        if let pinsData, let parsed = try? JSONSerialization.jsonObject(with: pinsData) {
            obj["pins"] = parsed
        }
        if let collectionsData, let parsed = try? JSONSerialization.jsonObject(with: collectionsData) {
            obj["collections"] = parsed
        }
        guard !obj.isEmpty, JSONSerialization.isValidJSONObject(obj) else { return pinsData ?? collectionsData }
        return try? JSONSerialization.data(withJSONObject: obj)
    }

    static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}
