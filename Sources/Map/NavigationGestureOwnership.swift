import Foundation

/// Tracks simultaneously active map gesture recognizers.
///
/// Manual camera ownership begins when the first recognizer starts and ends only when the last
/// one finishes. A pinch, pan, rotation or a combined gesture sequence therefore keeps the user in
/// control and a cancelled/failed recognizer cannot strand the camera in an automatic state.
/// Pure and deterministic so the multi-recognizer contract can be tested without MapKit.
struct NavigationGestureOwnership<ID: Hashable>: Equatable {
    private(set) var active: Set<ID> = []

    var isManual: Bool { !active.isEmpty }

    /// Returns true when this gesture starts manual ownership.
    @discardableResult
    mutating func begin(_ id: ID) -> Bool {
        guard active.insert(id).inserted else { return false }
        return active.count == 1
    }

    /// Returns true when this gesture ends manual ownership for every active recognizer.
    @discardableResult
    mutating func end(_ id: ID) -> Bool {
        guard active.remove(id) != nil else { return false }
        return active.isEmpty
    }

    mutating func reset() {
        active.removeAll(keepingCapacity: true)
    }
}
