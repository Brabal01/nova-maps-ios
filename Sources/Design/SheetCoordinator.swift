import Foundation
import Observation

/// Single owner for the explorer's sheet destinations. A generation token makes a late
/// asynchronous result unable to reopen a sheet after the user dismissed it.
@MainActor @Observable
final class SheetCoordinator {
    private(set) var destination: ExplorerPresentation.Sheet?
    private(set) var generation = 0

    var isPresented: Bool { destination != nil }

    func present(_ destination: ExplorerPresentation.Sheet) {
        generation += 1
        self.destination = destination
    }

    /// Returns false when the caller captured an older generation. The current presentation is not
    /// changed in that case.
    @discardableResult
    func presentIfCurrent(_ destination: ExplorerPresentation.Sheet, generation: Int) -> Bool {
        guard generation == self.generation else { return false }
        present(destination)
        return true
    }

    func dismiss() {
        generation += 1
        destination = nil
    }
}
