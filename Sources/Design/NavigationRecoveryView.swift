import SwiftUI

/// Recovery is explicit: the app never resumes guidance without confirmation. Completed stops stay
/// historical, skipped stops stay distinct, and stale voice/lane/preview commands are not restored.
@MainActor
struct NavigationRecoveryView: View {
    let recovery: NavigationRecovery?
    var note: NavigationRecoveryNote? = nil
    let onContinue: () -> Void
    let onDiscard: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            Form {
                if let note {
                    Section {
                        Label(noteText(note), systemImage: "exclamationmark.triangle.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                if let recovery {
                    Section("Saved navigation") {
                        LabeledContent("Mode", value: recovery.mode.title)
                        LabeledContent("State", value: lifecycleTitle(recovery.lifecycle))
                        LabeledContent("Saved", value: recovery.updatedAt.formatted(
                            date: .abbreviated, time: .shortened
                        ))
                        Text("Continuing uses a fresh reliable location and recalculates the remaining route. Completed stops are never repeated.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    if let arrived = recovery.arrivedWaypoint {
                        Section(recovery.lifecycle == .stayingAtStop
                                ? LocalizedStringKey("Staying at stop")
                                : LocalizedStringKey("Arrived at stop")) {
                            Label(arrived.publicTitle ?? arrived.customName ?? String(localized: "Stop"),
                                  systemImage: recovery.lifecycle == .stayingAtStop
                                    ? "pause.circle.fill" : "checkmark.circle.fill")
                                .foregroundStyle(recovery.lifecycle == .stayingAtStop
                                    ? NovaPalette.warning : NovaPalette.positive)
                            Text(recovery.lifecycle == .stayingAtStop
                                 ? LocalizedStringKey("Navigation stays paused until you explicitly continue.")
                                 : LocalizedStringKey("Choose Continue to recalculate from a fresh location, or stay at this stop."))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    if let completed = recovery.completedWaypoints, !completed.isEmpty {
                        Section("Completed stops") {
                            ForEach(completed.indices, id: \.self) { index in
                                let stop = completed[index]
                                Label(stop.publicTitle ?? stop.customName ?? String(localized: "Stop"),
                                      systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(NovaPalette.positive)
                            }
                        }
                    }
                    Section("Remaining itinerary") {
                        ForEach(recovery.waypoints.indices, id: \.self) { index in
                            let stop = recovery.waypoints[index]
                            HStack(spacing: 10) {
                                Text("\(index + 1)")
                                    .font(.caption.weight(.bold).monospacedDigit())
                                    .foregroundStyle(.secondary)
                                    .frame(width: 20)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(stop.publicTitle ?? stop.customName ?? String(localized: "Stop"))
                                        .fixedSize(horizontal: false, vertical: true)
                                    if stop.needsVerification {
                                        Text("Verify this stop")
                                            .font(.caption2)
                                            .foregroundStyle(.orange)
                                    }
                                }
                            }
                        }
                    }
                    if let skipped = recovery.skippedWaypoints, !skipped.isEmpty {
                        Section("Skipped stops") {
                            ForEach(skipped.indices, id: \.self) { index in
                                let stop = skipped[index]
                                Label(stop.publicTitle ?? stop.customName ?? String(localized: "Stop"),
                                      systemImage: "forward.end.circle")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Section {
                        Button("Discard saved trip", role: .destructive) {
                            dismiss()
                            onDiscard()
                        }
                    }
                } else {
                    ContentUnavailableView("No saved navigation",
                                           systemImage: "clock.arrow.circlepath",
                                           description: Text("There is no recoverable trip."))
                }
            }
            .navigationTitle("Restore navigation")
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let recovery {
                    Button {
                        dismiss()
                        onContinue()
                    } label: {
                        Label(
                            LocalizedStringKey(recovery.lifecycle == .stayingAtStop || recovery.lifecycle == .arrivedAtStop
                                ? "Review stopped trip" : "Continue navigation"),
                            systemImage: "location.fill"
                        )
                    }
                    .buttonStyle(NovaPrimaryActionStyle())
                    .padding(NovaLayout.gutter)
                    .background(NovaPalette.cardSolid)
                    .accessibilityIdentifier("recoveryContinue")
                }
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private func lifecycleTitle(_ lifecycle: NavigationRecoveryLifecycle) -> String {
        switch lifecycle {
        case .navigating: return String(localized: "Navigating")
        case .paused: return String(localized: "Paused")
        case .arrivedAtStop: return String(localized: "Arrived at stop")
        case .stayingAtStop: return String(localized: "Staying at stop")
        case .preparing: return String(localized: "Preparing")
        case .awaitingConfirmation: return String(localized: "Awaiting confirmation")
        case .completed: return String(localized: "Completed")
        }
    }

    private func noteText(_ note: NavigationRecoveryNote) -> LocalizedStringKey {
        switch note.kind {
        case .newerRevisionNotSaved:
            return "A newer itinerary revision could not be fully saved. Review the remaining stops before continuing."
        case .expired:
            return "The saved navigation expired. Saved trips are not affected."
        case .unsupported:
            return "Navigation recovery is unavailable for this transport mode. Saved trips are not affected."
        }
    }
}
