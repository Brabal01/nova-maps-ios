import MapKit
import SwiftUI

/// A map feature selected during active navigation. The placeholder is shown immediately from the
/// annotation; richer MapKit metadata is filled in asynchronously without interrupting guidance.
@MainActor
struct NavigationPlaceCandidate: Identifiable, Equatable {
    let id: UUID
    var waypoint: RouteWaypoint
    var subtitle: String?
    var category: MKPointOfInterestCategory?
    var isResolved = false

    init(id: UUID = UUID(), waypoint: RouteWaypoint, subtitle: String?,
         category: MKPointOfInterestCategory?, isResolved: Bool = false) {
        self.id = id
        self.waypoint = waypoint
        self.subtitle = subtitle
        self.category = category
        self.isResolved = isResolved
    }
}

@MainActor
struct NavigationPlaceActionSheet: View {
    private enum PendingAction: Identifiable {
        case next
        case best(Int)
        case destination

        var id: String {
            switch self {
            case .next: "next"
            case let .best(index): "best-\(index)"
            case .destination: "destination"
            }
        }
    }

    let candidate: NavigationPlaceCandidate
    let session: NavigationSession
    let units: DistanceUnits
    let locale: Locale
    @Environment(\.dismiss) private var dismiss
    @State private var offer: NavigationInsertionOffer?
    @State private var estimating = true
    @State private var pending: PendingAction?
    @State private var overridePending: PendingAction?

    private var recommendation: NavigationInsertionRecommendation? {
        offer?.assessment.recommendation
    }

    private var nextAdditionalTime: TimeInterval? {
        offer?.validations[0]?.additionalTime
    }

    private var bestIndex: Int? { recommendation?.index }

    private var bestStopTitle: String? {
        guard let index = bestIndex,
              session.remainingTargets.indices.contains(index) else { return nil }
        return session.remainingTargets[index].title
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if let point = candidate.waypoint.point {
                        VStack(alignment: .leading, spacing: 7) {
                            Label(units.navigationDistance(meters: distanceTo(point), locale: locale),
                                  systemImage: "location")
                            if estimating {
                                Label("Calculating added time", systemImage: "clock")
                            } else {
                                Label(nextAdditionalText, systemImage: "clock.badge.plus")
                                Label(bestAdditionalText, systemImage: "arrow.triangle.branch")
                                if let recommendation, let finalArrival = recommendation.finalArrival {
                                    Label("Final arrival \(RouteText.clock(finalArrival, locale: locale))",
                                          systemImage: "flag.checkered")
                                }
                                if let recommendation, recommendation.waiting >= 60 {
                                    Label("Waiting \(RouteText.duration(recommendation.waiting, locale: locale))",
                                          systemImage: "hourglass")
                                }
                            }
                            openingRow
                            if !estimating { conflictRows }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    }
                    actions
                    Text("Your current route and live guidance stay active while you decide.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .padding(NovaLayout.gutter)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Selected place")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
        }
        .presentationDetents([.height(430), .medium])
        .presentationBackgroundInteraction(.enabled(upThrough: .height(430)))
        .task(id: candidate.id) {
            estimating = true
            offer = await session.bestInsertionOffer(for: candidate.waypoint)
            estimating = false
        }
        .confirmationDialog(confirmationTitle,
                            isPresented: Binding(
                                get: { pending != nil },
                                set: { if !$0 { pending = nil } }
                            ),
                            presenting: pending) { action in
            switch action {
            case .next:
                Button("Add as next stop") {
                    commit(.next, override: false)
                }
            case let .best(index):
                Button("Insert at best position") {
                    commit(.best(index), override: false)
                }
            case .destination:
                Button("Keep remaining stops and set destination") {
                    commit(.destination, override: false)
                }
            }
            Button("Cancel", role: .cancel) { pending = nil }
        } message: { action in
            Text(verbatim: confirmationMessage(action))
        }
        .confirmationDialog("Hard stop constraint",
                            isPresented: Binding(
                                get: { overridePending != nil },
                                set: { if !$0 { overridePending = nil } }
                            ),
                            presenting: overridePending) { action in
            Button("Override and apply anyway", role: .destructive) {
                overridePending = nil
                commit(action, override: true)
            }
            Button("Keep current route", role: .cancel) { overridePending = nil }
        } message: { action in
            Text(verbatim: overrideMessage(action))
        }
    }

    private func commit(_ action: PendingAction, override: Bool) {
        let applied: Bool
        switch action {
        case .next:
            applied = session.addStopQuick(candidate.waypoint, before: 0,
                                           offerToken: offer?.token,
                                           overrideHardConflicts: override)
        case let .best(index):
            applied = session.addStopQuick(candidate.waypoint, before: index,
                                           offerToken: offer?.token,
                                           overrideHardConflicts: override)
        case .destination:
            applied = session.setDestinationQuick(candidate.waypoint,
                                                  offerToken: offer?.token,
                                                  overrideHardConflicts: override)
        }
        pending = nil
        if applied {
            dismiss()
        } else if session.message == .constraintConflict {
            overridePending = action
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(candidate.waypoint.title)
                .font(.title3.weight(.bold))
                .accessibilityIdentifier("navigationPlaceTitle")
            if let subtitle = candidate.subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            if let category = candidate.category {
                Label(categoryTitle(category), systemImage: categorySymbol(category))
                    .font(.caption.weight(.medium))
                    .foregroundStyle(NovaPalette.accent)
            }
            if !candidate.isResolved {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text("Loading place details").font(.caption2).foregroundStyle(.secondary)
                }
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 18)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Button {
                pending = .next
            } label: {
                actionLabel("Add as next stop", icon: "arrow.down.to.line.compact",
                            prominent: true)
            }
            .buttonStyle(.plain)
            .disabled(!session.canQuickEdit || estimating)
            .accessibilityIdentifier("navigationAddNextStop")

            Button {
                if let bestIndex { pending = .best(bestIndex) }
            } label: {
                actionLabel("Insert at best position", icon: "arrow.triangle.branch",
                            prominent: false)
            }
            .buttonStyle(.plain)
            .disabled(!session.canQuickEdit || bestIndex == nil)
            .accessibilityIdentifier("navigationInsertBestStop")

            Button {
                pending = .destination
            } label: {
                actionLabel("Set as new destination", icon: "mappin.and.ellipse",
                            prominent: false)
            }
            .buttonStyle(.plain)
            .disabled(!session.canQuickEdit)
            .accessibilityIdentifier("navigationSetNewDestination")

            if let bestStopTitle, let recommendation, !recommendation.isTimeOptimal {
                Text("Suggested before \(bestStopTitle) by route position, not a time-optimal order.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            if !session.canQuickEdit {
                Text("Stop editing is unavailable until the current route is active.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var nextAdditionalText: String {
        guard let nextAdditionalTime else { return String(localized: "Next stop: added time unavailable") }
        return String(localized: "Next stop: about +\(duration(nextAdditionalTime))")
    }

    private var bestAdditionalText: String {
        guard let recommendation else {
            return String(localized: "Best position unavailable")
        }
        guard let additional = recommendation.additionalDrivingTime else {
            return String(localized: "Best position: added time unavailable")
        }
        if offer?.isValidated(recommendation.index) == true {
            return String(localized: "Best position: about +\(duration(additional)), route validated")
        }
        return String(localized: "Best position: directed estimate about +\(duration(additional)), not a full route check")
    }

    private var conflictRows: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let offer {
                if offer.assessment.recommendation == nil, !offer.assessment.bestConflicts.isEmpty {
                    Label("No position satisfies the hard constraints. A manual position requires an explicit override.",
                          systemImage: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                    Text(verbatim: conflictDescription(offer.assessment.bestConflicts))
                        .foregroundStyle(.secondary)
                }
                if !offer.assessment.conflicts(at: 0).isEmpty {
                    Label("Adding as the next stop conflicts with a hard constraint.",
                          systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                    Text(verbatim: conflictDescription(offer.assessment.conflicts(at: 0)))
                        .foregroundStyle(.secondary)
                }
            }
        }
        .font(.caption2)
    }

    private func conflictDescription(_ conflicts: [ItineraryConflict]) -> String {
        conflicts.map { conflict in
            let kind: String
            switch conflict.kind {
            case .timeWindow: kind = String(localized: "arrival window")
            case .openingHours: kind = String(localized: "verified opening hours")
            case .openingHoursUnknown: kind = String(localized: "unverified opening hours")
            case .departureInPast: kind = String(localized: "departure in the past")
            }
            return "\(conflict.waypointTitle): \(kind)"
        }.joined(separator: "; ")
    }

    private func overrideMessage(_ action: PendingAction) -> String {
        let conflicts: [ItineraryConflict]
        switch action {
        case .next, .destination:
            conflicts = offer?.assessment.conflicts(at: 0) ?? []
        case let .best(index):
            conflicts = offer?.assessment.conflicts(at: index) ?? []
        }
        let detail = conflicts.isEmpty ? String(localized: "A hard stop constraint would be violated.") : conflictDescription(conflicts)
        return detail + " " + String(localized: "Overriding applies only to this proposal; saved-trip constraints are unchanged.")
    }

    @ViewBuilder
    private var openingRow: some View {
        if let hours = candidate.waypoint.verifiedOpeningHours, hours.isUsable {
            if hours.openInterval(containing: Date()) != nil {
                Label("Open now · verified hours", systemImage: "clock.badge.checkmark")
            } else if let next = hours.nextOpening(after: Date()) {
                Label("Closed now · opens \(next.formatted(date: .omitted, time: .shortened))",
                      systemImage: "clock.badge.xmark")
            } else {
                Label("Opening hours verified; current status unavailable",
                      systemImage: "clock")
            }
        } else {
            Label("Opening hours not verified", systemImage: "clock")
        }
    }

    private var confirmationTitle: LocalizedStringKey {
        guard let pending else { return "Change itinerary?" }
        switch pending {
        case .next: return "Add as the next stop?"
        case .best: return "Insert at the suggested position?"
        case .destination: return "Set a new destination?"
        }
    }

    private func confirmationMessage(_ action: PendingAction) -> String {
        let estimate: String
        switch action {
        case .next:
            estimate = nextAdditionalTime.map { String(localized: "About +\(duration($0)) of additional driving.") }
                ?? String(localized: "Added driving time is unavailable.")
        case .best:
            if let recommendation, offer?.isValidated(recommendation.index) == true,
               let additional = recommendation.additionalDrivingTime {
                estimate = String(localized: "Validated route: about +\(duration(additional)) of additional driving.")
            } else if let additional = recommendation?.additionalDrivingTime {
                estimate = String(localized: "Directed estimate: about +\(duration(additional)); the replacement route is validated before it replaces the current one.")
            } else {
                estimate = String(localized: "Added driving time is unavailable.")
            }
        case .destination:
            estimate = String(localized: "Remaining required stops are preserved where a valid route exists.")
        }
        return estimate + " " + String(localized: "The original route stays active until the replacement is validated.")
    }

    private func actionLabel(_ title: LocalizedStringKey, icon: String,
                             prominent: Bool) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(prominent ? Color.white : NovaPalette.accent)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background(
                prominent ? AnyShapeStyle(NovaPalette.accentGradient)
                    : AnyShapeStyle(NovaPalette.accent.opacity(0.12)),
                in: RoundedRectangle(cornerRadius: 15, style: .continuous)
            )
    }

    private func distanceTo(_ point: GeoPoint) -> Double {
        session.frame?.position.distance(to: point) ?? 0
    }

    private func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        if minutes >= 60 {
            let hours = minutes / 60
            let remainder = minutes % 60
            return remainder == 0 ? "\(hours) h" : "\(hours) h \(remainder) min"
        }
        return "\(minutes) min"
    }

    private func categoryTitle(_ category: MKPointOfInterestCategory) -> LocalizedStringKey {
        switch category {
        case .restaurant: "Restaurant"
        case .cafe: "Café"
        case .gasStation: "Fuel station"
        case .evCharger: "EV charging"
        case .parking: "Parking"
        case .foodMarket: "Supermarket"
        case .pharmacy: "Pharmacy"
        case .hotel: "Hotel"
        case .restroom: "Restroom"
        case .park: "Park"
        case .hospital: "Hospital"
        default: "Place"
        }
    }

    private func categorySymbol(_ category: MKPointOfInterestCategory) -> String {
        switch category {
        case .restaurant: "fork.knife"
        case .cafe: "cup.and.saucer.fill"
        case .gasStation: "fuelpump.fill"
        case .evCharger: "bolt.car.fill"
        case .parking: "parkingsign"
        case .foodMarket: "cart.fill"
        case .pharmacy: "cross.case.fill"
        case .hotel: "bed.double.fill"
        case .restroom: "figure.dress.line.vertical.figure"
        case .park: "tree.fill"
        case .hospital: "cross.fill"
        default: "mappin"
        }
    }
}
