import Foundation
import XCTest
@testable import NovaMaps

@MainActor
final class PersistenceSafetyAndImportTests: XCTestCase {
    private func makeIsolatedDefaults() -> (UserDefaults, String) {
        let suite = "cz.novamaps.tests.v61.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        return (defaults, suite)
    }

    // MARK: - Persistence & Migration (F-003)

    func testCorruptedPinBlobIsBackedUpNotOverwritten() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let corruptedRaw = Data("{not valid json!!!".utf8)
        defaults.set(corruptedRaw, forKey: LocalLibrarySchema.storeKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertTrue(library.healthState.isWriteProtected)
        if case .writeProtectedCorrupted = library.healthState {
            // expected
        } else {
            XCTFail("Expected writeProtectedCorrupted, got \(library.healthState)")
        }

        // Quarantine backup MUST hold exact original raw bytes
        let quarantine = PersistenceBackupStore.loadQuarantine(
            namespace: LocalLibrarySchema.backupNamespace,
            defaults: defaults
        )
        XCTAssertEqual(quarantine?.rawPayload, corruptedRaw)

        // Attempting to save must NOT overwrite the protected corrupted blob
        library.save(reference: .coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!), name: "New Pin", role: .favorite)
        XCTAssertEqual(defaults.data(forKey: LocalLibrarySchema.storeKey), corruptedRaw)
        XCTAssertTrue(library.pins.isEmpty)
    }

    func testSinglyBadPinDoesNotDropOthers() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let mixedLegacyJSON = """
        [
          {
            "id": "11111111-1111-1111-1111-111111111111",
            "reference": { "coordinate": { "_0": { "latitude": 49.5938, "longitude": 17.2509 } } },
            "name": "Valid Cafe",
            "role": "favorite"
          },
          {
            "id": "NOT-A-UUID",
            "reference": { "coordinate": { "_0": { "latitude": 999.0, "longitude": 999.0 } } },
            "name": "Corrupted Entry",
            "role": "invalid_role"
          },
          {
            "id": "22222222-2222-2222-2222-222222222222",
            "reference": { "apple": { "_0": "I1234567890" } },
            "name": "Valid Apple Place",
            "role": "home"
          }
        ]
        """.data(using: .utf8)!
        defaults.set(mixedLegacyJSON, forKey: LocalLibrarySchema.legacyPinsKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertEqual(library.pins.count, 2)
        XCTAssertEqual(Set(library.pins.map(\.name)), Set(["Valid Cafe", "Valid Apple Place"]))
        if case let .recoveredPartial(recovered, dropped, _) = library.healthState {
            XCTAssertEqual(recovered, 2)
            XCTAssertEqual(dropped, 1)
        } else {
            XCTFail("Expected recoveredPartial health state, got \(library.healthState)")
        }
        XCTAssertNotNil(PersistenceBackupStore.loadQuarantine(namespace: LocalLibrarySchema.backupNamespace, defaults: defaults))
    }

    func testLegacyPinsDecodeIntoCurrentSchema() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let legacyPins = """
        [
          {
            "id": "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa",
            "reference": { "coordinate": { "_0": { "latitude": 50.0755, "longitude": 14.4378 } } },
            "name": "Prague Center",
            "role": "favorite"
          }
        ]
        """.data(using: .utf8)!
        defaults.set(legacyPins, forKey: LocalLibrarySchema.legacyPinsKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertEqual(library.healthState, .healthy)
        XCTAssertEqual(library.pins.count, 1)
        XCTAssertEqual(library.pins.first?.name, "Prague Center")

        // Verify v2 schema envelope was written
        let storeData = try XCTUnwrap(defaults.data(forKey: LocalLibrarySchema.storeKey))
        let probe = try LocalLibrary.makeDecoder().decode(SchemaVersionProbe.self, from: storeData)
        XCTAssertEqual(probe.schemaVersion, LocalLibrarySchema.currentVersion)
        XCTAssertFalse(library.backups.isEmpty)
    }

    func testLegacyCollectionsMigration() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let colID = UUID()
        let collection = SavedCollection(id: colID, name: "Coffee", icon: "cup.and.saucer.fill", colorHex: "FF9F0A", isVisibleOnMap: true)
        let pin = SavedPin(
            id: UUID(),
            reference: .coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!),
            name: "Best Espresso",
            role: .favorite,
            note: "Great flat white",
            collectionID: colID
        )
        defaults.set(try JSONEncoder().encode([collection]), forKey: LocalLibrarySchema.legacyCollectionsKey)
        defaults.set(try JSONEncoder().encode([pin]), forKey: LocalLibrarySchema.legacyPinsKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertEqual(library.healthState, .healthy)
        XCTAssertEqual(library.collections.count, 1)
        XCTAssertEqual(library.collections.first?.name, "Coffee")
        XCTAssertEqual(library.collections.first?.colorHex, "FF9F0A")
        XCTAssertEqual(library.collections.first?.isVisibleOnMap, true)
        XCTAssertEqual(library.pins.first?.collectionID, colID)
        XCTAssertEqual(library.pins.first?.note, "Great flat white")
    }

    func testUnknownFutureSchemaPreservesOriginalData() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let futureBlob = """
        {
          "schemaVersion": 99,
          "savedAt": "2030-01-01T00:00:00Z",
          "payload": { "pins": [], "collections": [], "futureField": "keep-me" }
        }
        """.data(using: .utf8)!
        defaults.set(futureBlob, forKey: LocalLibrarySchema.storeKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertTrue(library.healthState.isWriteProtected)
        if case let .writeProtectedFutureSchema(found, supported, _) = library.healthState {
            XCTAssertEqual(found, 99)
            XCTAssertEqual(supported, LocalLibrarySchema.currentVersion)
        } else {
            XCTFail("Expected writeProtectedFutureSchema, got \(library.healthState)")
        }

        // Write attempt must NOT overwrite the future blob
        library.save(reference: .coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!), name: "Blocked", role: .favorite)
        XCTAssertEqual(defaults.data(forKey: LocalLibrarySchema.storeKey), futureBlob)
    }

    func testFailedMigrationDoesNotOverwriteOriginalData() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let brokenLegacy = Data("<<<totally-broken-legacy-payload>>>".utf8)
        defaults.set(brokenLegacy, forKey: LocalLibrarySchema.legacyPinsKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertTrue(library.healthState.isWriteProtected)
        // Original legacy blob remains completely untouched and no empty v2 store overwrote it
        XCTAssertEqual(defaults.data(forKey: LocalLibrarySchema.legacyPinsKey), brokenLegacy)
        XCTAssertNil(defaults.data(forKey: LocalLibrarySchema.storeKey))
    }

    func testDowngradeProtection() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let futureVersion = LocalLibrarySchema.currentVersion + 3
        let futureBlob = """
        { "schemaVersion": \(futureVersion), "savedAt": "2028-05-01T12:00:00Z", "payload": {} }
        """.data(using: .utf8)!
        defaults.set(futureBlob, forKey: LocalLibrarySchema.storeKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertTrue(library.healthState.isWriteProtected)
        _ = library.createCollection(name: "Should Not Persist")
        XCTAssertEqual(defaults.data(forKey: LocalLibrarySchema.storeKey), futureBlob)
        XCTAssertTrue(library.collections.isEmpty)
    }

    func testHomeAndWorkRolesSurviveMigration() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let home = SavedPin(id: UUID(), reference: .coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!), name: "My Home", role: .home)
        let work = SavedPin(id: UUID(), reference: .apple("WORK-APPLE-ID"), name: "My Office", role: .work)
        defaults.set(try JSONEncoder().encode([home, work]), forKey: LocalLibrarySchema.legacyPinsKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertEqual(library.pins.first { $0.role == .home }?.name, "My Home")
        XCTAssertEqual(library.pins.first { $0.role == .work }?.name, "My Office")

        // Reload from v2 store to confirm persistence
        let reloaded = LocalLibrary(defaults: defaults)
        XCTAssertEqual(reloaded.pins.first { $0.role == .home }?.name, "My Home")
        XCTAssertEqual(reloaded.pins.first { $0.role == .work }?.name, "My Office")
    }

    func testCollectionRelationshipsSurviveMigration() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let colA = SavedCollection(name: "Trips", icon: "car.fill", colorHex: "34C759", isVisibleOnMap: true)
        let pinLinked = SavedPin(id: UUID(), reference: .coordinate(GeoPoint(latitude: 49.1, longitude: 16.6)!), name: "Brno", role: .favorite, collectionID: colA.id)
        let pinOrphan = SavedPin(id: UUID(), reference: .coordinate(GeoPoint(latitude: 50.1, longitude: 14.4)!), name: "Orphan", role: .favorite, collectionID: UUID())
        defaults.set(try JSONEncoder().encode([colA]), forKey: LocalLibrarySchema.legacyCollectionsKey)
        defaults.set(try JSONEncoder().encode([pinLinked, pinOrphan]), forKey: LocalLibrarySchema.legacyPinsKey)

        let library = LocalLibrary(defaults: defaults)
        XCTAssertEqual(library.pins.first { $0.name == "Brno" }?.collectionID, colA.id)
        XCTAssertNil(library.pins.first { $0.name == "Orphan" }?.collectionID)
    }

    func testRouteLibraryCorruptedBlobIsBackedUpNotOverwritten() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let corrupted = Data("not-valid-route-store".utf8)
        defaults.set(corrupted, forKey: RouteLibrarySchema.storeKey)

        let routes = RouteLibrary(defaults: defaults)
        XCTAssertTrue(routes.healthState.isWriteProtected)
        XCTAssertEqual(
            PersistenceBackupStore.loadQuarantine(namespace: RouteLibrarySchema.backupNamespace, defaults: defaults)?.rawPayload,
            corrupted
        )
        XCTAssertEqual(defaults.data(forKey: RouteLibrarySchema.storeKey), corrupted)
    }

    func testRouteLibraryMigratesLegacySavedAndRecentAndKeepsLegacyBlobs() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }

        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let start = try XCTUnwrap(GeoPoint(latitude: 49.0, longitude: 17.0))
        let savedDestination = try XCTUnwrap(GeoPoint(latitude: 49.1, longitude: 17.1))
        let recentDestination = try XCTUnwrap(GeoPoint(latitude: 49.2, longitude: 17.2))
        let savedItinerary = try makeItinerary(start: start, destination: savedDestination)
        let recentItinerary = try makeItinerary(start: start, destination: recentDestination)
        let saved = RouteRecord(
            id: UUID(), itinerary: savedItinerary, name: "Legacy saved",
            createdAt: now, lastUsedAt: now, isFavorite: true, notes: "Keep this note"
        )
        let recent = RouteRecord(
            id: UUID(), itinerary: recentItinerary, name: "",
            createdAt: now, lastUsedAt: now
        )
        // Legacy v1 used the default JSONEncoder date strategy; do not switch this to ISO-8601.
        let savedData = try JSONEncoder().encode([saved])
        let recentData = try JSONEncoder().encode([recent])
        defaults.set(savedData, forKey: RouteLibrarySchema.legacySavedKey)
        defaults.set(recentData, forKey: RouteLibrarySchema.legacyRecentKey)

        let library = RouteLibrary(defaults: defaults)
        XCTAssertEqual(library.healthState, .healthy)
        XCTAssertEqual(library.saved.count, 1)
        XCTAssertEqual(library.saved.first?.name, "Legacy saved")
        XCTAssertEqual(library.saved.first?.favorite, true)
        XCTAssertEqual(library.saved.first?.notes, "Keep this note")
        XCTAssertEqual(library.recent.count, 1)
        XCTAssertEqual(library.recent.first?.id, recent.id)

        // The v2 envelope is written, but both legacy blobs remain for rollback.
        let storeData = try XCTUnwrap(defaults.data(forKey: RouteLibrarySchema.storeKey))
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let envelope = try decoder.decode(VersionedStorageEnvelope<RouteLibraryPayload>.self, from: storeData)
        XCTAssertEqual(envelope.schemaVersion, RouteLibrarySchema.currentVersion)
        XCTAssertEqual(envelope.payload.saved.map(\.id), [saved.id])
        XCTAssertEqual(envelope.payload.recent.map(\.id), [recent.id])
        XCTAssertEqual(defaults.data(forKey: RouteLibrarySchema.legacySavedKey), savedData)
        XCTAssertEqual(defaults.data(forKey: RouteLibrarySchema.legacyRecentKey), recentData)
        XCTAssertNotNil(PersistenceBackupStore.listBackups(
            namespace: RouteLibrarySchema.backupNamespace, defaults: defaults
        ).first { $0.reason == .preMigration })

        let reloaded = RouteLibrary(defaults: defaults)
        XCTAssertEqual(reloaded.saved.first?.name, "Legacy saved")
        XCTAssertEqual(reloaded.recent.first?.id, recent.id)
    }

    // MARK: - Secure Import & Export (F-019)

    func testImportRejectsInvalidCoordinates() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)

        let badCoordJSON = """
        {
          "version": 2,
          "exportedAt": "2026-12-03T10:00:00Z",
          "collections": [],
          "pins": [
            {
              "id": "33333333-3333-3333-3333-333333333333",
              "reference": { "coordinate": { "_0": { "latitude": 120.5, "longitude": 17.25 } } },
              "name": "Impossible Latitude",
              "role": "favorite"
            }
          ]
        }
        """.data(using: .utf8)!

        XCTAssertThrowsError(try library.importArchiveData(badCoordJSON)) { error in
            XCTAssertEqual(error as? LibraryImportError, .invalidCoordinates)
        }
        XCTAssertTrue(library.pins.isEmpty)
    }

    func testImportRejectsUnsupportedSchema() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)

        let futureArchive = """
        { "version": 42, "exportedAt": "2026-12-03T10:00:00Z", "collections": [], "pins": [] }
        """.data(using: .utf8)!

        XCTAssertThrowsError(try library.importArchiveData(futureArchive)) { error in
            XCTAssertEqual(error as? LibraryImportError, .unsupportedSchemaVersion(42))
        }
    }

    func testImportRejectsOversizedArchive() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)

        let oversized = Data(repeating: 0x20, count: LibraryImportLimits.maxArchiveBytes + 1)
        XCTAssertThrowsError(try library.importArchiveData(oversized)) { error in
            if case .archiveTooLarge = error as? LibraryImportError {
                // expected
            } else {
                XCTFail("Expected archiveTooLarge, got \(error)")
            }
        }
    }

    func testMalformedImportPreservesExistingLibrary() {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)
        library.save(reference: .coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!), name: "Keep Me", role: .favorite)

        XCTAssertThrowsError(try library.importArchiveData(Data("{{broken".utf8)))
        XCTAssertEqual(library.pins.count, 1)
        XCTAssertEqual(library.pins.first?.name, "Keep Me")
    }

    func testDuplicateIdentifiersHandledSafely() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)

        let dupID = UUID().uuidString
        let dupJSON = """
        {
          "version": 2,
          "exportedAt": "2026-12-03T10:00:00Z",
          "collections": [],
          "pins": [
            {
              "id": "\(dupID)",
              "reference": { "coordinate": { "_0": { "latitude": 49.59, "longitude": 17.25 } } },
              "name": "First",
              "role": "favorite"
            },
            {
              "id": "\(dupID)",
              "reference": { "coordinate": { "_0": { "latitude": 49.60, "longitude": 17.26 } } },
              "name": "Duplicate ID",
              "role": "favorite"
            }
          ]
        }
        """.data(using: .utf8)!

        let preview = try library.previewImport(dupJSON)
        XCTAssertEqual(preview.newPinCount, 1)
        XCTAssertEqual(preview.duplicatePinCount, 1)
        let result = try library.commitImport(preview)
        XCTAssertEqual(result.pinsAdded, 1)
        XCTAssertEqual(library.pins.count, 1)
    }

    func testImportExportRoundTrip() throws {
        let (defaults1, suite1) = makeIsolatedDefaults()
        let (defaults2, suite2) = makeIsolatedDefaults()
        defer {
            defaults1.removePersistentDomain(forName: suite1)
            defaults2.removePersistentDomain(forName: suite2)
        }

        let source = LocalLibrary(defaults: defaults1)
        let col = source.createCollection(name: "Restaurants", icon: "fork.knife", colorHex: "FF3B30", isVisibleOnMap: true)
        source.save(reference: .coordinate(GeoPoint(latitude: 49.5938, longitude: 17.2509)!), name: "Bistro", role: .favorite, note: "Best lunch", collectionID: col.id)
        source.save(reference: .apple("HOME-ID"), name: "Home", role: .home)

        let exported = try source.exportArchiveData()
        let target = LocalLibrary(defaults: defaults2)
        let summary = try target.importArchiveData(exported)

        XCTAssertEqual(summary.collectionsAdded, 1)
        XCTAssertEqual(summary.pinsAdded, 2)
        XCTAssertEqual(target.collections.first?.name, "Restaurants")
        XCTAssertEqual(target.pins.first { $0.name == "Bistro" }?.note, "Best lunch")
        XCTAssertEqual(target.pins.first { $0.role == .home }?.name, "Home")
    }

    func testDistinctNearbyPlacesAreNotMerged() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)

        // Two distinct places right next to each other with similar names (Hotel Slavia vs Restaurace Slavia)
        library.save(
            reference: .apple("APPLE-HOTEL-SLAVIA"),
            name: "Hotel Slavia",
            role: .favorite,
            coordinate: GeoPoint(latitude: 49.59380, longitude: 17.25090)!
        )

        let archive = SavedLibraryArchive(
            version: 2,
            exportedAt: Date(),
            collections: [],
            pins: [
                SavedPin(
                    id: UUID(),
                    reference: .apple("APPLE-RESTAURACE-SLAVIA"),
                    name: "Restaurace Slavia",
                    role: .favorite,
                    coordinate: GeoPoint(latitude: 49.59385, longitude: 17.25095)!
                )
            ]
        )
        let data = try LocalLibrary.makeEncoder().encode(archive)
        let summary = try library.importArchiveData(data)

        XCTAssertEqual(summary.pinsAdded, 1)
        XCTAssertEqual(library.pins.count, 2)
        XCTAssertEqual(Set(library.pins.map(\.name)), Set(["Hotel Slavia", "Restaurace Slavia"]))
    }

    func testFailedImportIsAtomic() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)
        library.save(reference: .coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!), name: "Original", role: .favorite)

        // Archive containing 1 valid item and 1 corrupted item must fail unless user explicitly confirms partial import
        let mixedJSON = """
        {
          "version": 2,
          "exportedAt": "2026-12-03T10:00:00Z",
          "collections": [],
          "pins": [
            {
              "id": "44444444-4444-4444-4444-444444444444",
              "reference": { "coordinate": { "_0": { "latitude": 49.60, "longitude": 17.26 } } },
              "name": "Valid Addition",
              "role": "favorite"
            },
            {
              "id": "broken-uuid",
              "reference": {},
              "name": "Corrupt",
              "role": "favorite"
            }
          ]
        }
        """.data(using: .utf8)!

        XCTAssertThrowsError(try library.importArchiveData(mixedJSON, mode: .merge, allowPartialCorruptedItems: false)) { error in
            XCTAssertEqual(error as? LibraryImportError, .corruptedItemsRequireConfirmation(count: 1))
        }
        // Existing library must be 100% unchanged
        XCTAssertEqual(library.pins.count, 1)
        XCTAssertEqual(library.pins.first?.name, "Original")

        // With explicit confirmation, valid items import cleanly
        let confirmed = try library.importArchiveData(mixedJSON, mode: .merge, allowPartialCorruptedItems: true)
        XCTAssertEqual(confirmed.pinsAdded, 1)
        XCTAssertEqual(library.pins.count, 2)
    }

    func testReplaceModeCreatesBackupAndAllowsRestore() throws {
        let (defaults, suite) = makeIsolatedDefaults()
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)
        library.save(reference: .coordinate(GeoPoint(latitude: 49.59, longitude: 17.25)!), name: "Before Replace", role: .favorite)

        let replacement = SavedLibraryArchive(
            version: 2,
            exportedAt: Date(),
            collections: [],
            pins: [
                SavedPin(id: UUID(), reference: .coordinate(GeoPoint(latitude: 50.08, longitude: 14.43)!), name: "After Replace", role: .favorite)
            ]
        )
        let data = try LocalLibrary.makeEncoder().encode(replacement)
        _ = try library.importArchiveData(data, mode: .replace)

        XCTAssertEqual(library.pins.map(\.name), ["After Replace"])
        let backup = try XCTUnwrap(library.backups.first { $0.reason == .preReplace })
        try library.restoreBackup(id: backup.id)
        XCTAssertEqual(library.pins.map(\.name), ["Before Replace"])
    }

    private func makeItinerary(start: GeoPoint, destination: GeoPoint) throws -> RouteItinerary {
        try XCTUnwrap(RouteItinerary(draft: RouteDraft(
            start: .coordinate(start),
            destination: .coordinate(destination)
        )))
    }
}
