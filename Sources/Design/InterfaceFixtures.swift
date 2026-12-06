#if DEBUG
import Contacts
import MapKit

/// Provider data for UI tests. Release builds exclude this source.
@MainActor
enum InterfaceFixtures {
    static let enabled = ProcessInfo.processInfo.arguments.contains("--nova-uitest-fixtures")
    static var recentHistoryEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--nova-uitest-recent-history")
    }
    static var favoritesEnabled: Bool {
        ProcessInfo.processInfo.arguments.contains("--nova-uitest-seed-favorites")
    }
    static var cityViewportEnabled: Bool {
        enabled || ProcessInfo.processInfo.arguments.contains("--nova-uitest-apple-search")
    }
    static let defaults = UserDefaults(suiteName: "cz.novamaps.ios.ui-fixtures") ?? .standard
    static let region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 49.594, longitude: 17.251),
        latitudinalMeters: 1_850, longitudinalMeters: 1_850
    )

    static func seedFavorites(in library: LocalLibrary) {
        let spots: [(String, SavedPinRole, Double, Double)] = [
            ("Olomoucký orloj", .favorite, 49.5941, 17.2512),
            ("Galerie Šantovka", .favorite, 49.5892, 17.2546),
            ("Smetanovy sady", .favorite, 49.5904, 17.2485)
        ]
        for (name, role, lat, lon) in spots {
            if let point = GeoPoint(latitude: lat, longitude: lon) {
                library.save(reference: .coordinate(point), name: name, role: role)
            }
        }
        library.record("Kavárna Olomouc")
        library.record("Náměstí Republiky")
        library.record("Univerzita Palackého")
    }

    static func seedRecentHistory(in library: LocalLibrary) {
        let entries: [(String, String, Double, Double)] = [
            ("Fixture Observatory", "Náměstí 8, Olomouc, Česko", 49.5991, 17.2580),
            ("Fixture Market Hall", "Tržní 7, Olomouc, Česko", 49.5982, 17.2565),
            ("Fixture Tower", "Věžní 6, Olomouc, Česko", 49.5973, 17.2550),
            ("Fixture Harbor", "Přístavní 5, Olomouc, Česko", 49.5964, 17.2535),
            ("Fixture Park", "Smetanovy sady 4, Olomouc, Česko", 49.5955, 17.2520),
            ("Fixture Library", "Bezručova 3, Olomouc, Česko", 49.5946, 17.2505),
            ("Fixture Station", "Jeremenkova 2, Olomouc, Česko", 49.5937, 17.2490),
            ("Fixture Square", "Horní náměstí 1, Olomouc, Česko", 49.5928, 17.2475)
        ]
        for (title, subtitle, lat, lon) in entries {
            if let point = GeoPoint(latitude: lat, longitude: lon) {
                library.recordRecentPlace(title: title, subtitle: subtitle, point: point, provider: .appleMaps)
            }
        }
    }

    static func stoppedTrip() -> NavigationSession {
        let suite = "cz.novamaps.ios.ui-recovery-fixtures"
        let defaults = UserDefaults(suiteName: suite) ?? Self.defaults
        let stop = GeoPoint(coordinate: region.center).map {
            RouteWaypoint.coordinate($0, title: "Fixture stop")
        }
        let destination = GeoPoint(latitude: 49.598, longitude: 17.259).map {
            RouteWaypoint.coordinate($0, title: "Fixture destination")
        }
        if let stop, let destination {
            NavigationSessionStore(defaults: defaults).store(
                [destination], arrived: stop, completed: [], skipped: [], mode: .driving,
                preferences: RoutePreferences(), lifecycle: .stayingAtStop,
                tripStartedAt: nil, observedDistance: 0
            )
        }
        return NavigationSession(defaults: defaults)
    }

    final class Places: PlaceSearchProvider {
        func suggest(_ query: String, region: MKCoordinateRegion, inVisibleRegion: Bool,
                     onUpdate: @escaping @MainActor @Sendable ([PlaceSuggestion]) -> Void) {
            onUpdate([])
        }

        func results(for query: SearchQuery, region: MKCoordinateRegion, inVisibleRegion: Bool) async throws -> [PlaceResult] {
            if case let .text(value) = query {
                if value == "fixture-error" {
                    throw NSError(domain: MKError.errorDomain, code: Int(MKError.Code.serverFailure.rawValue))
                }
                if value == "fixture-empty" { return [] }
            }
            if case .category(.restaurants) = query {
                if inVisibleRegion {
                    return [
                        place("Fixture Area Bistro", latitude: region.center.latitude,
                              longitude: region.center.longitude, category: .restaurant),
                        place("Fixture Area Kitchen", latitude: region.center.latitude - 0.0015,
                              longitude: region.center.longitude + 0.0018, category: .restaurant)
                    ].compactMap { $0 }
                }
                return [
                    place("Fixture Bistro", latitude: 49.5931, longitude: 17.2488, category: .restaurant),
                    place("Fixture Kitchen", latitude: 49.5962, longitude: 17.2557, category: .restaurant),
                    place("Fixture Dining", latitude: 49.5918, longitude: 17.2573, category: .restaurant)
                ].compactMap { $0 }
            }
            return [
                place("Fixture Café", latitude: 49.5931, longitude: 17.2488, category: .restaurant),
                place("Fixture Market", latitude: 49.5962, longitude: 17.2557, category: .foodMarket),
                place("Fixture Parking", latitude: 49.5918, longitude: 17.2573, category: .parking)
            ].compactMap { $0 }
        }

        func cancelSuggestions() {}
        func cancelSearch() {}

        private func place(_ name: String, latitude: Double, longitude: Double,
                           category: MKPointOfInterestCategory) -> PlaceResult? {
            guard let point = GeoPoint(latitude: latitude, longitude: longitude) else { return nil }
            let address = CNMutablePostalAddress()
            address.city = "Olomouc"
            address.country = "Czechia"
            address.isoCountryCode = "CZ"
            let item = MKMapItem(placemark: MKPlacemark(coordinate: point.coordinate, postalAddress: address))
            item.name = name
            item.pointOfInterestCategory = category
            return PlaceResult(item: item, point: point)
        }
    }

    final class Routes: RoutingProvider {
        func options(for request: LegRequest) async throws -> [LegOption] {
            let midpoint = NavigationMath.interpolate(request.start, request.end, 0.5)
            let first = NavigationCameraFrame.ahead(of: midpoint, heading: 350, meters: 110)
            let second = NavigationCameraFrame.ahead(of: midpoint, heading: 165, meters: 320)
            let main = route(request, through: first, title: "Fixture route A", duration: 430)
            if !request.wantsAlternatives { return [main] }
            return [main, route(request, through: second, title: "Fixture route B", duration: 590)]
        }

        private func route(_ request: LegRequest, through bend: GeoPoint, title: String,
                           duration: TimeInterval) -> LegOption {
            var first = RouteManeuver(instruction: "Follow the fixture route.", notice: nil,
                                      distance: request.start.distance(to: bend), geometry: [request.start, bend])
            var next = RouteManeuver(instruction: "Continue to the fixture destination.", notice: nil,
                                     distance: bend.distance(to: request.end), geometry: [bend, request.end])
            if request.mode == .driving && ProcessInfo.processInfo.arguments.contains("--nova-uitest-signs") {
                first.structuredKind = .roundaboutEnter
                first.maneuverPoint = bend
                next.maneuverPoint = request.end
                first.exitNumber = 2
                first.signpost = RouteSignpost(exitNumber: nil, branchNames: [], towardNames: ["Fixture Centrum"], roadNumbers: ["F2"])
                first.lanes = LaneGuidance(lanesInTravelOrder: [.init(allowed: [.left], recommended: false),
                                                                .init(allowed: [.straight], recommended: true)],
                                           approachBearingDegrees: nil, appliesBeforeMeters: 500, source: "fixture", confidence: 1)
            }
            var option = LegOption(name: title, distance: first.distance + next.distance, duration: duration,
                             geometry: [request.start, bend, request.end], steps: [first, next],
                             notices: [], tolls: .unavailable, highways: .unavailable)
            if request.mode == .transit {
                let start = Date(), end = start.addingTimeInterval(duration)
                let board = TransitStop(id: "fixture-board", name: "Fixture Park", point: request.start,
                                        scheduledArrival: nil, arrival: nil, scheduledDeparture: start,
                                        departure: nil, platform: "2")
                let alight = TransitStop(id: "fixture-alight", name: "Fixture Station", point: request.end,
                                         scheduledArrival: end, arrival: nil, scheduledDeparture: nil,
                                         departure: nil, platform: nil)
                option.transitLegs = [TransitLegDetails(kind: .tram, lineName: "Fixture Tram", shortName: "T2",
                                                        headsign: alight.name, agencyName: nil, colorHex: "175E81",
                                                        textColorHex: "FFFFFF", boardingStop: board, alightStop: alight,
                                                        intermediateStops: [], scheduledStart: start, start: start,
                                                        scheduledEnd: end, end: end, distance: option.distance,
                                                        duration: duration, isRealTime: false, geometry: option.geometry)]
            }
            return option
        }
    }
}
#endif
