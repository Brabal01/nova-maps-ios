import Foundation
import Observation

/// Unified modal destinations owned by `SheetCoordinator` so `ExplorerView` hosts at most
/// one modal sheet at any time without competing `.sheet` modifiers.
enum ExplorerModal: Identifiable, Equatable {
    case sheet(ExplorerPresentation.Sheet)
    case radarDetail(RadarEnforcementMarker)
    case radarSettings
    case transitDetail(TransitStopSummary)
    case recovery

    var id: String {
        switch self {
        case let .sheet(sheet): "sheet.\(sheet.id)"
        case let .radarDetail(marker): "radar.\(marker.id)"
        case .radarSettings: "radarSettings"
        case let .transitDetail(stop): "transit.\(stop.id)"
        case .recovery: "recovery"
        }
    }
}

/// Single owner for the explorer's sheet destinations. A generation token makes a late
/// asynchronous result unable to reopen a sheet after the user dismissed it.
@MainActor @Observable
final class SheetCoordinator {
    private(set) var modal: ExplorerModal?
    private(set) var generation = 0

    var destination: ExplorerPresentation.Sheet? {
        if case let .sheet(sheet) = modal { return sheet }
        return nil
    }

    var isPresented: Bool { modal != nil }

    func present(_ destination: ExplorerPresentation.Sheet) {
        present(.sheet(destination))
    }

    func present(_ modal: ExplorerModal) {
        generation += 1
        self.modal = modal
    }

    /// Returns false when the caller captured an older generation. The current presentation is not
    /// changed in that case.
    @discardableResult
    func presentIfCurrent(_ destination: ExplorerPresentation.Sheet, generation: Int) -> Bool {
        presentIfCurrent(.sheet(destination), generation: generation)
    }

    @discardableResult
    func presentIfCurrent(_ modal: ExplorerModal, generation: Int) -> Bool {
        guard generation == self.generation else { return false }
        present(modal)
        return true
    }

    func dismiss() {
        generation += 1
        modal = nil
    }
}
