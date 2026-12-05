import CryptoKit
import Foundation

/// The canonical lifecycle persisted with a recoverable navigation trip.
///
/// `completed` describes a trip that ended at its destination and is kept for forward
/// compatibility; an explicit completion clears the recovery record instead of offering it again.
/// Per-stop visit state (arrived/staying/completed/skipped) is stored separately so a stay is never
/// confused with route progress.
enum NavigationRecoveryLifecycle: String, Codable, Equatable, Sendable {
    case navigating
    case paused
    case arrivedAtStop
    case stayingAtStop
    case preparing
    case awaitingConfirmation
    case completed
}

/// One recoverable stop. References use the same permitted provenance as a live waypoint:
/// independently supplied coordinates or an Apple place identifier. A stop that cannot be persisted
/// keeps its public display metadata and is marked for review instead of being silently dropped.
struct NavigationRecoveryWaypoint: Codable, Equatable, Sendable {
    var id: UUID
    var reference: RouteReference?
    var publicTitle: String?
    var customName: String?
    var plannedVisitSeconds: TimeInterval?
    var timeWindow: WaypointTimeWindow?
    var isLocked: Bool?
    var notes: String?
    var openingHoursRequirement: OpeningHoursRequirement?
    var verifiedOpeningHours: WaypointOpeningHours?
    var needsVerification: Bool

    init(id: UUID, reference: RouteReference?, publicTitle: String?, customName: String?,
         plannedVisitSeconds: TimeInterval?, timeWindow: WaypointTimeWindow?, isLocked: Bool?,
         notes: String?, openingHoursRequirement: OpeningHoursRequirement?,
         verifiedOpeningHours: WaypointOpeningHours?, needsVerification: Bool) {
        self.id = id
        self.reference = reference
        self.publicTitle = publicTitle
        self.customName = customName
        self.plannedVisitSeconds = plannedVisitSeconds
        self.timeWindow = timeWindow
        self.isLocked = isLocked
        self.notes = notes
        self.openingHoursRequirement = openingHoursRequirement
        self.verifiedOpeningHours = verifiedOpeningHours
        self.needsVerification = needsVerification
    }

    private enum CodingKeys: String, CodingKey {
        case id, reference, publicTitle, customName, plannedVisitSeconds, timeWindow, isLocked
        case notes, openingHoursRequirement, verifiedOpeningHours, needsVerification
    }

    /// Legacy V6.8 records stored `RouteItinerary.Waypoint` values without identifiers or a review
    /// flag. Defaults keep those records decodable and mark only genuinely reference-less stops for
    /// review.
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        reference = try container.decodeIfPresent(RouteReference.self, forKey: .reference)
        publicTitle = try container.decodeIfPresent(String.self, forKey: .publicTitle)
        customName = try container.decodeIfPresent(String.self, forKey: .customName)
        plannedVisitSeconds = try container.decodeIfPresent(TimeInterval.self, forKey: .plannedVisitSeconds)
        timeWindow = try container.decodeIfPresent(WaypointTimeWindow.self, forKey: .timeWindow)
        isLocked = try container.decodeIfPresent(Bool.self, forKey: .isLocked)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        openingHoursRequirement = try container.decodeIfPresent(OpeningHoursRequirement.self, forKey: .openingHoursRequirement)
        verifiedOpeningHours = try container.decodeIfPresent(WaypointOpeningHours.self, forKey: .verifiedOpeningHours)
        needsVerification = try container.decodeIfPresent(Bool.self, forKey: .needsVerification)
            ?? (reference == nil)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encodeIfPresent(reference, forKey: .reference)
        try container.encodeIfPresent(publicTitle, forKey: .publicTitle)
        try container.encodeIfPresent(customName, forKey: .customName)
        try container.encodeIfPresent(plannedVisitSeconds, forKey: .plannedVisitSeconds)
        try container.encodeIfPresent(timeWindow, forKey: .timeWindow)
        try container.encodeIfPresent(isLocked, forKey: .isLocked)
        try container.encodeIfPresent(notes, forKey: .notes)
        try container.encodeIfPresent(openingHoursRequirement, forKey: .openingHoursRequirement)
        try container.encodeIfPresent(verifiedOpeningHours, forKey: .verifiedOpeningHours)
        try container.encode(needsVerification, forKey: .needsVerification)
    }

    init(waypoint: RouteWaypoint) {
        id = waypoint.id
        reference = waypoint.reference
        publicTitle = waypoint.title
        customName = waypoint.customName
        plannedVisitSeconds = waypoint.plannedVisitSeconds
        timeWindow = waypoint.timeWindow
        isLocked = waypoint.isLocked ? true : nil
        notes = waypoint.notes
        openingHoursRequirement = waypoint.openingHoursRequirement == .none
            ? nil : waypoint.openingHoursRequirement
        verifiedOpeningHours = waypoint.verifiedOpeningHours
        needsVerification = waypoint.reference == nil
    }

    /// Resolution never invents a coordinate. A review-only stop keeps its title and metadata and
    /// must be replaced by the user before a route can be installed.
    func resolvedWaypoint() -> RouteWaypoint {
        RouteWaypoint(
            id: id,
            reference: reference,
            point: nil,
            title: publicTitle ?? customName ?? String(localized: "Stop"),
            customName: customName,
            plannedVisitSeconds: plannedVisitSeconds,
            timeWindow: timeWindow,
            isLocked: isLocked ?? false,
            notes: notes,
            openingHoursRequirement: openingHoursRequirement ?? .none,
            verifiedOpeningHours: verifiedOpeningHours
        )
    }

    /// Only permitted references cross into `WaypointPlaceService`. Review-only stops return nil
    /// and are never resolved through a guessed coordinate.
    func itineraryWaypoint() -> RouteItinerary.Waypoint? {
        guard let reference else { return nil }
        return RouteItinerary.Waypoint(
            reference: reference,
            customName: customName,
            plannedVisitSeconds: plannedVisitSeconds,
            timeWindow: timeWindow,
            isLocked: isLocked,
            notes: notes,
            openingHoursRequirement: openingHoursRequirement,
            verifiedOpeningHours: verifiedOpeningHours,
            publicTitle: publicTitle
        )
    }
}

struct NavigationRecovery: Codable, Equatable, Sendable {
    static let currentSchemaVersion = 2

    var schemaVersion: Int = NavigationRecovery.currentSchemaVersion
    /// Remaining stops only. The arrived/staying stop is stored in `arrivedWaypoint` and is never
    /// routed again.
    var waypoints: [NavigationRecoveryWaypoint]
    var arrivedWaypoint: NavigationRecoveryWaypoint?
    var originalDestination: NavigationRecoveryWaypoint?
    var completedWaypoints: [NavigationRecoveryWaypoint]?
    var skippedWaypoints: [NavigationRecoveryWaypoint]?
    let mode: RouteMode
    let preferences: RoutePreferences
    let updatedAt: Date
    var lifecycle: NavigationRecoveryLifecycle
    var tripStartedAt: Date?
    var observedDistance: Double?

    /// Legacy accessors keep older callers and tests source-compatible.
    var stoppedAtWaypoint: Bool {
        lifecycle == .arrivedAtStop || lifecycle == .stayingAtStop
    }
    var stayedAtWaypoint: Bool? { lifecycle == .stayingAtStop }
    var hasUnresolvedStops: Bool {
        waypoints.contains(where: \.needsVerification) || arrivedWaypoint?.needsVerification == true
    }

    init(waypoints: [NavigationRecoveryWaypoint],
         arrivedWaypoint: NavigationRecoveryWaypoint?,
         originalDestination: NavigationRecoveryWaypoint? = nil,
         completedWaypoints: [NavigationRecoveryWaypoint]?,
         skippedWaypoints: [NavigationRecoveryWaypoint]?,
         mode: RouteMode,
         preferences: RoutePreferences,
         updatedAt: Date,
         lifecycle: NavigationRecoveryLifecycle,
         tripStartedAt: Date?,
         observedDistance: Double?) {
        self.waypoints = waypoints
        self.arrivedWaypoint = arrivedWaypoint
        self.originalDestination = originalDestination
        self.completedWaypoints = completedWaypoints
        self.skippedWaypoints = skippedWaypoints
        self.mode = mode
        self.preferences = preferences
        self.updatedAt = updatedAt
        self.lifecycle = lifecycle
        self.tripStartedAt = tripStartedAt
        self.observedDistance = observedDistance
    }

    private enum CodingKeys: String, CodingKey {
        case schemaVersion, waypoints, arrivedWaypoint, originalDestination, completedWaypoints, skippedWaypoints
        case mode, preferences, updatedAt, lifecycle, tripStartedAt, observedDistance
        // V6.8 keys, decoded for migration only.
        case stoppedAtWaypoint, stayedAtWaypoint
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        schemaVersion = try container.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? 1
        waypoints = try container.decodeIfPresent([NavigationRecoveryWaypoint].self, forKey: .waypoints) ?? []
        completedWaypoints = try container.decodeIfPresent([NavigationRecoveryWaypoint].self, forKey: .completedWaypoints)
        skippedWaypoints = try container.decodeIfPresent([NavigationRecoveryWaypoint].self, forKey: .skippedWaypoints)
        originalDestination = try container.decodeIfPresent(NavigationRecoveryWaypoint.self, forKey: .originalDestination)
        mode = try container.decode(RouteMode.self, forKey: .mode)
        preferences = try container.decode(RoutePreferences.self, forKey: .preferences)
        updatedAt = try container.decode(Date.self, forKey: .updatedAt)
        tripStartedAt = try container.decodeIfPresent(Date.self, forKey: .tripStartedAt)
        observedDistance = try container.decodeIfPresent(Double.self, forKey: .observedDistance)

        if let lifecycle = try container.decodeIfPresent(NavigationRecoveryLifecycle.self, forKey: .lifecycle) {
            self.lifecycle = lifecycle
            arrivedWaypoint = try container.decodeIfPresent(NavigationRecoveryWaypoint.self, forKey: .arrivedWaypoint)
        } else {
            // V6.8 migration: the arrived stop had already been removed from the remaining route, so
            // its identity comes from completed history. Restoring a synthetic hold against the next
            // stop would have skipped it, which is exactly the defect this model replaces.
            let stayed = try container.decodeIfPresent(Bool.self, forKey: .stayedAtWaypoint) ?? false
            let stopped = try container.decodeIfPresent(Bool.self, forKey: .stoppedAtWaypoint) ?? false
            if stayed {
                lifecycle = .stayingAtStop
                arrivedWaypoint = completedWaypoints?.last
            } else if stopped {
                lifecycle = .arrivedAtStop
                arrivedWaypoint = completedWaypoints?.last
            } else {
                lifecycle = .navigating
                arrivedWaypoint = nil
            }
        }
        if lifecycle == .arrivedAtStop || lifecycle == .stayingAtStop, arrivedWaypoint == nil {
            arrivedWaypoint = completedWaypoints?.last
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(schemaVersion, forKey: .schemaVersion)
        try container.encode(waypoints, forKey: .waypoints)
        try container.encodeIfPresent(arrivedWaypoint, forKey: .arrivedWaypoint)
        try container.encodeIfPresent(originalDestination, forKey: .originalDestination)
        try container.encodeIfPresent(completedWaypoints, forKey: .completedWaypoints)
        try container.encodeIfPresent(skippedWaypoints, forKey: .skippedWaypoints)
        try container.encode(mode, forKey: .mode)
        try container.encode(preferences, forKey: .preferences)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(lifecycle, forKey: .lifecycle)
        try container.encodeIfPresent(tripStartedAt, forKey: .tripStartedAt)
        try container.encodeIfPresent(observedDistance, forKey: .observedDistance)
    }

    /// Structural validation protects the previous record from a corrupt or incoherent newer write.
    var isStructurallyValid: Bool {
        guard schemaVersion >= 1, schemaVersion <= Self.currentSchemaVersion,
              (1...(RouteDraft.maxStops + 2)).contains(waypoints.count),
              updatedAt.timeIntervalSinceReferenceDate.isFinite,
              NavigationSessionStore.supportsRecovery(mode) else { return false }
        if lifecycle == .arrivedAtStop || lifecycle == .stayingAtStop, arrivedWaypoint == nil {
            return false
        }
        var all = waypoints + (completedWaypoints ?? []) + (skippedWaypoints ?? [])
        if let arrivedWaypoint {
            if let completed = completedWaypoints?.first(where: { $0.id == arrivedWaypoint.id }) {
                guard completed == arrivedWaypoint else { return false }
            } else {
                all.append(arrivedWaypoint)
            }
        }
        guard Set(all.map(\.id)).count == all.count else { return false }
        return all.allSatisfy { $0.reference != .some(.currentLocation) }
    }
}

struct NavigationRecoveryNote: Codable, Equatable, Sendable {
    enum Kind: String, Codable, Sendable {
        case newerRevisionNotSaved
        case expired
        case unsupported
    }

    let kind: Kind
    let createdAt: Date
    let titles: [String]
}

enum NavigationRecoveryWriteResult: Equatable, Sendable {
    case saved(isReviewOnly: Bool)
    case preservedPrevious(missingTitles: [String])
    case unsupportedMode
    case futureSchemaProtected
    case invalid
}

enum NavigationRecoveryReadOutcome: String, Equatable, Sendable {
    case none
    case loaded
    case recoveredPrevious
    case expired
    case unsupported
    case corrupt
}

@MainActor
final class NavigationRecoveryReadState {
    var outcome: NavigationRecoveryReadOutcome = .none
}

@MainActor
struct NavigationSessionStore {
    let defaults: UserDefaults
    private let primaryKey = "navigation.recovery.v2"
    private let previousKey = "navigation.recovery.v2.previous"
    private let legacyKey = "navigation.recovery.v1"
    private let noteKey = "navigation.recovery.note.v1"
    private let readState = NavigationRecoveryReadState()
    var lastReadOutcome: NavigationRecoveryReadOutcome { readState.outcome }

    init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    nonisolated static func supportsRecovery(_ mode: RouteMode) -> Bool {
        mode == .driving || mode == .walking
    }

    nonisolated static func retention(for mode: RouteMode) -> TimeInterval? {
        switch mode {
        case .driving: 24 * 60 * 60
        case .walking: 12 * 60 * 60
        case .cycling, .transit: nil
        }
    }

    /// Backward-compatible entry point used by existing callers and tests.
    @discardableResult
    func store(_ waypoints: [RouteWaypoint], mode: RouteMode, preferences: RoutePreferences,
               stoppedAtWaypoint: Bool, now: Date = Date()) -> NavigationRecoveryWriteResult {
        store(waypoints, arrived: nil, completed: [], skipped: [], mode: mode,
              preferences: preferences,
              lifecycle: stoppedAtWaypoint ? .paused : .navigating,
              tripStartedAt: nil, observedDistance: 0, now: now)
    }

    @discardableResult
    func store(_ waypoints: [RouteWaypoint], arrived: RouteWaypoint?, completed: [RouteWaypoint],
               skipped: [RouteWaypoint], mode: RouteMode, preferences: RoutePreferences,
               lifecycle: NavigationRecoveryLifecycle, tripStartedAt: Date?,
               observedDistance: Double, originalDestination: RouteWaypoint? = nil,
               now: Date = Date()) -> NavigationRecoveryWriteResult {
        guard Self.supportsRecovery(mode) else { return .unsupportedMode }

        let primaryState = storedRecord(forKey: primaryKey)
        let previousState = storedRecord(forKey: previousKey)
        let legacyState = storedRecord(forKey: legacyKey)

        // A newer build owns its schema. Never rewrite its primary or backup slot. A normal
        // autosave may refresh a valid current primary while a newer backup is present, but it
        // must not rotate the current primary over that backup.
        if isFuture(primaryState) || isFuture(legacyState) {
            readState.outcome = .unsupported
            return .futureSchemaProtected
        }
        if isFuture(previousState) {
            guard case let .current(existing) = primaryState,
                  case .valid = validity(existing, now: now) else {
                readState.outcome = .unsupported
                return .futureSchemaProtected
            }
        }

        let remaining = waypoints.map(NavigationRecoveryWaypoint.init(waypoint:))
        let missing = remaining.filter { $0.reference == nil }
        // A valid previous record is never replaced by a newer record that cannot route all
        // remaining stops. The user is told that a recent revision was not fully saved.
        if !missing.isEmpty, hasValidRecord(now: now) {
            writeNote(NavigationRecoveryNote(
                kind: .newerRevisionNotSaved,
                createdAt: now,
                titles: missing.map { $0.publicTitle ?? $0.customName ?? String(localized: "Stop") }
            ))
            return .preservedPrevious(missingTitles: missing.map {
                $0.publicTitle ?? $0.customName ?? String(localized: "Stop")
            })
        }

        let record = NavigationRecovery(
            waypoints: remaining,
            arrivedWaypoint: arrived.map(NavigationRecoveryWaypoint.init(waypoint:)),
            originalDestination: originalDestination.map(NavigationRecoveryWaypoint.init(waypoint:)),
            completedWaypoints: completed.isEmpty ? nil : completed.map(NavigationRecoveryWaypoint.init(waypoint:)),
            skippedWaypoints: skipped.isEmpty ? nil : skipped.map(NavigationRecoveryWaypoint.init(waypoint:)),
            mode: mode,
            preferences: preferences,
            updatedAt: now,
            lifecycle: lifecycle,
            tripStartedAt: tripStartedAt,
            observedDistance: observedDistance
        )
        guard record.isStructurallyValid else { return .invalid }

        guard let envelope = encodeValidated(record) else { return .invalid }
        // Preserve the last valid current record before the primary slot changes. A failed or
        // corrupt new record can therefore always fall back to a routable itinerary. A future
        // previous slot is never replaced by the current rotation.
        if case .current = primaryState, !isFuture(previousState),
           let existing = defaults.data(forKey: primaryKey) {
            defaults.set(existing, forKey: previousKey)
        }
        defaults.set(envelope, forKey: primaryKey)
        defaults.removeObject(forKey: legacyKey)
        defaults.removeObject(forKey: noteKey)
        return .saved(isReviewOnly: record.hasUnresolvedStops)
    }

    func read(now: Date = Date()) -> NavigationRecovery? {
        let primaryState = storedRecord(forKey: primaryKey)
        let previousState = storedRecord(forKey: previousKey)

        switch primaryState {
        case .future:
            // The primary slot belongs to a newer build. Its record may not use today's required
            // fields, structure or digest. Preserve both slots and report the unsupported schema.
            readState.outcome = .unsupported
            return nil

        case let .current(record):
            switch validity(record, now: now) {
            case .valid:
                readState.outcome = .loaded
                return record
            case .expired:
                guard !isFuture(previousState) else {
                    readState.outcome = .unsupported
                    return nil
                }
                readState.outcome = .expired
                noteOutcome(.expired, record: record, now: now)
                clearRecords()
                return nil
            case .unsupported:
                guard !isFuture(previousState) else {
                    readState.outcome = .unsupported
                    return nil
                }
                readState.outcome = .unsupported
                noteOutcome(.unsupported, record: record, now: now)
                clearRecords()
                return nil
            case .corrupt:
                break
            }

        case .corrupt:
            break

        case .empty:
            if isFuture(previousState) {
                readState.outcome = .unsupported
                return nil
            }
            if defaults.data(forKey: legacyKey) != nil {
                return readLegacy(now: now)
            }
            readState.outcome = .none
            return nil
        }

        // The newest slot is unusable. A newer backup belongs to the future build: preserve both
        // slots and report unsupported instead of promoting or deleting anything.
        if isFuture(previousState) {
            readState.outcome = .unsupported
            return nil
        }
        // Promote the previously valid record instead of destroying both copies.
        if case let .current(record) = previousState {
            switch validity(record, now: now) {
            case .valid:
                if let previous = defaults.data(forKey: previousKey) {
                    defaults.set(previous, forKey: primaryKey)
                }
                readState.outcome = .recoveredPrevious
                return record
            case .expired:
                readState.outcome = .expired
                clearRecords()
                return nil
            case .unsupported:
                readState.outcome = .unsupported
                clearRecords()
                return nil
            case .corrupt:
                break
            }
        }
        readState.outcome = .corrupt
        clear()
        return nil
    }

    func note(now: Date = Date()) -> NavigationRecoveryNote? {
        guard let data = defaults.data(forKey: noteKey),
              let note = try? JSONDecoder().decode(NavigationRecoveryNote.self, from: data),
              now.timeIntervalSince(note.createdAt) >= 0,
              now.timeIntervalSince(note.createdAt) <= 7 * 24 * 60 * 60 else { return nil }
        return note
    }

    /// Normal cleanup after arrival, an ended trip or an explicit discard of the visible recovery.
    /// It removes only current-format records; a slot written by a newer build remains untouched.
    func clear() {
        guard !isFuture(storedRecord(forKey: primaryKey)) else { return }
        clearRecords()
        defaults.removeObject(forKey: noteKey)
    }

    private func clearRecords() {
        guard !isFuture(storedRecord(forKey: primaryKey)) else { return }
        let previousState = storedRecord(forKey: previousKey)
        let legacyState = storedRecord(forKey: legacyKey)
        defaults.removeObject(forKey: primaryKey)
        if !isFuture(previousState) {
            defaults.removeObject(forKey: previousKey)
        }
        if !isFuture(legacyState) {
            defaults.removeObject(forKey: legacyKey)
        }
    }

    private enum Validity { case valid, expired, unsupported, corrupt }

    private func validity(_ record: NavigationRecovery, now: Date) -> Validity {
        guard record.isStructurallyValid else { return .corrupt }
        guard let retention = Self.retention(for: record.mode) else { return .unsupported }
        let age = now.timeIntervalSince(record.updatedAt)
        guard age >= -60 else { return .corrupt }
        guard age <= retention else { return .expired }
        return .valid
    }

    private func readLegacy(now: Date) -> NavigationRecovery? {
        switch storedRecord(forKey: legacyKey) {
        case .future:
            readState.outcome = .unsupported
            return nil
        case let .current(record):
            switch validity(record, now: now) {
            case .valid:
                // Migration is completed by the next successful write. Until then the legacy slot
                // stays readable and preserved.
                readState.outcome = .recoveredPrevious
                return record
            case .expired:
                defaults.removeObject(forKey: legacyKey)
                readState.outcome = .expired
                return nil
            case .unsupported:
                defaults.removeObject(forKey: legacyKey)
                readState.outcome = .unsupported
                return nil
            case .corrupt:
                defaults.removeObject(forKey: legacyKey)
                readState.outcome = .corrupt
                return nil
            }
        case .empty:
            readState.outcome = .none
            return nil
        case .corrupt:
            defaults.removeObject(forKey: legacyKey)
            readState.outcome = .corrupt
            return nil
        }
    }

    private func noteOutcome(_ kind: NavigationRecoveryNote.Kind, record: NavigationRecovery,
                             now: Date) {
        guard note(now: now) == nil else { return }
        writeNote(NavigationRecoveryNote(kind: kind, createdAt: now, titles: []))
    }

    private func writeNote(_ note: NavigationRecoveryNote) {
        if let data = try? JSONEncoder().encode(note) { defaults.set(data, forKey: noteKey) }
    }

    private func hasValidRecord(now: Date) -> Bool {
        if case let .current(record) = storedRecord(forKey: primaryKey),
           case .valid = validity(record, now: now) { return true }
        if case let .current(record) = storedRecord(forKey: previousKey),
           case .valid = validity(record, now: now) { return true }
        if let data = defaults.data(forKey: legacyKey),
           let record = try? JSONDecoder().decode(NavigationRecovery.self, from: data),
           case .valid = validity(record, now: now) { return true }
        return false
    }

    private struct Envelope: Codable {
        let version: Int
        let digest: String
        let record: NavigationRecovery
    }

    /// Header-only probe. A future envelope may not decode into today's `Envelope` because its
    /// record, required fields or digest algorithm can differ, so version is checked first.
    private struct EnvelopeHeader: Decodable {
        let version: Int?
        let schemaVersion: Int?

        var effectiveVersion: Int? {
            [version, schemaVersion].compactMap { $0 }.max()
        }
    }

    private enum StoredRecord {
        case empty
        case current(NavigationRecovery)
        case future(version: Int)
        case corrupt
    }

    private func storedRecord(forKey key: String) -> StoredRecord {
        guard let data = defaults.data(forKey: key) else { return .empty }

        if let header = try? JSONDecoder().decode(EnvelopeHeader.self, from: data),
           let version = header.effectiveVersion,
           version > NavigationRecovery.currentSchemaVersion {
            return .future(version: version)
        }

        if let envelope = try? JSONDecoder().decode(Envelope.self, from: data) {
            guard envelope.version >= 1,
                  envelope.version <= NavigationRecovery.currentSchemaVersion,
                  let recordData = try? encoder.encode(envelope.record),
                  digest(recordData) == envelope.digest else { return .corrupt }
            return .current(envelope.record)
        }

        // Raw V6.8 record without an envelope.
        guard let record = try? JSONDecoder().decode(NavigationRecovery.self, from: data) else {
            return .corrupt
        }
        return .current(record)
    }

    private func isFuture(_ state: StoredRecord) -> Bool {
        if case .future = state { return true }
        return false
    }

    private func encodeValidated(_ record: NavigationRecovery) -> Data? {
        guard let recordData = try? encoder.encode(record) else { return nil }
        let envelope = Envelope(version: NavigationRecovery.currentSchemaVersion,
                                digest: digest(recordData), record: record)
        guard let data = try? encoder.encode(envelope),
              let decoded = try? JSONDecoder().decode(Envelope.self, from: data),
              decoded.version == NavigationRecovery.currentSchemaVersion,
              let decodedRecordData = try? encoder.encode(decoded.record),
              digest(decodedRecordData) == decoded.digest,
              decoded.record.isStructurallyValid else { return nil }
        return data
    }

    private var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }

    private func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

struct NavigationRequestGate {
    private(set) var earliest = Date.distantPast
    private var failures = 0

    mutating func begin(at time: Date) -> Bool {
        guard time >= earliest else { return false }
        earliest = time.addingTimeInterval(12)
        return true
    }

    mutating func completed(at time: Date, failure: Bool, throttled: Bool = false) {
        failures = failure ? min(5, failures + 1) : 0
        let delay = failure ? max(throttled ? 90 : 0, min(180, 12 * pow(2, Double(failures)))) : 12
        earliest = max(earliest, time.addingTimeInterval(delay))
    }
}
