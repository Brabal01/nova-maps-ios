import SwiftUI
import XCTest
@testable import NovaMaps

final class SettingsAndLibraryTests: XCTestCase {
    func testAutomaticNightUsesLocalDayBoundaries() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Prague"))
        let day = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 11, day: 30)))
        func at(_ hour: Int, _ minute: Int) throws -> Date {
            try XCTUnwrap(calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day))
        }
        XCTAssertEqual(Appearance.scheduled.colorScheme(at: try at(6, 59), calendar: calendar), .dark)
        XCTAssertEqual(Appearance.scheduled.colorScheme(at: try at(7, 0), calendar: calendar), .light)
        XCTAssertEqual(Appearance.scheduled.colorScheme(at: try at(18, 59), calendar: calendar), .light)
        XCTAssertEqual(Appearance.scheduled.colorScheme(at: try at(19, 0), calendar: calendar), .dark)
        XCTAssertNil(Appearance.system.colorScheme(at: day))
    }

    func testExplicitDistanceUnits() {
        let locale = Locale(identifier: "en_US")
        XCTAssertTrue(DistanceUnits.metric.format(meters: 1_500, locale: locale).contains("km"))
        XCTAssertTrue(DistanceUnits.imperial.format(meters: 2_000, locale: locale).contains("mi"))
        XCTAssertTrue(DistanceUnits.system.format(meters: 100, locale: locale).contains("ft"))
    }

    @MainActor
    func testSettingsPersist() async throws {
        let suite = "NovaMapsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let settings = MapSettings(defaults: defaults)
        XCTAssertEqual(settings.style, .standard)
        settings.style = .hybrid
        settings.traffic = true
        settings.haptics = false
        let restored = MapSettings(defaults: defaults)
        XCTAssertEqual(restored.style, .hybrid)
        XCTAssertTrue(restored.traffic)
        XCTAssertFalse(restored.haptics)
    }

    @MainActor
    func testRetiredGoogleSearchPreferenceMigratesToAutomaticHybrid() throws {
        let suite = "NovaMapsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("googlePlaces", forKey: "search.provider")

        let settings = MapSettings(defaults: defaults)
        XCTAssertEqual(settings.searchProvider, .automaticHybrid)
        XCTAssertEqual(defaults.string(forKey: "search.provider"),
                       PlaceProviderPreference.automaticHybrid.rawValue)
        XCTAssertFalse(PlaceProviderPreference.allCases.contains { $0.rawValue == "googlePlaces" })

        let reloaded = MapSettings(defaults: defaults)
        XCTAssertEqual(reloaded.searchProvider, .automaticHybrid)
    }

    @MainActor
    func testSavedGooglePlaceIdentitySurvivesWithoutGoogleTransport() throws {
        let suite = "NovaMapsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let point = try XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        let library = LocalLibrary(defaults: defaults)
        library.save(
            reference: .openPlace(provider: .googlePlaces, id: "legacy-google-place", point: point),
            name: "Legacy Google pin",
            role: .favorite
        )

        let restored = LocalLibrary(defaults: defaults)
        let pin = try XCTUnwrap(restored.pins.first)
        XCTAssertEqual(pin.name, "Legacy Google pin")
        XCTAssertEqual(pin.reference,
                       .openPlace(provider: .googlePlaces, id: "legacy-google-place", point: point))

        let selection = MapSelection(
            point: point,
            name: pin.name,
            provider: .googlePlaces,
            externalID: PlaceIdentifier(provider: .googlePlaces, rawValue: "legacy-google-place")
        )
        XCTAssertEqual(selection.reference,
                       .openPlace(provider: .googlePlaces, id: "legacy-google-place", point: point))
        XCTAssertFalse(PlaceEnrichmentPolicy.isEligible(selection))
    }

    @MainActor
    func testSavedRolesAndHistoryPersist() async throws {
        let suite = "NovaMapsTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = LocalLibrary(defaults: defaults)
        let point = try XCTUnwrap(GeoPoint(latitude: 49.5938, longitude: 17.2509))
        library.save(reference: .coordinate(point), name: "First home", role: .home)
        library.save(reference: .apple("fixture-place-id"), name: "New home", role: .home)
        library.save(reference: .coordinate(point), name: "Favorite", role: .favorite)
        library.save(reference: .coordinate(point), name: "Same favorite", role: .favorite)
        for index in 0..<20 { library.record("Query \(index)") }
        library.record("  QUERY 19  ")

        let restored = LocalLibrary(defaults: defaults)
        XCTAssertEqual(restored.pins.count, 2)
        XCTAssertEqual(restored.pins.first?.name, "Same favorite")
        XCTAssertEqual(restored.pins.last?.reference, .apple("fixture-place-id"))
        XCTAssertEqual(restored.history.count, 12)
        XCTAssertEqual(restored.history.first, "QUERY 19")
        restored.clearHistory()
        restored.remove(try XCTUnwrap(restored.pins.first))
        let final = LocalLibrary(defaults: defaults)
        XCTAssertTrue(final.history.isEmpty)
        XCTAssertEqual(final.pins.count, 1)
    }
}
