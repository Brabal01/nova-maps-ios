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
    }
}

struct SavedLibraryArchive: Codable, Sendable {
    let version: Int
    let exportedAt: Date
    let collections: [SavedCollection]
    let pins: [SavedPin]
}

@MainActor @Observable
final class LocalLibrary {
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var pins: [SavedPin]
    private(set) var collections: [SavedCollection]
    private(set) var history: [String]
    private static let pinsKey = "library.pins.v1"
    private static let collectionsKey = "library.collections.v1"
    private static let historyKey = "library.history.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        history = defaults.stringArray(forKey: Self.historyKey) ?? []
        if let data = defaults.data(forKey: Self.pinsKey) {
            do {
                pins = try JSONDecoder().decode([SavedPin].self, from: data)
            } catch {
                Diagnostics.persistence.error("Unable to decode the local pin library")
                pins = []
            }
        } else {
            pins = []
        }
        if let data = defaults.data(forKey: Self.collectionsKey) {
            do {
                collections = try JSONDecoder().decode([SavedCollection].self, from: data)
            } catch {
                Diagnostics.persistence.error("Unable to decode the local collections library")
                collections = []
            }
        } else {
            collections = []
        }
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
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let cleanNote = note.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(280)) }
        let normalizedNote = (cleanNote?.isEmpty == true) ? nil : cleanNote
        let targetCollection = role == .favorite ? collectionID : nil
        let updated = pins.filter {
            $0.role != role || (role == .favorite && $0.reference != reference)
        }
        let pin = SavedPin(
            id: UUID(),
            reference: reference,
            name: cleanName,
            role: role,
            note: normalizedNote,
            collectionID: targetCollection,
            coordinate: coordinate ?? reference.coordinateHint,
            createdAt: Date(),
            provider: provider
        )
        persistPins([pin] + updated)
    }

    func updatePin(_ pin: SavedPin, name: String, note: String?, role: SavedPinRole, collectionID: UUID?) {
        let cleanName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let cleanNote = note.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(280)) }
        let normalizedNote = (cleanNote?.isEmpty == true) ? nil : cleanNote
        let targetCollection = role == .favorite ? collectionID : nil

        let updated = pins.compactMap { existing -> SavedPin? in
            if existing.id == pin.id {
                return SavedPin(
                    id: existing.id,
                    reference: existing.reference,
                    name: cleanName,
                    role: role,
                    note: normalizedNote,
                    collectionID: targetCollection,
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
        persistPins(updated)
    }

    func movePin(_ pin: SavedPin, toCollectionID collectionID: UUID?) {
        updatePin(pin, name: pin.name, note: pin.note, role: .favorite, collectionID: collectionID)
    }

    func remove(_ pin: SavedPin) {
        persistPins(pins.filter { $0.id != pin.id })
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
        persistCollections(collections + [collection])
        return collection
    }

    func updateCollection(_ collection: SavedCollection) {
        let updated = collections.map { $0.id == collection.id ? collection : $0 }
        persistCollections(updated)
    }

    func toggleCollectionOnMap(_ collectionID: UUID) {
        let updated = collections.map { item -> SavedCollection in
            guard item.id == collectionID else { return item }
            var copy = item
            copy.isVisibleOnMap.toggle()
            return copy
        }
        persistCollections(updated)
    }

    func deleteCollection(_ collection: SavedCollection) {
        persistCollections(collections.filter { $0.id != collection.id })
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
        persistPins(updatedPins)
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

    func exportArchiveData() throws -> Data {
        let archive = SavedLibraryArchive(
            version: 1,
            exportedAt: Date(),
            collections: collections,
            pins: pins
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    @discardableResult
    func importArchiveData(_ data: Data) throws -> (collectionsAdded: Int, pinsAdded: Int) {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let archive = try decoder.decode(SavedLibraryArchive.self, from: data)

        var nextCollections = collections
        var existingCollectionIDs = Set(collections.map(\.id))
        var collectionsAdded = 0
        for item in archive.collections where !existingCollectionIDs.contains(item.id) {
            nextCollections.append(item)
            existingCollectionIDs.insert(item.id)
            collectionsAdded += 1
        }
        if collectionsAdded > 0 {
            persistCollections(nextCollections)
        }

        var nextPins = pins
        var pinsAdded = 0
        for imported in archive.pins {
            let exists = nextPins.contains { $0.reference == imported.reference && $0.role == imported.role }
            guard !exists else { continue }
            let validCollection = imported.collectionID.flatMap { existingCollectionIDs.contains($0) ? $0 : nil }
            let pin = SavedPin(
                id: UUID(),
                reference: imported.reference,
                name: imported.name,
                role: imported.role,
                note: imported.note,
                collectionID: validCollection,
                coordinate: imported.coordinate,
                createdAt: imported.createdAt ?? Date(),
                provider: imported.provider
            )
            nextPins.append(pin)
            pinsAdded += 1
        }
        if pinsAdded > 0 {
            persistPins(nextPins)
        }
        return (collectionsAdded, pinsAdded)
    }

    func record(_ query: String) {
        let value = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(180))
        guard !value.isEmpty else { return }
        let rest = history.filter { $0.compare(value, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame }
        history = [value] + rest.prefix(11)
        defaults.set(history, forKey: Self.historyKey)
    }

    func clearHistory() {
        history = []
        defaults.removeObject(forKey: Self.historyKey)
    }

    private func persistPins(_ updated: [SavedPin]) {
        do {
            defaults.set(try JSONEncoder().encode(updated), forKey: Self.pinsKey)
            pins = updated
        } catch {
            Diagnostics.persistence.error("Unable to encode the local pin library")
        }
    }

    private func persistCollections(_ updated: [SavedCollection]) {
        do {
            defaults.set(try JSONEncoder().encode(updated), forKey: Self.collectionsKey)
            collections = updated
        } catch {
            Diagnostics.persistence.error("Unable to encode the local collections library")
        }
    }
}
