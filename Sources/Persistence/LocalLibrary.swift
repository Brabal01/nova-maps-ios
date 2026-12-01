import Foundation
import Observation
import OSLog
import SwiftUI

enum SavedPinRole: String, CaseIterable, Codable {
    case favorite, home, work

    var title: LocalizedStringKey {
        switch self {
        case .favorite: "Favorite"
        case .home: "Home"
        case .work: "Work"
        }
    }

    var symbol: String {
        switch self {
        case .favorite: "star"
        case .home: "house"
        case .work: "briefcase"
        }
    }
}

enum SavedPinReference: Codable, Equatable {
    case coordinate(GeoPoint)
    case apple(String)
}

struct SavedPin: Codable, Equatable, Identifiable {
    let id: UUID
    let reference: SavedPinReference
    let name: String
    let role: SavedPinRole
}

@MainActor @Observable
final class LocalLibrary {
    @ObservationIgnored private let defaults: UserDefaults
    private(set) var pins: [SavedPin]
    private(set) var history: [String]
    private static let pinsKey = "library.pins.v1"
    private static let historyKey = "library.history.v1"

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        history = defaults.stringArray(forKey: Self.historyKey) ?? []
        if let data = defaults.data(forKey: Self.pinsKey) {
            do {
                pins = try JSONDecoder().decode([SavedPin].self, from: data)
            } catch {
                Diagnostics.persistence.error("Unable to decode the local pin library")
                pins = []
            }
        } else {
            pins = []
        }
    }

    func save(reference: SavedPinReference, name: String, role: SavedPinRole) {
        let name = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        let updated = pins.filter {
            $0.role != role || (role == .favorite && $0.reference != reference)
        }
        persist([SavedPin(id: UUID(), reference: reference, name: name, role: role)] + updated)
    }

    func remove(_ pin: SavedPin) {
        persist(pins.filter { $0.id != pin.id })
    }

    func record(_ query: String) {
        let value = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(180))
        guard !value.isEmpty else { return }
        let rest = history.filter { $0.compare(value, options: [.caseInsensitive, .diacriticInsensitive]) != .orderedSame }
        history = [value] + rest.prefix(11)
        defaults.set(history, forKey: Self.historyKey)
    }

    func clearHistory() {
        history = []
        defaults.removeObject(forKey: Self.historyKey)
    }

    private func persist(_ updated: [SavedPin]) {
        do {
            defaults.set(try JSONEncoder().encode(updated), forKey: Self.pinsKey)
            pins = updated
        } catch {
            Diagnostics.persistence.error("Unable to encode the local pin library")
        }
    }
}
