import CoreLocation
import Observation
import UIKit

enum HeadingQuality: String, Equatable, Sendable {
    case reliable
    case lowConfidence
    case unavailable
}

struct HeadingReading: Equatable, Sendable {
    let degrees: Double
    let accuracy: Double
    let isTrueNorth: Bool
    let timestamp: Date
    let quality: HeadingQuality

    func isStale(at now: Date = Date(), maxAge: TimeInterval = 8.0) -> Bool {
        now.timeIntervalSince(timestamp) > maxAge
    }
}

/// Pure circular heading filter with shortest-arc 0°/360° interpolation, sensor-noise deadband,
/// true-north preference with magnetic fallback, and staleness/accuracy gating.
struct HeadingFilter: Equatable, Sendable {
    static let defaultDeadbandDegrees: Double = 2.5
    static let defaultSmoothingFactor: Double = 0.28
    static let reliableAccuracyThreshold: Double = 35.0
    static let lowConfidenceAccuracyThreshold: Double = 65.0
    static let maxAgeSeconds: TimeInterval = 8.0

    private(set) var current: HeadingReading?

    mutating func reset() {
        current = nil
    }

    /// Processes a raw Core Location heading sample (preferring valid `trueHeading` over `magneticHeading`).
    mutating func ingest(
        trueHeading: Double,
        magneticHeading: Double,
        accuracy: Double,
        timestamp: Date = Date(),
        now: Date = Date()
    ) -> HeadingReading? {
        guard accuracy.isFinite, accuracy >= 0, accuracy <= Self.lowConfidenceAccuracyThreshold else {
            if let existing = current, existing.isStale(at: now, maxAge: Self.maxAgeSeconds) {
                current = nil
            }
            return nil
        }

        let hasTrue = trueHeading.isFinite && (0..<360).contains(trueHeading)
        let hasMagnetic = magneticHeading.isFinite && (0..<360).contains(magneticHeading)
        guard hasTrue || hasMagnetic else { return nil }

        let rawDegrees = hasTrue ? trueHeading : magneticHeading
        let quality: HeadingQuality
        if hasTrue && accuracy <= Self.reliableAccuracyThreshold {
            quality = .reliable
        } else {
            quality = .lowConfidence
        }

        let filteredDegrees: Double
        if let prev = current, !prev.isStale(at: now, maxAge: Self.maxAgeSeconds) {
            let delta = NavigationMath.delta(prev.degrees, rawDegrees)
            if abs(delta) < Self.defaultDeadbandDegrees {
                filteredDegrees = prev.degrees
            } else {
                filteredDegrees = NavigationMath.angle(prev.degrees + delta * Self.defaultSmoothingFactor)
            }
        } else {
            filteredDegrees = NavigationMath.angle(rawDegrees)
        }

        let reading = HeadingReading(
            degrees: filteredDegrees,
            accuracy: accuracy,
            isTrueNorth: hasTrue,
            timestamp: timestamp,
            quality: quality
        )
        current = reading
        return reading
    }

    func activeReading(at now: Date = Date()) -> HeadingReading? {
        guard let current, !current.isStale(at: now, maxAge: Self.maxAgeSeconds) else { return nil }
        return current
    }
}

@MainActor @Observable
final class LocationEngine: NSObject, CLLocationManagerDelegate {
    enum Access {
        case notRequested, allowed, denied, restricted
    }

    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var headingFilter = HeadingFilter()
    @ObservationIgnored private var headingActive = false
    @ObservationIgnored private var headingRunning = false
    @ObservationIgnored var latestHeading: HeadingReading?
    /// Lightweight direct callback for MapCanvas cone rotation so sensor updates never trigger SwiftUI rebuilds.
    @ObservationIgnored var onHeadingUpdate: ((HeadingReading?) -> Void)?

    private(set) var access: Access = .notRequested

    override init() {
        super.init()
        manager.delegate = self
        manager.headingFilter = 2
        updateAccess()
    }

    func request() {
        guard access == .notRequested else { return }
        manager.requestWhenInUseAuthorization()
    }

    /// Enables or pauses Core Location heading updates (active in foreground browse/planning; paused in background or active navigation).
    func setHeadingActive(_ active: Bool) {
        headingActive = active
        syncHeadingUpdates()
    }

    func syncDeviceOrientation() {
        let deviceOrientation = UIDevice.current.orientation
        switch deviceOrientation {
        case .portrait: manager.headingOrientation = .portrait
        case .portraitUpsideDown: manager.headingOrientation = .portraitUpsideDown
        case .landscapeLeft: manager.headingOrientation = .landscapeLeft
        case .landscapeRight: manager.headingOrientation = .landscapeRight
        default: break
        }
    }

    private func syncHeadingUpdates() {
        let shouldRun = headingActive && access == .allowed && CLLocationManager.headingAvailable()
        if shouldRun && !headingRunning {
            syncDeviceOrientation()
            manager.startUpdatingHeading()
            headingRunning = true
        } else if !shouldRun && headingRunning {
            manager.stopUpdatingHeading()
            headingRunning = false
            headingFilter.reset()
            latestHeading = nil
            onHeadingUpdate?(nil)
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            self?.updateAccess()
            self?.syncHeadingUpdates()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let trueHeading = newHeading.trueHeading
        let magneticHeading = newHeading.magneticHeading
        let accuracy = newHeading.headingAccuracy
        let timestamp = newHeading.timestamp
        Task { @MainActor [weak self] in
            guard let self, self.headingRunning else { return }
            self.syncDeviceOrientation()
            let reading = self.headingFilter.ingest(
                trueHeading: trueHeading,
                magneticHeading: magneticHeading,
                accuracy: accuracy,
                timestamp: timestamp
            )
            self.latestHeading = reading
            self.onHeadingUpdate?(reading)
        }
    }

    private func updateAccess() {
        switch manager.authorizationStatus {
        case .notDetermined: access = .notRequested
        case .authorizedAlways, .authorizedWhenInUse: access = .allowed
        case .denied: access = .denied
        case .restricted: access = .restricted
        @unknown default: access = .restricted
        }
    }
}
