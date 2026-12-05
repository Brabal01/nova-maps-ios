#if DEBUG
import Foundation
import Observation

@MainActor @Observable
final class NavigationSimulation {
    enum Scenario: String, CaseIterable {
        case follow, stopped, offRoute, reverse, signalLoss, poorAccuracy

        var title: String {
            switch self {
            case .follow: String(localized: "Follow simulated route")
            case .stopped: String(localized: "Simulate stopping")
            case .offRoute: String(localized: "Simulate leaving route")
            case .reverse: String(localized: "Simulate reverse travel")
            case .signalLoss: String(localized: "Simulate GPS loss")
            case .poorAccuracy: String(localized: "Simulate low accuracy")
            }
        }
    }

    var scenario: Scenario = .follow
    var playbackRate = 1.0
    var paused = false
    @ObservationIgnored private var task: Task<Void, Never>?
    @ObservationIgnored private var offset = 0.0
    @ObservationIgnored private var lateral = 0.0
    @ObservationIgnored private var freeDriveGeometry: RouteGeometryIndex?

    func start(on session: NavigationSession) {
        stop()
        let isPreviewTest = ProcessInfo.processInfo.arguments.contains("--ui-test-preview-68")
        scenario = isPreviewTest ? .stopped : .follow
        offset = 0
        lateral = 0
        paused = false
        freeDriveGeometry = DebugRoadFixture.freeDrive && !session.guided ? RouteGeometryIndex(Self.fixture().alternative) : nil
        task = Task { [weak self, weak session] in
            while !Task.isCancelled {
                guard let self, let session, session.simulated, session.state != .arrived else { return }
                if !self.paused { self.emit(to: session) }
                do { try await Task.sleep(for: .seconds(1)) } catch { return }
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    private func emit(to session: NavigationSession) {
        guard scenario != .signalLoss, let geometry = session.geometry ?? freeDriveGeometry else { return }
        let speed = session.mode == .walking ? 2 * playbackRate : 11 * playbackRate
        let moving = scenario != .stopped
        let reverse = scenario == .reverse
        if moving {
            offset = min(geometry.length, max(0, offset + (reverse ? -speed : speed)))
        }
        let baseHeading = geometry.bearing(at: offset) ?? 0
        guard let routePoint = geometry.position(at: offset) else { return }
        if scenario == .offRoute { lateral = min(110, lateral + 8) } else { lateral = max(0, lateral - 10) }
        let point = NavigationCameraFrame.ahead(of: routePoint, heading: NavigationMath.angle(baseHeading + 90), meters: lateral)
        let actualSpeed = !moving || (!reverse && offset >= geometry.length) ? 0 : speed
        let course = reverse ? NavigationMath.angle(baseHeading + 180) : baseHeading
        let time = Date()
        session.receive(NavigationFix(point: point, time: time, accuracy: scenario == .poorAccuracy ? 125 : 5,
                                      speed: actualSpeed, speedAccuracy: 1, course: course, courseAccuracy: 5,
                                      compass: course, simulated: true), now: time)
    }

    static func fixture(mode: RouteMode = .driving, now: Date = Date()) -> NavigationRoute {
        if mode == .driving, ProcessInfo.processInfo.arguments.contains("--ui-test-guidance-41") {
            return accuracyFixture(now: now)
        }
        if mode == .driving, ProcessInfo.processInfo.arguments.contains("--ui-test-preview-68") {
            return previewFixture(now: now)
        }
        let coordinates = [(49.591, 17.247), (49.592, 17.249), (49.594, 17.249),
                           (49.594, 17.2525), (49.596, 17.253)]
        let points = coordinates.compactMap { GeoPoint(latitude: $0.0, longitude: $0.1) }
        let start = RouteWaypoint.coordinate(points[0], title: String(localized: "Simulation start"))
        let stop = RouteWaypoint.coordinate(points[2], title: String(localized: "Simulation stop"))
        let end = RouteWaypoint.coordinate(points[4], title: String(localized: "Simulation destination"))
        let first = Array(points[0...2])
        let last = Array(points[2...4])
        let pace = mode == .walking ? 2.0 : 11.0
        let a = leg(first, index: 0, start: now, pace: pace)
        let b = leg(last, index: 1, start: a.arrival, pace: pace)
        return NavigationRoute(alternative: RouteAlternative(legs: [a, b]), waypoints: [start, stop, end],
                               mode: mode, preferences: RoutePreferences(), calculatedAt: now, schedule: .now)
    }

    private static func previewFixture(now: Date) -> NavigationRoute {
        let coordinates = [(49.5910, 17.2470), (49.5921, 17.2470), (49.5921, 17.2487),
                           (49.5932, 17.2487), (49.5932, 17.2504)]
        let points = coordinates.compactMap { GeoPoint(latitude: $0.0, longitude: $0.1) }
        let kinds: [StructuredManeuverKind] = [.right, .left, .right, .left]
        let names = ["Preview Alpha", "Preview Beta", "Preview Gamma", "Preview Delta"]
        let steps = (0..<4).map { index -> RouteManeuver in
            let from = points[index]
            let to = points[index + 1]
            var step = RouteManeuver(instruction: "Turn onto \(names[index]).",
                                     notice: nil, distance: from.distance(to: to),
                                     geometry: [from, to], source: .fixture)
            step.structuredKind = kinds[index]
            step.maneuverPoint = to
            return step
        }
        let distance = zip(points, points.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
        let option = LegOption(name: "", distance: distance, duration: distance / 11,
                               geometry: points, steps: steps, notices: [],
                               tolls: .unavailable, highways: .unavailable)
        let leg = RouteLeg(index: 0, option: option, departure: now,
                           arrival: now.addingTimeInterval(option.duration))
        return NavigationRoute(alternative: RouteAlternative(legs: [leg]),
                               waypoints: [.coordinate(points[0]), .coordinate(points[4])],
                               mode: .driving, preferences: RoutePreferences(),
                               calculatedAt: now, schedule: .now)
    }

    private static func accuracyFixture(now: Date) -> NavigationRoute {
        let coordinates = [(49.591, 17.247), (49.591, 17.24825), (49.59048, 17.24825), (49.59048, 17.2505)]
        let points = coordinates.compactMap { GeoPoint(latitude: $0.0, longitude: $0.1) }
        let steps = [
            RouteManeuver(instruction: String(localized: "Turn right onto the next street."), notice: nil,
                          distance: 58, geometry: Array(points[1...2])),
            RouteManeuver(instruction: String(localized: "Turn left onto the next street."), notice: nil,
                          distance: 162, geometry: Array(points[2...3]))
        ]
        let option = LegOption(name: "", distance: 310, duration: 85, geometry: points, steps: steps,
                               notices: [], tolls: .unavailable, highways: .unavailable)
        let route = RouteAlternative(legs: [.init(index: 0, option: option, departure: now,
                                                  arrival: now.addingTimeInterval(85))])
        return NavigationRoute(alternative: route, waypoints: [.coordinate(points[0]), .coordinate(points[3])],
                               mode: .driving, preferences: RoutePreferences(), calculatedAt: now, schedule: .now)
    }

    private static func leg(_ points: [GeoPoint], index: Int, start: Date, pace: Double) -> RouteLeg {
        let distance = zip(points, points.dropFirst()).reduce(0.0) { $0 + $1.0.distance(to: $1.1) }
        let step = RouteManeuver(instruction: String(localized: "Follow the simulated bend."),
                                 notice: nil, distance: points[1].distance(to: points[2]), geometry: Array(points.dropFirst()))
        let time = distance / pace
        let option = LegOption(name: "", distance: distance, duration: time, geometry: points, steps: [step],
                               notices: [], tolls: .unavailable, highways: .unavailable)
        return RouteLeg(index: index, option: option, departure: start, arrival: start.addingTimeInterval(time))
    }
}
#endif
