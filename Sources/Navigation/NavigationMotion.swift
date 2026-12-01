import Foundation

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

struct NavigationProfile {
    let walking: Bool

    init(mode: RouteMode) { walking = mode == .walking }

    var maxAccuracy: Double { walking ? 37 : 45 }
    var eventAccuracy: Double { walking ? 18 : 26 }
    var staleAfter: TimeInterval { walking ? 14 : 12 }
    var courseSpeed: Double { walking ? 0.9 : 2.8 }
    var maxSpeed: Double { walking ? 7 : 67 }
    var baseCorridor: Double { walking ? 15 : 24 }
    var arrivalRadius: Double { walking ? 22 : 34 }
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
}

struct FilteredNavigationFix: Equatable, Sendable {
    let raw: NavigationFix
    let point: GeoPoint
    let speed: Double?
    let course: Double?
}

struct NavigationLocationFilter {
    private(set) var last: FilteredNavigationFix?

    mutating func accept(_ fix: NavigationFix, now: Date, profile: NavigationProfile,
                         simulation: Bool) -> FilteredNavigationFix? {
        let age = now.timeIntervalSince(fix.time)
        guard fix.simulated == simulation, age >= -2, age <= profile.staleAfter,
              fix.accuracy.isFinite, (0...profile.maxAccuracy).contains(fix.accuracy) else { return nil }

        let speed = fix.speed.flatMap { value -> Double? in
            guard value.isFinite, (0...profile.maxSpeed).contains(value) else { return nil }
            if let error = fix.speedAccuracy, !error.isFinite || error < 0 || error > (profile.walking ? 2 : 5) { return nil }
            return value
        }
        let course = fix.course.flatMap { value -> Double? in
            guard (0..<360).contains(value) else { return nil }
            if let accuracy = fix.courseAccuracy, !accuracy.isFinite || accuracy < 0 || accuracy > 35 { return nil }
            return value
        }

        var point = fix.point
        var smoothedSpeed = speed
        if let last {
            let elapsed = fix.time.timeIntervalSince(last.raw.time)
            guard elapsed > 0 else { return nil }
            if elapsed <= profile.staleAfter {
                let separation = last.raw.point.distance(to: fix.point)
                let expectedSpeed = max(last.speed ?? 0, speed ?? 0)
                let margin = fix.accuracy + last.raw.accuracy + (profile.walking ? 9 : 28)
                let credible = min(profile.maxSpeed, max(profile.walking ? 4 : 18, expectedSpeed + 10))
                guard separation <= credible * elapsed + margin else { return nil }
                let moving = (speed ?? 0) >= (profile.walking ? 0.45 : 1.0)
                let weight = moving ? (fix.accuracy <= 14 ? 0.88 : 0.68) : 0.42
                point = NavigationMath.interpolate(last.point, fix.point, weight)
                if let speed, let previous = last.speed {
                    smoothedSpeed = speed <= 0.35 ? 0 : previous * 0.33 + speed * 0.67
                }
            }
        }
        let filtered = FilteredNavigationFix(raw: fix, point: point, speed: smoothedSpeed, course: course)
        last = filtered
        return filtered
    }

    func isStale(at time: Date, profile: NavigationProfile) -> Bool {
        guard let last else { return true }
        return time.timeIntervalSince(last.raw.time) > profile.staleAfter
    }
}

struct NavigationHeading {
    private(set) var value: Double?

    mutating func resolve(_ fix: FilteredNavigationFix, matchedBearing: Double?, profile: NavigationProfile) -> Double {
        let moving = (fix.speed ?? 0) >= profile.courseSpeed
        let compass = fix.raw.compass.flatMap { (0..<360).contains($0) ? $0 : nil }
        let target: Double?
        if moving, let course = fix.course {
            target = course
        } else if profile.walking {
            target = compass ?? value ?? matchedBearing
        } else {
            target = value ?? matchedBearing ?? (moving ? compass : nil)
        }
        if let target {
            let fraction = moving ? 0.60 : 0.34
            value = value.map { NavigationMath.angle($0 + NavigationMath.delta($0, target) * fraction) } ?? target
        }
        return value ?? 0
    }
}
