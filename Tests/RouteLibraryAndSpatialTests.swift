import MapKit
import XCTest
@testable import NovaMaps

final class RouteLibraryAndSpatialTests: XCTestCase {
    @MainActor
    func testLibraryPersistsPreferencesHistoryAndSavedItineraries() async throws {
        let suite = "route-library-tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let library = RouteLibrary(defaults: defaults)
        let point = try XCTUnwrap(GeoPoint(latitude: 49, longitude: 17))
        let preferences = RoutePreferences(avoidHighways: true, avoidTolls: true)
        library.preferences = preferences
        var live = RoutePlanningSession.currentWaypoint()
        live.point = try XCTUnwrap(GeoPoint(latitude: 49.87654, longitude: 17.12345))
        let itinerary = try XCTUnwrap(RouteItinerary(draft: RouteDraft(
            start: live, destination: .coordinate(point), preferences: preferences
        )))
        let encoded = String(decoding: try JSONEncoder().encode(itinerary), as: UTF8.self)
        XCTAssertFalse(encoded.contains("49.87654"))
        let now = Date(timeIntervalSince1970: 1_000)
        library.record(itinerary, now: now)
        library.record(itinerary, now: now.addingTimeInterval(60))
        library.save(itinerary, name: "  Commute  ", now: now)
        let id = try XCTUnwrap(library.saved.first?.id)
        library.rename(id, to: "Morning commute")
        let alternate = try XCTUnwrap(GeoPoint(latitude: 49.2, longitude: 17))
        let updatedTrip = try XCTUnwrap(RouteItinerary(draft: RouteDraft(
            start: live, destination: .coordinate(point), stops: [.coordinate(alternate)], preferences: preferences
        )))
        XCTAssertEqual(library.save(updatedTrip, name: "Morning commute", replacing: id, now: now), id)
        library.markOpened(id, at: now.addingTimeInterval(100))
        let restored = RouteLibrary(defaults: defaults)
        XCTAssertEqual(restored.preferences, preferences)
        XCTAssertEqual(restored.recent.count, 1)
        XCTAssertEqual(restored.recent.first?.lastUsedAt, now.addingTimeInterval(60))
        XCTAssertEqual(restored.saved.first?.name, "Morning commute")
        XCTAssertEqual(restored.saved.first?.itinerary.waypoints.count, 3)
        XCTAssertEqual(restored.saved.first?.lastUsedAt, now.addingTimeInterval(100))
        restored.historyEnabled = false
        restored.removeRecent(try XCTUnwrap(restored.recent.first?.id))
        restored.record(itinerary)
        restored.clearHistory()
        restored.removeSaved(id)
        let updated = RouteLibrary(defaults: defaults)
        XCTAssertFalse(updated.historyEnabled)
        XCTAssertTrue(updated.saved.isEmpty)
        XCTAssertTrue(updated.recent.isEmpty)
    }

    func testCorridorRejectsFarawayPlacesAndDeduplicatesNearMatches() throws {
        let a = try point(49, 17)
        let b = try point(49, 17.1)
        let near = try point(49.004, 17.04)
        let similar = try point(49.00405, 17.04004)
        let far = try point(49.025, 17.04)
        let option = LegOption(name: "", distance: 7_000, duration: 700, geometry: [a, b], steps: [],
                               notices: [], tolls: .unavailable, highways: .unavailable)
        let date = Date()
        let route = RouteAlternative(legs: [.init(index: 0, option: option, departure: date, arrival: date)])
        let items = [place("Café", near), place("Cafe", similar), place("Far away", far)]
        let filtered = RouteSpatial.filter(items, on: route)
        XCTAssertEqual(filtered.map(\.place.title), ["Café"])
        XCTAssertEqual(try XCTUnwrap(filtered.first).proximity.distance, 445, accuracy: 10)
        XCTAssertLessThanOrEqual(RouteSpatial.centers(for: route).count, 6)
    }

    func testGeometryWrapsAcrossTheDateLine() throws {
        let a = try point(0, 179.99)
        let b = try point(0, -179.99)
        let middle = try point(0.002, 180)
        let option = LegOption(name: "", distance: 2_226, duration: 200, geometry: [a, b], steps: [],
                               notices: [], tolls: .unavailable, highways: .unavailable)
        let date = Date()
        let route = RouteAlternative(legs: [.init(index: 0, option: option, departure: date, arrival: date)])
        XCTAssertEqual(try XCTUnwrap(RouteSpatial.nearest(to: middle, on: route)).distance, 222, accuracy: 4)
        XCTAssertEqual(abs(try XCTUnwrap(RouteSpatial.centers(for: route).first).longitude), 180, accuracy: 0.001)
    }

    func testAppleMapsLinksPreserveWaypointsAndAvoidanceAndProtectCurrentLocation() throws {
        let start = try point(49.771234, 17)
        let stop = try point(49.5, 17.1)
        let end = try point(49.3, 17.2)
        let waypoints = [RouteWaypoint(reference: .currentLocation, point: start, title: "Current"),
                         .coordinate(stop), .coordinate(end)]
        let modern = try XCTUnwrap(AppleMapsHandoff.link(
            waypoints: waypoints, mode: .driving, preferences: .init(avoidHighways: true, avoidTolls: true),
            modern: true, includeCurrentLocation: false
        ))
        let query = try XCTUnwrap(URLComponents(url: modern.url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertTrue(modern.includesStops)
        XCTAssertTrue(query.contains(URLQueryItem(name: "avoid", value: "tolls,highways")))
        XCTAssertEqual(query.filter { $0.name == "waypoint" }.count, 1)
        XCTAssertFalse(modern.url.absoluteString.contains("49.771234"))
        let shared = RouteSharing.itinerary(waypoints: waypoints, modeName: "Driving", link: modern,
                                            includeCurrentLocation: false)
        XCTAssertFalse(shared.contains("49.771234"))
        let legacy = try XCTUnwrap(AppleMapsHandoff.link(
            waypoints: waypoints, mode: .walking, preferences: .init(), modern: false, includeCurrentLocation: true
        ))
        XCTAssertFalse(legacy.includesStops)
        XCTAssertTrue(legacy.url.absoluteString.contains("saddr=49.771234"))
        XCTAssertTrue(legacy.url.absoluteString.contains("dirflg=w"))
    }

    private func point(_ latitude: Double, _ longitude: Double) throws -> GeoPoint {
        try XCTUnwrap(GeoPoint(latitude: latitude, longitude: longitude))
    }

    private func place(_ name: String, _ point: GeoPoint) -> PlaceResult {
        let item = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate))
        item.name = name
        return PlaceResult(item: item, point: point)
    }
}
