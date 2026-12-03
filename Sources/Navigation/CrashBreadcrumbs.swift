import Foundation

/// A small, privacy-safe trail of the last application stages, persisted so it survives a
/// process termination. Only fixed stage identifiers and timestamps are stored: never search
/// queries, coordinates, place names, identifiers or account data.
///
/// Usage: call `beginSession()` once at launch, then `mark(_:)` at the stages that matter when
/// diagnosing a crash. `previousSession()` returns the trail of the launch that terminated.
enum CrashBreadcrumbs {
    struct Step: Codable, Equatable {
        let at: Double
        let stage: String
    }

    private static let currentKey = "diagnostics.breadcrumbs.v1"
    private static let previousKey = "diagnostics.breadcrumbs.previous.v1"
    private static let maxSteps = 64
    private static let lock = NSLock()

    /// Rotates the previous trail and starts a new one. Call once, as early as possible at launch.
    static func beginSession(defaults: UserDefaults = .standard) {
        lock.lock()
        defer { lock.unlock() }
        if let existing = defaults.data(forKey: currentKey), !existing.isEmpty {
            defaults.set(existing, forKey: previousKey)
        }
        defaults.set(encode([Step(at: now(), stage: "app.launch")]), forKey: currentKey)
    }

    /// Appends a stage identifier. Cheap enough for main-actor call sites; ignore failures silently.
    static func mark(_ stage: String, defaults: UserDefaults = .standard) {
        guard !stage.isEmpty, stage.count <= 64 else { return }
        lock.lock()
        defer { lock.unlock() }
        var steps = decode(defaults.data(forKey: currentKey))
        steps.append(Step(at: now(), stage: stage))
        if steps.count > maxSteps {
            steps.removeFirst(steps.count - maxSteps)
        }
        defaults.set(encode(steps), forKey: currentKey)
    }

    /// The trail recorded during the most recent launch that ended before this one.
    static func previousSession(defaults: UserDefaults = .standard) -> [Step] {
        lock.lock()
        defer { lock.unlock() }
        return decode(defaults.data(forKey: previousKey))
    }

    /// Stage identifiers of the current launch.
    static func currentSession(defaults: UserDefaults = .standard) -> [Step] {
        lock.lock()
        defer { lock.unlock() }
        return decode(defaults.data(forKey: currentKey))
    }

    /// True when the previous launch did not record its regular termination.
    static func previousSessionEndedUnexpectedly(defaults: UserDefaults = .standard) -> Bool {
        let steps = previousSession(defaults: defaults)
        guard let last = steps.last else { return false }
        return last.stage != "app.terminate"
    }

    private static func now() -> Double {
        Date().timeIntervalSince1970.rounded()
    }

    private static func encode(_ steps: [Step]) -> Data? {
        try? JSONEncoder().encode(steps)
    }

    private static func decode(_ data: Data?) -> [Step] {
        guard let data, !data.isEmpty else { return [] }
        return (try? JSONDecoder().decode([Step].self, from: data)) ?? []
    }
}
