import MapKit
import Observation

enum TrackingMode: Equatable {
    case off, position, compass, course

    var nativeMode: MKUserTrackingMode {
        switch self {
        case .off, .course: .none
        case .position: .follow
        case .compass: .followWithHeading
        }
    }
}

struct MapSelection: Identifiable {
    let id = UUID()
    let point: GeoPoint
    var item: MKMapItem?
    var name: String?
    var searchResultID: UUID?
    var provider: PlaceProviderKind = .appleMaps
    var externalID: PlaceIdentifier? = nil
    /// Google typed metadata for the selected place. Nil for every other provider.
    var googleRecord: GooglePlaceRecord? = nil

    var title: String {
        if let name, !name.isEmpty { return name }
        return item?.name ?? String(localized: "Dropped pin")
    }

    var reference: SavedPinReference? {
        if let item, let appleID = item.identifier { return .apple(appleID.rawValue) }
        if let externalID { return .openPlace(provider: externalID.provider, id: externalID.rawValue, point: point) }
        return .coordinate(point)
    }
}

@MainActor @Observable
final class MapEngine {
    struct CameraCommand {
        enum Action {
            case north, focus(GeoPoint), pitch(Bool), viewport(MKCoordinateRegion)
        }
        let id = UUID()
        let action: Action
    }
    // Keep frequent viewport events outside observation. Search reads the current value on demand.
    @ObservationIgnored var region = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 49.82, longitude: 15.47),
        latitudinalMeters: 320_000, longitudinalMeters: 320_000
    )
    private(set) var heading: Double = 0
    @ObservationIgnored var latestFix: CLLocation?
    @ObservationIgnored private(set) var followsSelection = false
    @ObservationIgnored private(set) var hasAutoCenteredOnUser = false
    var tracking: TrackingMode = .off
    var hasLocation = false
    var locationFailed = false
    private(set) var isPitched = false
    private(set) var command: CameraCommand?
    private(set) var selection: MapSelection?
    var measurementOrigin: GeoPoint?

    func centerOnInitialLocationIfNeeded(_ point: GeoPoint) {
        guard !hasAutoCenteredOnUser, selection == nil else { return }
        hasAutoCenteredOnUser = true
        let localRegion = MKCoordinateRegion(
            center: point.coordinate,
            latitudinalMeters: 3_200,
            longitudinalMeters: 3_200
        )
        command = CameraCommand(action: .viewport(localRegion))
    }

    func markManualInteraction() {
        hasAutoCenteredOnUser = true
        followsSelection = false
    }

    func routingLocation(now: Date = Date()) -> GeoPoint? {
        guard let latestFix, latestFix.horizontalAccuracy >= 0, latestFix.horizontalAccuracy <= 250,
              abs(latestFix.timestamp.timeIntervalSince(now)) < 30 else { return nil }
        return GeoPoint(coordinate: latestFix.coordinate)
    }

    func updateHeading(_ newValue: Double) {
        if abs(newValue - heading) >= 0.5 { heading = newValue }
    }

    func faceNorth(preserveTracking: Bool = true) {
        if !preserveTracking || tracking == .compass || tracking == .course {
            tracking = tracking == .position && preserveTracking ? .position : .off
        }
        command = CameraCommand(action: .north)
    }

    func togglePitch() {
        isPitched.toggle()
        command = CameraCommand(action: .pitch(isPitched))
    }

    func select(_ selection: MapSelection, focus: Bool) {
        self.selection = selection
        followsSelection = focus
        tracking = .off
        if focus { command = CameraCommand(action: .focus(selection.point)) }
    }

    func clearSelection() {
        selection = nil
        followsSelection = false
    }

    func stopFocusingSelection() { followsSelection = false }

    func restoreViewport(_ region: MKCoordinateRegion) {
        tracking = .off
        command = CameraCommand(action: .viewport(region))
    }

    func reframeSelection() {
        guard followsSelection, let selection else { return }
        command = CameraCommand(action: .focus(selection.point))
    }

    /// Re-establishes the selected-place camera after a temporary context (route planning,
    /// measurement) deliberately stopped following the selection.
    func resumeFocusingSelection() {
        guard let selection else { return }
        followsSelection = true
        command = CameraCommand(action: .focus(selection.point))
    }
}

extension MapEngine.CameraCommand.Action {
    /// Camera authority this one-shot command competes for. `nil` means it is an explicit,
    /// user-initiated or teardown-restoring move that does not need to be gated.
    var authority: MapCameraAuthority? {
        switch self {
        case .focus: .selectedPlace
        case .north, .pitch, .viewport: nil
        }
    }
}
