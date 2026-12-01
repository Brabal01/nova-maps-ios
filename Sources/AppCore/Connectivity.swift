import Network
import Observation

@MainActor @Observable
final class Connectivity {
    @ObservationIgnored private let monitor = NWPathMonitor()
    private(set) var isOffline = false

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let offline = path.status == .unsatisfied
            Task { @MainActor in self?.isOffline = offline }
        }
        monitor.start(queue: DispatchQueue(label: "cz.novamaps.connectivity"))
    }

    deinit { monitor.cancel() }
}
