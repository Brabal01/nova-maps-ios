import Foundation

enum GPSValidityState: String, Equatable, Sendable {
    case valid
    case reducedAccuracy
    case stale
    case unavailable
}

/// Coarse, user-visible location quality. This is deliberately separate from route matching:
/// a fix can be usable for guidance while the route match is ambiguous, and a poor fix must not
/// automatically become a missed turn.
enum NavigationGPSQuality: String, Equatable, Sendable {
    case reliable
    case reducedAccuracy
    case approximate
    case stale
    case estimated
    case unavailable

    var isDegraded: Bool { self != .reliable }

    static func evaluate(accuracy: Double?, fixAge: TimeInterval?, approximate: Bool,
                         estimated: Bool, profile: NavigationProfile) -> NavigationGPSQuality {
        guard let accuracy, accuracy.isFinite, accuracy >= 0 else { return .unavailable }
        if approximate { return .approximate }
        if estimated { return .estimated }
        if let fixAge, !fixAge.isFinite || fixAge > profile.staleAfter { return .stale }
        if accuracy > profile.eventAccuracy { return .reducedAccuracy }
        return .reliable
    }
}

enum RouteMatchState: String, Equatable, Sendable {
    case onRoute
    case withinPedestrianCorridor
    case temporaryDeviation
    case matchingUncertain
    case confirmedOffRoute
    case rerouting
    case locationUnavailable
}

struct NavigationFix: Equatable, Sendable {
    let point: GeoPoint
    let time: Date
    let accuracy: Double
    var speed: Double?
    var speedAccuracy: Double?
    var course: Double?
    var courseAccuracy: Double?
    var compass: Double?
    let simulated: Bool
}

struct NavigationProfile: Equatable, Sendable {
    let mode: RouteMode
    var walking: Bool { mode == .walking }
    var cycling: Bool { mode == .cycling }
    var transit: Bool { mode == .transit }
    var driving: Bool { mode == .driving }

    init(mode: RouteMode) { self.mode = mode }

    var maxAccuracy: Double {
        switch mode {
        case .walking: 55
        case .cycling: 42
        case .driving: 45
        case .transit: 80
        }
    }

    var eventAccuracy: Double {
        switch mode {
        case .walking: 30
        case .cycling: 22
        case .driving: 26
        case .transit: 45
        }
    }

    var staleAfter: TimeInterval {
        switch mode {
        case .walking: 16
        case .cycling: 13
        case .driving: 12
        case .transit: 25
        }
    }

    var courseSpeed: Double {
        switch mode {
        case .walking: 0.75
        case .cycling: 1.8
        case .driving: 2.8
        case .transit: 2.2
        }
    }

    var stationarySpeed: Double {
        switch mode {
        case .walking: 0.35
        case .cycling: 0.65
        case .driving: 0.85
        case .transit: 0.5
        }
    }

    var maxSpeed: Double {
        switch mode {
        case .walking: 7
        case .cycling: 22
        case .driving: 67
        case .transit: 90
        }
    }

    var baseCorridor: Double {
        switch mode {
        case .walking: 18
        case .cycling: 20
        case .driving: 24
        case .transit: 60
        }
    }

    var arrivalRadius: Double {
        switch mode {
        case .walking: 26
        case .cycling: 28
        case .driving: 34
        case .transit: 55
        }
    }
}

enum NavigationMath {
    static func angle(_ degrees: Double) -> Double {
        let remainder = degrees.truncatingRemainder(dividingBy: 360)
        return remainder < 0 ? remainder + 360 : remainder
    }

    static func delta(_ from: Double, _ to: Double) -> Double {
        angle(to - from + 180) - 180
    }

    static func interpolate(_ a: GeoPoint, _ b: GeoPoint, _ fraction: Double) -> GeoPoint {
        let t = min(1, max(0, fraction))
        let longitude = delta(0, a.longitude + delta(a.longitude, b.longitude) * t)
        return GeoPoint(latitude: a.latitude + (b.latitude - a.latitude) * t, longitude: longitude) ?? a
    }

    static func bearing(_ a: GeoPoint, _ b: GeoPoint) -> Double {
        let rad = Double.pi / 180
        let d = delta(a.longitude, b.longitude) * rad
        let aLat = a.latitude * rad
        let bLat = b.latitude * rad
        return angle(atan2(sin(d) * cos(bLat),
                           cos(aLat) * sin(bLat) - sin(aLat) * cos(bLat) * cos(d)) / rad)
    }

    static func project(_ target: GeoPoint, from a: GeoPoint, to b: GeoPoint) -> (fraction: Double, distance: Double) {
        let meters = 111_195.0
        let longitudeScale = max(0.00001, cos(target.latitude * .pi / 180)) * meters
        let x = delta(target.longitude, a.longitude) * longitudeScale
        let y = (a.latitude - target.latitude) * meters
        let dx = delta(a.longitude, b.longitude) * longitudeScale
        let dy = (b.latitude - a.latitude) * meters
        let length = dx * dx + dy * dy
        let fraction = length > 0 ? min(1, max(0, -(x * dx + y * dy) / length)) : 0
        return (fraction, hypot(x + dx * fraction, y + dy * fraction))
    }

    static func offset(_ origin: GeoPoint, bearingDegrees: Double, meters: Double) -> GeoPoint {
        guard meters.isFinite, meters > 0 else { return origin }
        let rad = bearingDegrees * .pi / 180
        let lonScale = max(0.01, cos(origin.latitude * .pi / 180))
        let lat = origin.latitude + cos(rad) * meters / 111_195
        let lon = delta(0, origin.longitude + sin(rad) * meters / (111_195 * lonScale))
        return GeoPoint(latitude: lat, longitude: lon) ?? origin
    }
}

struct FilteredNavigationFix: Equatable, Sendable {
    let raw: NavigationFix
    let point: GeoPoint
    let speed: Double?
    let course: Double?
    var isStationary: Bool = false
    var isEstimated: Bool = false
    /// Direction of actual movement derived from rolling GPS position history (decoupled from phone compass).
    var movementCourse: Double? = nil
}

/// Estimates true pedestrian walking trajectory bearing from recent reliable GPS fixes
/// so holding the phone sideways or backwards never confuses movement direction.
enum PedestrianMotionEstimator {
    static func trajectoryCourse(history: [FilteredNavigationFix], current: GeoPoint, currentTime: Date) -> Double? {
        for candidate in history.reversed() {
            let dt = currentTime.timeIntervalSince(candidate.raw.time)
            guard dt >= 1.0 && dt <= 18.0 else { continue }
            let dist = candidate.point.distance(to: current)
            if dist >= 5.0 {
                return NavigationMath.bearing(candidate.point, current)
            }
        }
        return nil
    }
}

struct NavigationLocationFilter {
    private(set) var last: FilteredNavigationFix?
    private(set) var history: [FilteredNavigationFix] = []

    mutating func accept(_ fix: NavigationFix, now: Date, profile: NavigationProfile,
                         simulation: Bool) -> FilteredNavigationFix? {
        let age = now.timeIntervalSince(fix.time)
        guard fix.simulated == simulation, age >= -2, age <= profile.staleAfter,
              fix.accuracy.isFinite, (0...profile.maxAccuracy).contains(fix.accuracy) else { return nil }

        let speed = fix.speed.flatMap { value -> Double? in
            guard value.isFinite, (0...profile.maxSpeed).contains(value) else { return nil }
            if let error = fix.speedAccuracy, !error.isFinite || error < 0 || error > (profile.walking ? 2.5 : 5) { return nil }
            return value
        }
        let course = fix.course.flatMap { value -> Double? in
            guard (0..<360).contains(value) else { return nil }
            if let accuracy = fix.courseAccuracy, !accuracy.isFinite || accuracy < 0 || accuracy > 35 { return nil }
            return value
        }

        var point = fix.point
        var smoothedSpeed = speed
        var stationary = (speed ?? 0) < profile.stationarySpeed
        if let last {
            let elapsed = fix.time.timeIntervalSince(last.raw.time)
            guard elapsed > 0 else { return nil }
            if elapsed <= profile.staleAfter {
                let separation = last.raw.point.distance(to: fix.point)
                let expectedSpeed = max(last.speed ?? 0, speed ?? 0)
                let margin = fix.accuracy + last.raw.accuracy + (profile.walking ? 9 : profile.cycling ? 16 : 28)
                let credible = min(profile.maxSpeed, max(profile.walking ? 4 : profile.cycling ? 10 : 18, expectedSpeed + 10))
                guard separation <= credible * elapsed + margin else { return nil }

                let moving = (speed ?? 0) >= profile.stationarySpeed && separation >= (profile.walking ? 0.4 : 0.8)
                stationary = !moving
                let weight: Double
                if moving {
                    weight = fix.accuracy <= 12 ? 0.88 : fix.accuracy <= 22 ? 0.72 : 0.52
                } else {
                    // Damp GPS drift strongly while standing still.
                    weight = separation < max(4, fix.accuracy * 0.45) ? 0.18 : 0.42
                }
                point = NavigationMath.interpolate(last.point, fix.point, weight)
                if let speed, let previous = last.speed {
                    smoothedSpeed = speed <= 0.35 ? 0 : previous * 0.33 + speed * 0.67
                }
            }
        }
        let trajectoryCourse = PedestrianMotionEstimator.trajectoryCourse(history: history, current: point, currentTime: fix.time)
        let filtered = FilteredNavigationFix(raw: fix, point: point, speed: smoothedSpeed,
                                             course: course, isStationary: stationary, isEstimated: false,
                                             movementCourse: trajectoryCourse)
        last = filtered
        history.append(filtered)
        if history.count > 12 { history.removeFirst(history.count - 12) }
        return filtered
    }

    func estimatedPosition(at time: Date, profile: NavigationProfile) -> GeoPoint? {
        guard let last, !last.isStationary, let speed = last.speed, speed >= profile.courseSpeed,
              let course = last.course else { return nil }
        let elapsed = time.timeIntervalSince(last.raw.time)
        // Brief dead-reckoning for tunnel dropouts, capped at 5 seconds.
        guard elapsed > 0.5, elapsed <= 5.0 else { return nil }
        let distance = min(150, speed * elapsed)
        return NavigationMath.offset(last.point, bearingDegrees: course, meters: distance)
    }

    func isStale(at time: Date, profile: NavigationProfile) -> Bool {
        guard let last else { return true }
        return time.timeIntervalSince(last.raw.time) > profile.staleAfter
    }
}

struct NavigationHeading {
    private(set) var value: Double?

    mutating func resolve(_ fix: FilteredNavigationFix, matchedBearing: Double?, profile: NavigationProfile) -> Double {
        let moving = !fix.isStationary && (fix.speed ?? 0) >= profile.courseSpeed
        let compass = fix.raw.compass.flatMap { (0..<360).contains($0) ? $0 : nil }
        let target: Double?
        if moving, let course = fix.course {
            target = course
        } else if profile.walking {
            // While walking slowly, use compass with smoothing to avoid jitter.
            target = compass ?? value ?? matchedBearing
        } else {
            // Stationary in car/bike: hold last reliable heading so arrow never spins randomly.
            target = value ?? matchedBearing ?? (moving ? compass : nil)
        }
        if let target {
            let fraction: Double
            if moving {
                fraction = 0.62
            } else if profile.walking {
                fraction = 0.25
            } else {
                fraction = 0.15
            }
            if let existing = value {
                let diff = NavigationMath.delta(existing, target)
                // Ignore tiny stationary compass jitter below 4 degrees.
                if !moving && abs(diff) < 4 { return existing }
                value = NavigationMath.angle(existing + diff * fraction)
            } else {
                value = target
            }
        }
        return value ?? 0
    }
}
