import Foundation

enum LibraryImportMode: String, CaseIterable, Sendable {
    case merge
    case replace
}

enum LibraryImportError: Error, Equatable, Sendable {
    case archiveTooLarge(bytes: Int, limit: Int)
    case invalidJSON
    case unsupportedSchemaVersion(Int)
    case tooManyItems(pins: Int, collections: Int)
    case invalidCoordinates
    case noValidItems
    case corruptedItemsRequireConfirmation(count: Int)
    case writeProtectedLibrary
    case encodingFailed
}

struct LibraryImportPreview: Equatable, Identifiable, Sendable {
    let id = UUID()
    let schemaVersion: Int
    let validCollections: [SavedCollection]
    let validPins: [SavedPin]
    let newCollectionCount: Int
    let newPinCount: Int
    let duplicateCollectionCount: Int
    let duplicatePinCount: Int
    let invalidItemCount: Int
    let invalidItemReasons: [String]
}

enum LibraryImportLimits {
    static let maxArchiveBytes = 5 * 1024 * 1024 // 5 MB
    static let maxPins = 5_000
    static let maxCollections = 200
    static let supportedVersions = 1...2
}

extension LocalLibrary {
    func exportArchiveData() throws -> Data {
        let archive = SavedLibraryArchive(
            version: LocalLibrarySchema.currentVersion,
            exportedAt: Date(),
            collections: collections,
            pins: pins
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(archive)
    }

    func previewImport(_ data: Data, mode: LibraryImportMode = .merge) throws -> LibraryImportPreview {
        try Self.validateImport(data, existingCollections: collections, existingPins: pins, mode: mode)
    }

    /// Off-MainActor archive decoding and validation (DATA-002). Returns an immutable preview
    /// snapshot while keeping `commitImport` an atomic MainActor write.
    func previewImportAsync(_ data: Data, mode: LibraryImportMode = .merge) async throws -> LibraryImportPreview {
        let existingCollections = collections
        let existingPins = pins
        return try await Task.detached(priority: .userInitiated) {
            try Self.validateImport(data, existingCollections: existingCollections, existingPins: existingPins, mode: mode)
        }.value
    }

    nonisolated static func validateImport(
        _ data: Data,
        existingCollections: [SavedCollection],
        existingPins: [SavedPin],
        mode: LibraryImportMode = .merge
    ) throws -> LibraryImportPreview {
        if data.count > LibraryImportLimits.maxArchiveBytes {
            throw LibraryImportError.archiveTooLarge(bytes: data.count, limit: LibraryImportLimits.maxArchiveBytes)
        }

        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw LibraryImportError.invalidJSON
        }

        let rawVersion = (root["version"] as? Int) ?? (root["schemaVersion"] as? Int)
        guard let version = rawVersion else {
            throw LibraryImportError.invalidJSON
        }
        guard LibraryImportLimits.supportedVersions.contains(version) else {
            throw LibraryImportError.unsupportedSchemaVersion(version)
        }

        guard let rawCollections = root["collections"] as? [Any],
              let rawPins = root["pins"] as? [Any] else {
            throw LibraryImportError.invalidJSON
        }

        if rawPins.count > LibraryImportLimits.maxPins || rawCollections.count > LibraryImportLimits.maxCollections {
            throw LibraryImportError.tooManyItems(pins: rawPins.count, collections: rawCollections.count)
        }

        let decoder = Self.makeImportDecoder()
        var validCollections: [SavedCollection] = []
        var archiveCollectionIDs = Set<UUID>()
        var duplicateCollections = 0
        var invalidReasons: [String] = []

        for rawCollection in rawCollections {
            guard JSONSerialization.isValidJSONObject(rawCollection),
                  let itemData = try? JSONSerialization.data(withJSONObject: rawCollection),
                  let decoded = try? decoder.decode(SavedCollection.self, from: itemData) else {
                invalidReasons.append("invalid-collection")
                continue
            }
            let trimmedName = decoded.name.trimmingCharacters(in: .whitespacesAndNewlines)
            let cleanedHex = decoded.colorHex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
            let hexValid = cleanedHex.count == 6 && UInt64(cleanedHex, radix: 16) != nil
            guard !trimmedName.isEmpty, !decoded.icon.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, hexValid else {
                invalidReasons.append("invalid-collection-fields")
                continue
            }
            if !archiveCollectionIDs.insert(decoded.id).inserted {
                duplicateCollections += 1
                continue
            }
            var sanitized = decoded
            sanitized.name = String(trimmedName.prefix(48))
            sanitized.colorHex = cleanedHex.uppercased()
            validCollections.append(sanitized)
        }

        let existingCollectionIDs = Set(existingCollections.map(\.id))
        let allowedCollectionIDs: Set<UUID> = mode == .merge
            ? existingCollectionIDs.union(archiveCollectionIDs)
            : archiveCollectionIDs

        var validPins: [SavedPin] = []
        var archivePinIDs = Set<UUID>()
        var archivePinKeys = Set<String>()
        var duplicatePins = 0
        var coordinateRejections = 0

        for rawPin in rawPins {
            guard JSONSerialization.isValidJSONObject(rawPin),
                  let dict = rawPin as? [String: Any] else {
                invalidReasons.append("invalid-pin-structure")
                continue
            }

            if Self.containsInvalidNumericCoordinates(in: dict) {
                coordinateRejections += 1
                invalidReasons.append("invalid-coordinates")
                continue
            }

            guard let itemData = try? JSONSerialization.data(withJSONObject: dict),
                  let decoded = try? decoder.decode(SavedPin.self, from: itemData) else {
                invalidReasons.append("invalid-pin-decode")
                continue
            }

            guard decoded.reference.isValid else {
                coordinateRejections += 1
                invalidReasons.append("invalid-reference")
                continue
            }
            if let coord = decoded.coordinate,
               (!coord.latitude.isFinite || !coord.longitude.isFinite || abs(coord.latitude) > 90 || abs(coord.longitude) > 180) {
                coordinateRejections += 1
                invalidReasons.append("invalid-coordinates")
                continue
            }

            // Detect duplicate identifiers or exact same reference+role within the archive itself.
            let refKey = Self.exactDeduplicationKey(for: decoded)
            if !archivePinIDs.insert(decoded.id).inserted || !archivePinKeys.insert(refKey).inserted {
                duplicatePins += 1
                continue
            }

            let linkedCollectionID: UUID? = if decoded.role == .favorite,
                                               let cid = decoded.collectionID,
                                               allowedCollectionIDs.contains(cid) {
                cid
            } else {
                nil
            }

            let cleanName = String(decoded.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            let cleanNote = decoded.note.map { String($0.trimmingCharacters(in: .whitespacesAndNewlines).prefix(280)) }
            let normalizedNote = (cleanNote?.isEmpty == true) ? nil : cleanNote

            validPins.append(SavedPin(
                id: decoded.id,
                reference: decoded.reference,
                name: cleanName,
                role: decoded.role,
                note: normalizedNote,
                collectionID: linkedCollectionID,
                coordinate: decoded.coordinate,
                createdAt: decoded.createdAt ?? Date(),
                provider: decoded.provider
            ))
        }

        if validPins.isEmpty && validCollections.isEmpty && (!rawPins.isEmpty || !rawCollections.isEmpty) {
            if coordinateRejections > 0 && coordinateRejections == invalidReasons.count {
                throw LibraryImportError.invalidCoordinates
            }
            throw LibraryImportError.noValidItems
        }

        let newCollectionsCount: Int
        let newPinsCount: Int
        if mode == .replace {
            newCollectionsCount = validCollections.count
            newPinsCount = validPins.count
        } else {
            newCollectionsCount = validCollections.filter { !existingCollectionIDs.contains($0.id) }.count
            duplicateCollections += validCollections.count - newCollectionsCount

            let existingIDs = Set(existingPins.map(\.id))
            let existingKeys = Set(existingPins.map(Self.exactDeduplicationKey(for:)))
            var added = 0
            for pin in validPins {
                // Intelligent deduplication: ONLY exact ID or exact reference+role match.
                // Never merge two distinct nearby places purely by similar name/distance!
                if existingIDs.contains(pin.id) || existingKeys.contains(Self.exactDeduplicationKey(for: pin)) {
                    duplicatePins += 1
                } else {
                    added += 1
                }
            }
            newPinsCount = added
        }

        return LibraryImportPreview(
            schemaVersion: version,
            validCollections: validCollections,
            validPins: validPins,
            newCollectionCount: newCollectionsCount,
            newPinCount: newPinsCount,
            duplicateCollectionCount: duplicateCollections,
            duplicatePinCount: duplicatePins,
            invalidItemCount: invalidReasons.count,
            invalidItemReasons: invalidReasons
        )
    }

    @discardableResult
    func commitImport(
        _ preview: LibraryImportPreview,
        mode: LibraryImportMode = .merge,
        allowPartialCorruptedItems: Bool = false
    ) throws -> (collectionsAdded: Int, pinsAdded: Int) {
        guard !healthState.isWriteProtected else {
            throw LibraryImportError.writeProtectedLibrary
        }
        if preview.invalidItemCount > 0 && !allowPartialCorruptedItems {
            throw LibraryImportError.corruptedItemsRequireConfirmation(count: preview.invalidItemCount)
        }

        // Automatic safety backup BEFORE every import (both merge and replace).
        _ = createSafetyBackup(reason: mode == .replace ? .preReplace : .preImport)

        let nextCollections: [SavedCollection]
        let nextPins: [SavedPin]
        let collectionsAdded: Int
        let pinsAdded: Int

        switch mode {
        case .replace:
            nextCollections = preview.validCollections
            nextPins = preview.validPins
            collectionsAdded = nextCollections.count
            pinsAdded = nextPins.count

        case .merge:
            var mergedCollections = collections
            var existingCollectionIDs = Set(collections.map(\.id))
            var addedColCount = 0
            for col in preview.validCollections where existingCollectionIDs.insert(col.id).inserted {
                mergedCollections.append(col)
                addedColCount += 1
            }

            var mergedPins = pins
            var existingPinIDs = Set(pins.map(\.id))
            var existingPinKeys = Set(pins.map(Self.exactDeduplicationKey(for:)))
            var addedPinCount = 0

            for pin in preview.validPins {
                let key = Self.exactDeduplicationKey(for: pin)
                guard !existingPinIDs.contains(pin.id), !existingPinKeys.contains(key) else { continue }
                let validCol = pin.collectionID.flatMap { existingCollectionIDs.contains($0) ? $0 : nil }
                let readyPin = SavedPin(
                    id: pin.id,
                    reference: pin.reference,
                    name: pin.name,
                    role: pin.role,
                    note: pin.note,
                    collectionID: validCol,
                    coordinate: pin.coordinate,
                    createdAt: pin.createdAt,
                    provider: pin.provider
                )
                mergedPins.append(readyPin)
                existingPinIDs.insert(readyPin.id)
                existingPinKeys.insert(key)
                addedPinCount += 1
            }

            nextCollections = mergedCollections
            nextPins = mergedPins
            collectionsAdded = addedColCount
            pinsAdded = addedPinCount
        }

        // Atomic write: if persistence fails, throw without leaving partial mutations.
        guard commitValidatedPayload(pins: nextPins, collections: nextCollections) else {
            throw LibraryImportError.encodingFailed
        }
        refreshBackupList()
        return (collectionsAdded, pinsAdded)
    }

    @discardableResult
    func importArchiveData(
        _ data: Data,
        mode: LibraryImportMode = .merge,
        allowPartialCorruptedItems: Bool = false
    ) throws -> (collectionsAdded: Int, pinsAdded: Int) {
        let preview = try previewImport(data, mode: mode)
        return try commitImport(preview, mode: mode, allowPartialCorruptedItems: allowPartialCorruptedItems)
    }

    nonisolated private static func makeImportDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    nonisolated private static func exactDeduplicationKey(for pin: SavedPin) -> String {
        switch pin.reference {
        case let .apple(id):
            return "apple|\(pin.role.rawValue)|\(id)"
        case let .openPlace(provider, id, _):
            return "open|\(provider.rawValue)|\(pin.role.rawValue)|\(id)"
        case let .coordinate(point):
            return String(format: "coord|%@|%.6f|%.6f", pin.role.rawValue, point.latitude, point.longitude)
        }
    }

    nonisolated private static func containsInvalidNumericCoordinates(in dict: [String: Any]) -> Bool {
        if let coord = dict["coordinate"] as? [String: Any], !isValidCoordDict(coord) {
            return true
        }
        if let ref = dict["reference"] as? [String: Any] {
            if let coordWrap = ref["coordinate"] as? [String: Any],
               let pointDict = coordWrap["_0"] as? [String: Any],
               !isValidCoordDict(pointDict) {
                return true
            }
            if let openWrap = ref["openPlace"] as? [String: Any],
               let pointDict = openWrap["point"] as? [String: Any],
               !isValidCoordDict(pointDict) {
                return true
            }
        }
        return false
    }

    nonisolated private static func isValidCoordDict(_ dict: [String: Any]) -> Bool {
        guard let lat = dict["latitude"] as? Double,
              let lon = dict["longitude"] as? Double else { return false }
        return lat.isFinite && lon.isFinite && abs(lat) <= 90 && abs(lon) <= 180
    }
}
