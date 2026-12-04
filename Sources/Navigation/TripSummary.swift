import Foundation
import Observation

struct TripSummary: Codable, Equatable, Identifiable {
    let id: UUID
    let startedAt: Date
    let finishedAt: Date
    let plannedArrival: Date?
    let plannedDistance: Double
    let observedDistance: Double
    /// Sum of planned dwell times for completed intermediate stops. This is an estimate, not an
    /// observed visit timer.
    let plannedVisitSeconds: TimeInterval?
    let completedStops: [String]
    let skippedStops: [String]
    let averageSpeedMetersPerSecond: Double?
    let modeTitle: String
    let destinationTitle: String?
}

/// Opt-in, local-only trip history. No continuous location trace is stored. A corrupt payload is
/// ignored instead of deleting or rewriting the user's records.
@MainActor @Observable
final class TripHistoryStore {
    static let enabledKey = "navigation.tripHistoryEnabled"
    private static let storeKey = "navigation.tripHistory.v1"
    private static let maximumRecords = 50

    @ObservationIgnored private let defaults: UserDefaults
    private(set) var records: [TripSummary] = []
    var historyEnabled: Bool {
        didSet { defaults.set(historyEnabled, forKey: Self.enabledKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        historyEnabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? false
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = defaults.data(forKey: Self.storeKey),
           let decoded = try? decoder.decode([TripSummary].self, from: data) {
            records = decoded
        }
    }

    func record(_ summary: TripSummary) {
        let enabled = defaults.object(forKey: Self.enabledKey) as? Bool ?? false
        guard enabled, !records.contains(where: { $0.id == summary.id }) else { return }
        historyEnabled = true
        records.insert(summary, at: 0)
        if records.count > Self.maximumRecords { records.removeLast(records.count - Self.maximumRecords) }
        persist()
    }

    func remove(_ id: UUID) {
        records.removeAll { $0.id == id }
        persist()
    }

    func clear() {
        records = []
        defaults.removeObject(forKey: Self.storeKey)
    }

    private func persist() {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        if let data = try? encoder.encode(records) {
            defaults.set(data, forKey: Self.storeKey)
        }
    }
}
