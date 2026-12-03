import Foundation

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
    let statusSummary: String
}

struct TransitNavigationTracker {
    let legs: [TransitLegDetails]
    private(set) var activeIndex: Int = 0

    init(legs: [TransitLegDetails]) {
        self.legs = legs
    }

    mutating func evaluate(at now: Date, location: GeoPoint?, accuracy: Double?) -> TransitProgressSnapshot? {
        guard !legs.isEmpty else { return nil }

        // Advance automatically based on arrival/departure schedule or GPS proximity to next boarding stop.
        let hasLiveGPS = location != nil && (accuracy ?? .infinity) <= 65
        if hasLiveGPS, let location {
            // Check if user has clearly progressed into a later leg.
            for idx in activeIndex..<legs.count {
                let leg = legs[idx]
                if idx > activeIndex && now >= leg.start.addingTimeInterval(-60) &&
                    location.distance(to: leg.boardingStop.point) < 120 {
                    activeIndex = idx
                }
            }
        }
        while activeIndex + 1 < legs.count && now >= legs[activeIndex].end.addingTimeInterval(30) {
            activeIndex += 1
        }

        let leg = legs[activeIndex]
        let next = legs.indices.contains(activeIndex + 1) ? legs[activeIndex + 1] : nil
        let isEstimated = !hasLiveGPS || leg.kind == .subway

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
        if leg.kind == .walk {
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
            statusSummary: status
        )
    }

    mutating func stepForward() {
        if activeIndex + 1 < legs.count { activeIndex += 1 }
    }

    mutating func stepBackward() {
        if activeIndex > 0 { activeIndex -= 1 }
    }
}
