import SwiftUI

/// Compact optimization entry point for the existing map-first planner. It never replaces the
/// accepted itinerary automatically; the comparison sheet is always explicit.
@MainActor
struct RouteOptimizationControl: View {
    let session: RoutePlanningSession
    @State private var review: OptimizationPreview?

    var body: some View {
        if session.canOptimize || !isIdle {
            VStack(alignment: .leading, spacing: 10) {
                switch session.optimizationState {
                case .idle:
                    Button {
                        NovaHaptics.selection()
                        session.requestOptimization()
                    } label: {
                        Label("Optimize stop order", systemImage: "wand.and.stars")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.accent)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(NovaPalette.accent.opacity(0.12),
                                        in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routeOptimizeOrder")
                case let .consentRequired(provider):
                    consentCard(provider: provider)
                case .loading:
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Optimizing stop order").font(.subheadline.weight(.semibold))
                        Spacer()
                        Button("Cancel") { session.cancelOptimization() }
                            .font(.subheadline.weight(.semibold))
                    }
                    .padding(12)
                    .novaGlassCard(radius: 16)
                case .noImprovement:
                    VStack(alignment: .leading, spacing: 6) {
                        Label("The current order is already efficient", systemImage: "checkmark.circle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.positive)
                        Text("No meaningful travel-time improvement was found within the evaluated alternatives.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Button("Try again") { session.requestOptimization() }
                            .font(.caption.weight(.semibold))
                    }
                    .padding(12)
                    .novaGlassCard(radius: 16)
                case let .failed(error):
                    VStack(alignment: .leading, spacing: 6) {
                        Label("Order optimization unavailable", systemImage: "exclamationmark.triangle.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.critical)
                        Text(error.message).font(.caption).foregroundStyle(.secondary)
                        Button("Try again") { session.requestOptimization() }
                            .font(.caption.weight(.semibold))
                    }
                    .padding(12)
                    .novaGlassCard(radius: 16)
                case let .preview(preview):
                    Button {
                        NovaHaptics.selection()
                        review = preview
                    } label: {
                        HStack {
                            Label("Review optimized order", systemImage: "arrow.left.arrow.right")
                            Spacer()
                            if preview.result.estimatedSavings > 0 {
                                Text(shortDuration(preview.result.estimatedSavings))
                                    .font(.caption.weight(.bold).monospacedDigit())
                            }
                        }
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(NovaPalette.accentGradient,
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("routeOptimizationPreviewReady")
                }

                if let schedule = session.itinerarySchedule {
                    TripScheduleSummaryView(schedule: schedule)
                }
            }
            .sheet(item: $review) { preview in
                OptimizationComparisonView(preview: preview, session: session)
            }
        }
    }

    private var isIdle: Bool {
        if case .idle = session.optimizationState { return true }
        return false
    }

    private func shortDuration(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        if minutes >= 60 {
            let hours = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? "−\(hours) h" : "−\(hours) h \(rem) min"
        }
        return "−\(minutes) min"
    }

    private func consentCard(provider: RoutingProviderKind) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Travel-time estimates from Valhalla", systemImage: "network")
                .font(.subheadline.weight(.bold))
            Text("This trip uses \(provider.title). To suggest a more efficient stop order, Nova Maps can send only the waypoint coordinates to a Valhalla travel-time matrix. Apple route geometry, instructions and identifiers are never sent. The final route stays on your selected provider.")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 10) {
                Button("Use Valhalla estimate") {
                    session.allowCrossProviderOptimizationAndRetry()
                }
                .font(.caption.weight(.bold))
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier("allowCrossProviderOptimization")
                Button("Not now") { session.cancelOptimization() }
                    .font(.caption.weight(.semibold))
            }
        }
        .padding(12)
        .novaGlassCard(radius: 16)
    }
}

@MainActor
struct OptimizationComparisonView: View {
    let preview: OptimizationPreview
    let session: RoutePlanningSession
    @Environment(\.dismiss) private var dismiss

    private var actualDurationDelta: TimeInterval {
        (preview.candidatePlan.selected?.duration ?? 0) - (preview.originalPlan.selected?.duration ?? 0)
    }

    private var actualDistanceDelta: Double {
        (preview.candidatePlan.selected?.distance ?? 0) - (preview.originalPlan.selected?.distance ?? 0)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header
                    comparison
                    scheduleDetails
                    conflicts
                    providerNote
                }
                .padding(NovaLayout.gutter)
            }
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Optimized order")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Keep original") {
                        session.cancelOptimization()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        session.applyOptimization()
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .disabled(preview.suggestedSchedule?.hasHardConflicts == true)
                    .accessibilityIdentifier("applyOptimizedOrder")
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(preview.result.method.title)
                .font(.caption.weight(.bold))
                .foregroundStyle(NovaPalette.accent)
                .textCase(.uppercase)
            Text(preview.result.isMeaningful
                 ? LocalizedStringKey("A more efficient stop order was found.")
                 : LocalizedStringKey("The current order is already efficient within the evaluated alternatives."))
                .font(.title3.weight(.bold))
            HStack(spacing: 16) {
                metric("Driving", formattedDuration(preview.candidatePlan.selected?.duration ?? 0))
                metric("Distance", formattedDistance(preview.candidatePlan.selected?.distance ?? 0))
                metric("Final arrival", formattedTime(preview.suggestedSchedule?.finalArrival
                                                      ?? preview.candidatePlan.selected?.arrival))
            }
            if preview.result.isMeaningful {
                Label(savingsText, systemImage: "arrow.down.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.positive)
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 20)
    }

    private var comparison: some View {
        VStack(alignment: .leading, spacing: 0) {
            rowHeader
            comparisonRow("Original order", schedule: preview.originalSchedule,
                          plan: preview.originalPlan, ids: preview.originalDraft.ordered.map(\.id))
            Divider()
            comparisonRow("Suggested order", schedule: preview.suggestedSchedule,
                          plan: preview.candidatePlan, ids: preview.candidateDraft.ordered.map(\.id))
        }
        .novaGlassCard(radius: 18)
    }

    private var rowHeader: some View {
        HStack(spacing: 8) {
            Text("Itinerary").frame(maxWidth: .infinity, alignment: .leading)
            Text("Driving").frame(width: 66, alignment: .trailing)
            Text("Arrival").frame(width: 66, alignment: .trailing)
        }
        .font(.caption2.weight(.bold))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private func comparisonRow(_ title: LocalizedStringKey, schedule: ItinerarySchedule?,
                               plan: RoutePlan, ids: [UUID]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(title).font(.subheadline.weight(.bold))
                Spacer()
                Text(formattedDuration(plan.selected?.duration ?? 0))
                    .font(.subheadline.monospacedDigit())
                    .frame(width: 66, alignment: .trailing)
                Text(formattedTime(schedule?.finalArrival ?? plan.selected?.arrival))
                    .font(.subheadline.monospacedDigit())
                    .frame(width: 66, alignment: .trailing)
            }
            Text(stopOrder(ids: ids))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(3)
            if let schedule {
                HStack(spacing: 12) {
                    Text("Drive \(formattedDuration(schedule.totalDriving))")
                    Text("Visit \(formattedDuration(schedule.totalVisit))")
                    Text("Wait \(formattedDuration(schedule.totalWaiting))")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var scheduleDetails: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Estimated times").font(.subheadline.weight(.bold))
            if let schedule = preview.suggestedSchedule {
                ForEach(schedule.stops) { stop in
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(stop.isOrigin ? String(localized: "Start") : "\(stop.index)")
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.secondary)
                            .frame(width: 22)
                        Text(stop.title).font(.subheadline).lineLimit(1)
                        Spacer()
                        if stop.plannedVisit > 0 {
                            Text("+\(formattedDuration(stop.plannedVisit))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Text(formattedTime(stop.arrival))
                            .font(.caption.monospacedDigit())
                    }
                }
            } else {
                Text("Schedule details are unavailable.").font(.caption).foregroundStyle(.secondary)
            }
            Text("Times use \(TimeZone.current.identifier) and static travel-time estimates. Future congestion is not predicted.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .novaGlassCard(radius: 18)
    }

    @ViewBuilder
    private var conflicts: some View {
        let conflicts = (preview.suggestedSchedule?.conflicts ?? [])
        if !conflicts.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Label("Schedule warnings", systemImage: "exclamationmark.triangle.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(conflicts.contains(where: \.isHard)
                                     ? NovaPalette.critical : .orange)
                ForEach(Array(conflicts.enumerated()), id: \.offset) { _, conflict in
                    Text(conflictDescription(conflict))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(12)
            .novaGlassCard(radius: 16)
        }
    }

    private var providerNote: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Routing: \(preview.routeProvider.title)")
            Text("Matrix candidate: \(preview.matrixProvider.title)")
            if preview.routeProvider != preview.matrixProvider {
                Text("The matrix is used only to propose an order. The final route was calculated and validated with \(preview.routeProvider.title).")
                    .foregroundStyle(.secondary)
            }
            Text(preview.matrixIsStatic
                 ? LocalizedStringKey("Matrix travel times are static estimates. Savings are not confirmed future traffic predictions.")
                 : LocalizedStringKey("Matrix travel times include provider time-dependent estimates."))
                .foregroundStyle(.secondary)
        }
        .font(.caption2)
        .padding(.horizontal, 4)
    }

    private func metric(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.subheadline.weight(.semibold).monospacedDigit())
        }
    }

    private var savingsText: String {
        var parts: [String] = []
        if actualDurationDelta < -1 {
            parts.append(String(localized: "\(formattedDuration(abs(actualDurationDelta))) faster"))
        }
        if abs(actualDistanceDelta) >= 100 {
            parts.append(String(localized: "\(formattedDistance(abs(actualDistanceDelta))) \(actualDistanceDelta < 0 ? "shorter" : "longer")"))
        }
        if parts.isEmpty {
            parts.append(String(localized: "Matrix estimate saves \(formattedDuration(preview.result.estimatedSavings))"))
        }
        return parts.joined(separator: " · ")
    }

    private func stopOrder(ids: [UUID]) -> String {
        let waypoints = preview.candidateDraft.ordered
        let map = Dictionary(uniqueKeysWithValues: preview.originalDraft.ordered.map { ($0.id, $0.title) })
        return ids.enumerated().map { index, id in
            let title = map[id] ?? waypoints.first(where: { $0.id == id })?.title ?? "Stop"
            return "\(index + 1). \(title)"
        }.joined(separator: "  →  ")
    }

    private func conflictDescription(_ conflict: ItineraryConflict) -> String {
        let time = formattedTime(conflict.estimatedArrival)
        let severity = conflict.isHard ? String(localized: "Hard conflict") : String(localized: "Warning")
        switch conflict.kind {
        case .timeWindow:
            return "\(severity): \(conflict.waypointTitle) at \(time)"
        case .openingHours:
            return "\(severity): \(conflict.waypointTitle) opening hours at \(time)"
        case .openingHoursUnknown:
            return "\(severity): \(conflict.waypointTitle) opening hours cannot be verified"
        case .departureInPast:
            return "\(severity): the estimated departure is in the past"
        }
    }

    private func formattedTime(_ date: Date?) -> String {
        guard let date else { return "–" }
        return date.formatted(date: .omitted, time: .shortened)
    }

    private func formattedDuration(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        if minutes >= 60 {
            let hours = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? "\(hours) h" : "\(hours) h \(rem) min"
        }
        return "\(minutes) min"
    }

    private func formattedDistance(_ meters: Double) -> String {
        if meters >= 1_000 {
            return String(format: "%.1f km", meters / 1_000)
        }
        return "\(Int(meters.rounded())) m"
    }
}

@MainActor
struct TripScheduleSummaryView: View {
    let schedule: ItinerarySchedule

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 14) {
                Label(formattedDuration(schedule.totalDriving), systemImage: "car.fill")
                Label(formattedTime(schedule.finalArrival), systemImage: "flag.checkered")
                if schedule.totalVisit > 0 {
                    Label(formattedDuration(schedule.totalVisit), systemImage: "clock.badge.checkmark")
                }
                if schedule.totalWaiting > 0 {
                    Label(formattedDuration(schedule.totalWaiting), systemImage: "hourglass")
                }
            }
            .font(.caption.weight(.semibold))
            if !schedule.conflicts.isEmpty {
                let hard = schedule.hardConflicts.count
                Label(hard > 0
                      ? LocalizedStringKey("\(hard) hard schedule conflict(s)")
                      : LocalizedStringKey("\(schedule.softConflicts.count) schedule warning(s)"),
                      systemImage: hard > 0 ? "exclamationmark.triangle.fill" : "exclamationmark.circle")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(hard > 0 ? NovaPalette.critical : .orange)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.gray.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func formattedDuration(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        if minutes >= 60 {
            let hours = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? "\(hours) h" : "\(hours) h \(rem) min"
        }
        return "\(minutes) min"
    }

    private func formattedTime(_ date: Date) -> String {
        date.formatted(date: .omitted, time: .shortened)
    }
}

extension ItineraryOptimizationError {
    var message: String {
        switch self {
        case .insufficientStops:
            return String(localized: "Add at least two intermediate stops before optimizing.")
        case .invalidMatrix:
            return String(localized: "The provider returned an unusable travel-time matrix.")
        case .missingMatrixEntry:
            return String(localized: "A directed travel time is missing for this itinerary.")
        case .unsupportedMode:
            return String(localized: "Order optimization is unavailable for this travel mode.")
        case .unsupportedPreferences:
            return String(localized: "The selected matrix provider cannot honor the active avoidance preferences. Choose Valhalla or clear the avoidance options.")
        case .unsupportedProvider:
            return String(localized: "The selected routing provider does not expose a travel-time matrix.")
        case .noFeasibleOrder:
            return String(localized: "No feasible order satisfies the hard constraints. The original itinerary is unchanged.")
        case .providerUnavailable:
            return String(localized: "The travel-time matrix provider is currently unavailable.")
        case .throttled:
            return String(localized: "Too many optimization requests. Try again later.")
        case .consentRequired:
            return String(localized: "Cross-provider travel-time estimates require explicit consent.")
        case .tooManyLocations:
            return String(localized: "The itinerary exceeds the supported matrix size.")
        case .missingLocation:
            return String(localized: "A waypoint location is unavailable. Resolve it before optimizing.")
        case .routeValidationFailed:
            return String(localized: "The suggested order could not be validated as a complete route. The original itinerary is unchanged.")
        }
    }
}
