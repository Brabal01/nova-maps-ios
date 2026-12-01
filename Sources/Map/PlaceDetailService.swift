import MapKit
import Observation
import OSLog

@MainActor @Observable
final class PlaceDetailService {
    enum Status {
        case idle, loading, unavailable
    }

    @ObservationIgnored private var request: MKMapItemRequest?
    @ObservationIgnored private var task: Task<Void, Never>?
    private(set) var status: Status = .idle

    func resolve(_ request: MKMapItemRequest, onFound: @escaping (MapSelection) -> Void) {
        cancel()
        status = .loading
        self.request = request
        task = Task { [weak self] in
            do {
                let item = try await request.mapItem
                guard let self, !Task.isCancelled, self.request === request else { return }
                self.request = nil
                self.status = .idle
                if let point = GeoPoint(coordinate: item.placemark.coordinate) {
                    onFound(MapSelection(point: point, item: item))
                } else {
                    self.status = .unavailable
                }
            } catch {
                guard let self, !Task.isCancelled, self.request === request else { return }
                self.request = nil
                self.status = .unavailable
                Diagnostics.map.debug("Place details unavailable, error code \((error as NSError).code, privacy: .public)")
            }
        }
    }

    func cancel() {
        task?.cancel()
        request?.cancel()
        task = nil
        request = nil
        status = .idle
    }
}
