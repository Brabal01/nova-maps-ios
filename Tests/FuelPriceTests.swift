import Foundation
import XCTest
@testable import NovaMaps

/// Fuel price enrichment must stay truthful: one observation of one fuel kind at one physical
/// station, with its own publication time, its own unit and its own attribution.
@MainActor
final class FuelPriceTests: XCTestCase {
    // MARK: - Fixtures

    /// An anonymised French record in the exact shape the source publishes.
    private func frenchRecord(
        id: Int = 92_230_008,
        lat: Double = 48.9327,
        lon: Double = 2.3044,
        address: String = "192 Avenue Louis Roche",
        postalCode: String = "92230",
        city: String = "Gennevilliers",
        e10: String? = "1.999",
        e10Updated: String? = "2026-11-20T08:17:02+00:00",
        sp95: String? = "2.049",
        sp95Updated: String? = "2026-11-20T08:17:02+00:00",
        sp98: String? = "2.099",
        sp98Updated: String? = "2026-11-20T08:17:02+00:00",
        gazole: String? = "2.099",
        gazoleUpdated: String? = "2026-11-20T08:17:02+00:00",
        e85: String? = nil,
        e85Updated: String? = nil,
        e85Outage: String? = "definitive",
        gplc: String? = nil,
        gplcUpdated: String? = nil
    ) -> [String: Any] {
        var record: [String: Any] = [
            "id": id,
            "latitude": String(Int(round(lat * 100_000))),
            "longitude": String(Int(round(lon * 100_000))),
            "cp": postalCode,
            "adresse": address,
            "ville": city,
            "geom": ["lat": lat, "lon": lon]
        ]
        func put(_ key: String, _ value: String?) {
            if let value { record[key] = value }
        }
        put("e10_prix", e10)
        put("e10_maj", e10Updated)
        put("sp95_prix", sp95)
        put("sp95_maj", sp95Updated)
        put("sp98_prix", sp98)
        put("sp98_maj", sp98Updated)
        put("gazole_prix", gazole)
        put("gazole_maj", gazoleUpdated)
        put("e85_prix", e85)
        put("e85_maj", e85Updated)
        put("e85_rupture_type", e85Outage)
        put("gplc_prix", gplc)
        put("gplc_maj", gplcUpdated)
        return record
    }

    private func decode(_ records: [[String: Any]]) throws -> [FrenchFuelPriceProvider.Record] {
        let payload = try JSONSerialization.data(withJSONObject: ["total_count": records.count, "results": records])
        return try JSONDecoder().decode(FrenchFuelPriceProvider.Response.self, from: payload).results
    }

    private func station(
        lat: Double = 48.9327,
        lon: Double = 2.3044,
        address: String = "192 Avenue Louis Roche"
    ) -> FuelPriceStation {
        FuelPriceStation(
            sourceID: "od-gouv-fr",
            stationID: "92230008",
            address: address,
            postalCode: "92230",
            city: "Gennevilliers",
            coordinate: GeoPoint(latitude: lat, longitude: lon)!,
            prices: [:],
            attribution: FuelPriceAttribution(
                providerName: FrenchFuelPriceProvider.providerName,
                datasetURL: FrenchFuelPriceProvider.datasetURL,
                license: FrenchFuelPriceProvider.license
            ),
            fetchedAt: Date(timeIntervalSince1970: 1_762_000_000)
        )
    }

    // MARK: - Parsing

    func testFrenchRecordKeepsEveryFuelKindApartWithItsOwnTimestamp() throws {
        let records = try decode([frenchRecord()])
        let provider = FrenchFuelPriceProvider()
        let station = try XCTUnwrap(provider.station(from: records[0], fetchedAt: Date(timeIntervalSince1970: 1_762_000_000)))

        XCTAssertEqual(station.prices.count, 4, "Only the four published kinds may carry a price")
        XCTAssertEqual(station.price(for: .e10)?.price, Decimal(string: "1.999"))
        XCTAssertEqual(station.price(for: .sp95)?.price, Decimal(string: "2.049"))
        XCTAssertEqual(station.price(for: .sp98)?.price, Decimal(string: "2.099"))
        XCTAssertEqual(station.price(for: .gazole)?.price, Decimal(string: "2.099"))
        XCTAssertNil(station.price(for: .e85), "A sold out fuel must not carry a price")
        XCTAssertNil(station.price(for: .gplc), "An unpublished fuel must not carry a price")

        // The original source name stays visible next to the localized name.
        XCTAssertEqual(station.price(for: .e10)?.sourceName, "E10")
        XCTAssertEqual(station.price(for: .gazole)?.sourceName, "Gazole")
        XCTAssertEqual(station.price(for: .e10)?.unit, .litre)
        XCTAssertEqual(station.price(for: .e10)?.currency, "EUR")

        let reported = try XCTUnwrap(station.price(for: .e10)?.reportedAt)
        XCTAssertEqual(reported.timeIntervalSince1970, 1_795_162_622, accuracy: 2,
                       "The source publication time must be honoured")
        XCTAssertEqual(station.price(for: .e10)?.condition, nil)
    }

    func testSoldOutFuelKeepsItsSourceCondition() throws {
        let records = try decode([frenchRecord(e85: "1.750", e85Updated: "2026-11-20T08:17:02+00:00", e85Outage: "definitive")])
        let provider = FrenchFuelPriceProvider()
        let station = try XCTUnwrap(provider.station(from: records[0], fetchedAt: Date()))
        // A price that the source still publishes is kept, and its outage condition stays visible.
        XCTAssertEqual(station.price(for: .e85)?.condition, "definitive")
    }

    func testPriceParsingRejectsZeroInvalidAndLocaleCommaValues() {
        XCTAssertEqual(FuelPriceParser.decimal(from: "1,999"), Decimal(string: "1.999"))
        XCTAssertEqual(FuelPriceParser.decimal(from: "2.099"), Decimal(string: "2.099"))
        XCTAssertNil(FuelPriceParser.decimal(from: "0"), "A zero price is not a real price")
        XCTAssertNil(FuelPriceParser.decimal(from: "-1,50"))
        XCTAssertNil(FuelPriceParser.decimal(from: "abc"))
        XCTAssertNil(FuelPriceParser.decimal(from: nil))
        XCTAssertNil(FuelPriceParser.decimal(from: "999"), "An implausible price is a data error")
    }

    func testTimestampParsingAcceptsTheSourceFormats() {
        let iso = try? XCTUnwrap(FuelPriceParser.date(from: "2026-11-20T08:17:02+00:00"))
        XCTAssertEqual(iso?.timeIntervalSince1970 ?? 0, 1_795_162_622, accuracy: 2)
        let plain = try? XCTUnwrap(FuelPriceParser.date(from: "2026-11-20 08:17:02"))
        XCTAssertEqual(plain?.timeIntervalSince1970 ?? 0, 1_795_162_622, accuracy: 2)
        XCTAssertNil(FuelPriceParser.date(from: nil))
    }

    // MARK: - Matching

    func testTwoOppositeStationsAreNeverMergedByNameAlone() {
        let target = FuelPriceMatchTarget(
            coordinate: GeoPoint(latitude: 48.9327, longitude: 2.3044)!,
            address: "192 Avenue Louis Roche",
            name: "TotalEnergies"
        )
        let stations = [
            station(lat: 48.9327, lon: 2.3044, address: "192 Avenue Louis Roche"),
            station(lat: 48.9331, lon: 2.3050, address: "194 Avenue Louis Roche")
        ]
        // The name alone never merges them. The address separates the two branches, so the
        // station with the matching address is used.
        let matched = FrenchFuelPriceProvider.match(stations: stations, to: target)
        XCTAssertEqual(matched?.address, "192 Avenue Louis Roche")
    }

    func testAnAmbiguousStationMatchLeavesThePriceUnknown() {
        let target = FuelPriceMatchTarget(
            coordinate: GeoPoint(latitude: 48.9327, longitude: 2.3044)!,
            address: "192 Avenue Louis Roche",
            name: "TotalEnergies"
        )
        // Two equally close candidates that share the address cannot be separated, so the
        // price stays unknown instead of guessing.
        let stations = [
            station(lat: 48.9327, lon: 2.3044, address: "192 Avenue Louis Roche"),
            station(lat: 48.9329, lon: 2.3047, address: "192 Avenue Louis Roche")
        ]
        XCTAssertNil(FrenchFuelPriceProvider.match(stations: stations, to: target),
                     "An ambiguous match must leave the price unknown")
    }

    func testADistantStationIsNeverAttachedToThePlace() {
        let target = FuelPriceMatchTarget(
            coordinate: GeoPoint(latitude: 48.9327, longitude: 2.3044)!,
            address: "192 Avenue Louis Roche",
            name: "TotalEnergies"
        )
        let stations = [station(lat: 48.9400, lon: 2.3300)]
        XCTAssertNil(FrenchFuelPriceProvider.match(stations: stations, to: target),
                     "A station far away must never be attached to the place")
    }

    func testAddressSeparatesTwoNearbyStationsOfTheSameBrand() {
        let target = FuelPriceMatchTarget(
            coordinate: GeoPoint(latitude: 48.9327, longitude: 2.3044)!,
            address: "192 Avenue Louis Roche",
            name: "TotalEnergies"
        )
        let stations = [
            station(lat: 48.9327, lon: 2.3044, address: "192 Avenue Louis Roche"),
            station(lat: 48.9328, lon: 2.3045, address: "194 Avenue Louis Roche")
        ]
        let matched = FrenchFuelPriceProvider.match(stations: stations, to: target)
        XCTAssertEqual(matched?.address, "192 Avenue Louis Roche")
    }

    // MARK: - Coverage and freshness

    func testOnlyTheRegionOfThePlaceSelectsASource() async {
        let repository = FuelPriceRepository(providers: [FrenchFuelPriceProvider()])
        let paris = GeoPoint(latitude: 48.8566, longitude: 2.3522)!
        let prague = GeoPoint(latitude: 50.0755, longitude: 14.4378)!

        let french = await repository.provider(for: paris, countryCode: "FR")
        XCTAssertNotNil(french, "France has an authorised source")
        let czech = await repository.provider(for: prague, countryCode: "CZ")
        XCTAssertNil(czech, "A place outside the coverage must not use the French source")
        let unknown = await repository.provider(for: paris, countryCode: nil)
        XCTAssertNil(unknown, "An unknown region must not use any source")
    }

    func testAnExpiredObservationIsReportedAsStale() {
        let price = FuelPrice(
            kind: .e10,
            sourceName: "E10",
            price: Decimal(string: "1.999")!,
            currency: "EUR",
            unit: .litre,
            condition: nil,
            reportedAt: Date(timeIntervalSince1970: 1_700_000_000),
            fetchedAt: Date(timeIntervalSince1970: 1_700_000_000),
            expiresAt: Date(timeIntervalSince1970: 1_700_000_000 + 3_600)
        )
        XCTAssertTrue(price.isExpired, "An observation outside its window must not be presented as current")
    }

    func testRequestURLUsesTheDocumentedGeographicFilter() throws {
        let provider = FrenchFuelPriceProvider()
        let url = try XCTUnwrap(provider.requestURL(
            coordinate: GeoPoint(latitude: 48.8584, longitude: 2.2945)!,
            radiusKilometers: 10
        ))
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        let items = Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).map { ($0.name, $0.value ?? "") })
        XCTAssertEqual(items["where"], "within_distance(geom, geom'POINT(2.29450 48.85840)', 10 km)")
        XCTAssertEqual(items["limit"], "40")
        XCTAssertTrue(url.absoluteString.contains(FrenchFuelPriceProvider.dataset))
    }
}
