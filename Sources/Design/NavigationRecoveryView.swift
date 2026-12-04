import SwiftUI

/// Recovery is explicit: the app never resumes guidance without confirmation. Completed stops stay
/// historical, skipped stops stay distinct, and stale voice/lane/preview commands are not restored.
@MainActor
struct NavigationRecoveryView: View {
    let recovery: NavigationRecovery?
    let onContinue: () -> Void
    let onDiscard: () -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale

    var body: some View {
        NavigationStack {
            Form {
                if let recovery {
                    Section("Saved navigation") {
                        LabeledContent("Mode", value: recovery.mode.title)
                        LabeledContent("Saved", value: recovery.updatedAt.formatted(
                            date: .abbreviated, time: .shortened
                        ))
                        Text("Continuing uses a fresh reliable location and recalculates the remaining route. Completed stops are never repeated.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
                                Text(stop.publicTitle ?? stop.customName ?? String(localized: "Stop"))
                                    .lineLimit(1)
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
                        Button("Continue navigation", systemImage: "location.fill") {
                            dismiss()
                            onContinue()
                        }
                        .buttonStyle(.borderedProminent)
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }
}
