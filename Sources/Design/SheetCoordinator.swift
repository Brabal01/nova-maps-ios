import Foundation
import Observation

/// The modals that can compete with the explorer's primary panel.
enum ExplorerModal: Identifiable {
    case sheet(ExplorerPresentation.Sheet)
    case radar(RadarEnforcementMarker)

    var id: String {
        switch self {
        case let .sheet(sheet): "sheet-\(sheet.rawValue)"
        case let .radar(marker): "radar-\(marker.id)"
        }
    }
}

/// Single owner for explorer modals. A generation token makes a late asynchronous result unable to
/// reopen a modal after the user dismissed it or selected another destination.
@MainActor @Observable
final class SheetCoordinator {
    private(set) var modal: ExplorerModal?
    private(set) var generation = 0

    var destination: ExplorerPresentation.Sheet? {
        guard case let .sheet(sheet) = modal else { return nil }
        return sheet
    }

    var radarMarker: RadarEnforcementMarker? {
        guard case let .radar(marker) = modal else { return nil }
        return marker
    }

    var isPresented: Bool { modal != nil }

    func present(_ destination: ExplorerPresentation.Sheet) {
        present(.sheet(destination))
    }

    func presentRadar(_ marker: RadarEnforcementMarker) {
        present(.radar(marker))
    }

    /// Returns false when the caller captured an older generation. The current presentation is not
    /// changed in that case.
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

    private func present(_ modal: ExplorerModal) {
        generation += 1
        self.modal = modal
    }
}
