import CoreLocation
import Observation

@MainActor @Observable
final class LocationEngine: NSObject, CLLocationManagerDelegate {
    enum Access {
        case notRequested, allowed, denied, restricted
    }

    @ObservationIgnored private let manager = CLLocationManager()
    private(set) var access: Access = .notRequested

    override init() {
        super.init()
        manager.delegate = self
        updateAccess()
    }

    func request() {
        guard access == .notRequested else { return }
        manager.requestWhenInUseAuthorization()
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor [weak self] in
            self?.updateAccess()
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
