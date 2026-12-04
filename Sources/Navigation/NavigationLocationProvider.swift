import CoreLocation
import Foundation

@MainActor
protocol NavigationLocationSource: AnyObject {
    var onFix: ((NavigationFix) -> Void)? { get set }
    var onAccessChanged: (() -> Void)? { get set }
    var denied: Bool { get }
    var approximate: Bool { get }
    var isUpdating: Bool { get }

    func start(mode: RouteMode, background: Bool)
    func setForeground(_ active: Bool)
    func updateBackground(_ background: Bool)
    func applyResourcePolicy(accuracy: CLLocationAccuracy, distanceFilter: CLLocationDistance,
                             headingActive: Bool)
    func stop()
}

extension NavigationLocationSource {
    var isUpdating: Bool { false }
    /// Test doubles and alternative sources that do not implement adaptive tuning remain valid.
    func applyResourcePolicy(accuracy: CLLocationAccuracy, distanceFilter: CLLocationDistance,
                             headingActive: Bool) {}
}

@MainActor
final class NavigationLocationProvider: NSObject, CLLocationManagerDelegate, NavigationLocationSource {
    private let manager = CLLocationManager()
    private var running = false
    private var active = true
    private var compass: Double?
    private var mode: RouteMode?
    private var wantsBackground = false
    private var accuracyOverride: CLLocationAccuracy?
    private var filterOverride: CLLocationDistance?
    private var headingOverride: Bool?

    var isUpdating: Bool { running }

    var onFix: ((NavigationFix) -> Void)?
    var onAccessChanged: (() -> Void)?

    var allowed: Bool {
        [.authorizedWhenInUse, .authorizedAlways].contains(manager.authorizationStatus)
    }

    var denied: Bool {
        [.denied, .restricted].contains(manager.authorizationStatus)
    }

    var approximate: Bool { allowed && manager.accuracyAuthorization == .reducedAccuracy }

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 3
    }

    func start(mode: RouteMode, background: Bool) {
        self.mode = mode
        wantsBackground = background
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
        }
        configure()
    }

    func setForeground(_ active: Bool) {
        self.active = active
        configure()
    }

    func updateBackground(_ background: Bool) {
        wantsBackground = background
        configure()
    }

    func applyResourcePolicy(accuracy: CLLocationAccuracy, distanceFilter: CLLocationDistance,
                             headingActive: Bool) {
        guard accuracyOverride != accuracy || filterOverride != distanceFilter ||
                headingOverride != headingActive else { return }
        accuracyOverride = accuracy
        filterOverride = distanceFilter
        headingOverride = headingActive
        configure()
    }

    func stop() {
        mode = nil
        compass = nil
        accuracyOverride = nil
        filterOverride = nil
        headingOverride = nil
        stopUpdates()
    }

    private func stopUpdates() {
        if running {
            manager.stopUpdatingLocation()
            manager.stopUpdatingHeading()
            manager.allowsBackgroundLocationUpdates = false
            running = false
        }
    }

    private func configure() {
        guard let mode, allowed, active || (running && wantsBackground) else {
            stopUpdates()
            return
        }
        let fitness = mode == .walking || mode == .cycling
        manager.activityType = fitness ? .fitness : (mode == .transit ? .otherNavigation : .automotiveNavigation)
        let defaultAccuracy: CLLocationAccuracy = fitness || mode == .transit || !active
            ? kCLLocationAccuracyBest : kCLLocationAccuracyBestForNavigation
        manager.desiredAccuracy = accuracyOverride ?? defaultAccuracy
        // The watchdog and arrival confirmation need fresh readings while stationary. The policy can
        // request a small distance filter in battery saver, but never in background guidance.
        manager.distanceFilter = filterOverride ?? kCLDistanceFilterNone
        manager.pausesLocationUpdatesAutomatically = false
        if let modes = Bundle.main.object(forInfoDictionaryKey: "UIBackgroundModes") as? [String],
           modes.contains("location") {
            manager.allowsBackgroundLocationUpdates = wantsBackground
            manager.showsBackgroundLocationIndicator = wantsBackground
        }
        if !running {
            manager.startUpdatingLocation()
            running = true
        }
        if active, headingOverride ?? true, CLLocationManager.headingAvailable() {
            manager.startUpdatingHeading()
        } else {
            manager.stopUpdatingHeading()
            compass = nil
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            guard let self, self.mode != nil else { return }
            self.configure()
            self.onAccessChanged?()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let trueHeading = newHeading.trueHeading
        let magneticHeading = newHeading.magneticHeading
        let accuracy = newHeading.headingAccuracy
        Task { @MainActor [weak self] in
            guard let self, self.running, self.active else { return }
            guard (0...45).contains(accuracy) else {
                self.compass = nil
                return
            }
            if (0..<360).contains(trueHeading) {
                self.compass = trueHeading
            } else if (0..<360).contains(magneticHeading) {
                self.compass = magneticHeading
            } else {
                self.compass = nil
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        let fixes = locations.suffix(4).compactMap { reading -> NavigationFix? in
            guard let point = GeoPoint(coordinate: reading.coordinate) else { return nil }
            return NavigationFix(point: point, time: reading.timestamp, accuracy: reading.horizontalAccuracy,
                                 speed: reading.speed, speedAccuracy: reading.speedAccuracy,
                                 course: reading.course, courseAccuracy: reading.courseAccuracy,
                                 compass: nil, simulated: false)
        }
        Task { @MainActor [weak self] in
            guard let self, self.running else { return }
            for var fix in fixes {
                fix.compass = self.compass
                self.onFix?(fix)
            }
        }
    }
}
