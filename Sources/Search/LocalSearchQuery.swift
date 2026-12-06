import Foundation

/// Matches saved places and recents without requiring location or a provider response.
struct LocalSearchQuery {
    private let terms: [String]

    init(_ text: String) {
        terms = SearchIntentParser.tokens(text)
    }

    func matches(_ fields: String?...) -> Bool {
        guard !terms.isEmpty else { return false }
        let words = SearchIntentParser.tokens(fields.compactMap { $0 }.joined(separator: " "))
        return terms.allSatisfy { term in
            words.contains { word in
                term.allSatisfy(\.isNumber) ? word == term : word.hasPrefix(term)
            }
        }
    }

    func matches(_ pin: SavedPin) -> Bool {
        let role: String?
        switch pin.role {
        case .home: role = String(localized: "Home")
        case .work: role = String(localized: "Work")
        case .favorite: role = nil
        }
        return matches(pin.name, role, pin.note)
    }
}
