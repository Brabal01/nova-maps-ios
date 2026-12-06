import Foundation

struct TransitLiveUpdate: Equatable, Sendable {
    let tripID: String
    let departure: Date?
    let arrival: Date?
    let boardingPlatform: String?
    let cancelled: Bool
    let fetchedAt: Date
}

struct TransitProgressSnapshot: Equatable, Sendable {
    let activeLegIndex: Int
    let activeLeg: TransitLegDetails
    let nextLeg: TransitLegDetails?
    let remainingStops: Int
    let nextStopName: String?
    let minutesToDeparture: Int?
    let minutesToAlight: Int
    let isEstimatedPosition: Bool
    let isRealTimeSchedule: Bool
    let missedConnection: Bool
    let statusSummary: String
    var liveUpdatedAt: Date? = nil
}

struct TransitNavigationTracker {
    private(set) var legs: [TransitLegDetails]
    private(set) var activeIndex: Int = 0
    private(set) var liveUpdatedAt: Date? = nil

    init(legs: [TransitLegDetails]) {
        self.legs = legs
    }

    static let fixFreshness: TimeInterval = 25

    mutating func evaluate(at now: Date, location: GeoPoint?, accuracy: Double?,
                           fixAge: TimeInterval? = nil,
                           allowScheduleAdvance: Bool = true) -> TransitProgressSnapshot? {
        guard !legs.isEmpty else { return nil }

        // Advance automatically based on arrival/departure schedule or GPS proximity to next boarding stop.
        let hasLiveGPS = location != nil && (accuracy ?? .infinity) <= 65 &&
            (fixAge.map { $0 <= Self.fixFreshness } ?? true)
        if hasLiveGPS, let location {
            // Check if user has clearly progressed into a later leg. A location still at the current
            // boarding stop is ambiguous when two legs share or nearly share that stop; require
            // actual distance from the current boarding point before advancing by GPS.
            let currentBoardingDistance = location.distance(to: legs[activeIndex].boardingStop.point)
            for idx in activeIndex..<legs.count {
                let leg = legs[idx]
                if idx > activeIndex && currentBoardingDistance >= 120 &&
                    now >= leg.start.addingTimeInterval(-60) &&
                    location.distance(to: leg.boardingStop.point) < 120 {
                    activeIndex = idx
                }
            }
        }
        let atCurrentBoarding = hasLiveGPS && location.map {
            $0.distance(to: legs[activeIndex].boardingStop.point) < 120
        } == true
        // Clock progression is an estimate. A fresh live fix still standing at the boarding stop must
        // not be moved onto the next leg merely because the scheduled end passed. Manual stepping
        // must also survive a stale schedule.
        if allowScheduleAdvance, !atCurrentBoarding {
            while activeIndex + 1 < legs.count && now >= legs[activeIndex].end.addingTimeInterval(30) {
                activeIndex += 1
            }
        }

        let leg = legs[activeIndex]
        let next = legs.indices.contains(activeIndex + 1) ? legs[activeIndex + 1] : nil
        let isEstimated = !hasLiveGPS || leg.kind == .subway
        let missedConnection = hasLiveGPS && leg.isTransitVehicle &&
            now > leg.start.addingTimeInterval(60) &&
            location.map { $0.distance(to: leg.boardingStop.point) < 120 } == true

        let remainingStops: Int
        let nextStopName: String?
        if leg.isTransitVehicle {
            let upcoming = leg.intermediateStops.filter { stop in
                if let time = stop.effectiveTime { return time > now }
                return true
            }
            remainingStops = upcoming.count + 1
            nextStopName = upcoming.first?.name ?? leg.alightStop.name
        } else {
            remainingStops = 0
            nextStopName = leg.alightStop.name
        }

        let departureSeconds = leg.start.timeIntervalSince(now)
        let alightSeconds = leg.end.timeIntervalSince(now)
        let minutesToDeparture: Int? = if now < leg.start, departureSeconds.isFinite {
            max(0, Int(ceil(min(86_400 * 7, departureSeconds) / 60)))
        } else {
            nil
        }
        let minutesToAlight = alightSeconds.isFinite
            ? max(0, Int(ceil(min(86_400 * 7, max(0, alightSeconds)) / 60)))
            : 0

        let status: String
        if missedConnection {
            status = String(localized: "Scheduled departure has passed. Check the next departure.")
        } else if leg.kind == .walk {
            status = String(localized: "Walk to \(leg.alightStop.name)")
        } else if let mins = minutesToDeparture, mins > 0 {
            let line = leg.shortName ?? leg.kind.title
            status = String(localized: "Board \(line) in \(mins) min")
        } else {
            status = String(localized: "Exit at \(leg.alightStop.name)")
        }

        return TransitProgressSnapshot(
            activeLegIndex: activeIndex,
            activeLeg: leg,
            nextLeg: next,
            remainingStops: remainingStops,
            nextStopName: nextStopName,
            minutesToDeparture: minutesToDeparture,
            minutesToAlight: minutesToAlight,
            isEstimatedPosition: isEstimated,
            isRealTimeSchedule: leg.isRealTime,
            missedConnection: missedConnection,
            statusSummary: status,
            liveUpdatedAt: liveUpdatedAt
        )
    }

    /// Applies a bounded foreground live update matched by service `tripID` (TRANSIT-002).
    /// Updates predicted times, platform and cancellation without auto-confirming physical boarding.
    @discardableResult
    mutating func applyLiveUpdate(_ update: TransitLiveUpdate) -> Bool {
        guard let index = legs.firstIndex(where: { $0.tripID == update.tripID }) else { return false }
        var leg = legs[index]
        if let departure = update.departure {
            leg.start = departure
        }
        if let arrival = update.arrival {
            leg.end = arrival
        }
        if let platform = update.boardingPlatform, !platform.isEmpty {
            let stop = leg.boardingStop
            leg.boardingStop = TransitStop(
                id: stop.id,
                name: stop.name,
                point: stop.point,
                scheduledArrival: stop.scheduledArrival,
                arrival: stop.arrival,
                scheduledDeparture: stop.scheduledDeparture,
                departure: update.departure ?? stop.departure,
                platform: platform
            )
        }
        leg.cancelled = update.cancelled
        leg.isRealTime = true
        legs[index] = leg
        liveUpdatedAt = update.fetchedAt
        return true
    }

    mutating func stepForward() {
        if activeIndex + 1 < legs.count { activeIndex += 1 }
    }

    mutating func stepBackward() {
        if activeIndex > 0 { activeIndex -= 1 }
    }
}
