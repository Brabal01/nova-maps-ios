import Foundation
import Observation

@MainActor @Observable
final class NavigationEventLog {
    struct Entry: Encodable, Equatable {
        let state: String
        let step: Int?
        let leg: Int?
        let maneuver: String?
        let source: String?
        let confidence: String?
        let gps: String?
        let event: String?
    }

    var enabled = false {
        didSet { if !enabled { entries.removeAll() } }
    }
    private(set) var entries: [Entry] = []

    func note(state: NavigationState, progress: NavigationProgress?, accuracy: Double? = nil, event: String? = nil) {
        guard enabled else { return }
        let maneuver = progress?.current
        let gps = accuracy.map { value in
            guard value.isFinite, value >= 0 else { return "unavailable" }
            return value <= 10 ? "high" : value <= 25 ? "moderate" : "low"
        }
        let entry = Entry(state: state.rawValue, step: maneuver?.stepIndex, leg: progress?.legIndex,
                          maneuver: maneuver?.kind.rawValue, source: maneuver?.step.source.rawValue,
                          confidence: maneuver?.confidence.rawValue, gps: gps, event: event)
        guard entry != entries.last else { return }
        entries.append(entry)
        if entries.count > 240 { entries.removeFirst(entries.count - 240) }
    }

    func clear() { entries.removeAll() }

    func export() throws -> Data {
        struct Report: Encodable {
            let version: String
            let build: String
            let events: [Entry]
        }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "unknown"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "unknown"
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(Report(version: version, build: build, events: entries))
    }
}
