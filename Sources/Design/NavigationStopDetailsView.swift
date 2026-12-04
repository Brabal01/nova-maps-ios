import SwiftUI

/// Active-navigation editor for one remaining stop. It changes visit and constraint metadata only;
/// the accepted route geometry is not replaced. Detailed editing remains gated by `canModify`.
@MainActor
struct NavigationStopDetailsView: View {
    let session: NavigationSession
    let waypoint: RouteWaypoint
    @Environment(\.dismiss) private var dismiss

    @State private var visitMinutes: Double
    @State private var windowEnabled: Bool
    @State private var windowKind: WaypointTimeWindow.Kind
    @State private var windowStart: Date
    @State private var windowEnd: Date
    @State private var windowHard: Bool
    @State private var locked: Bool
    @State private var notes: String
    @State private var openingRequirement: OpeningHoursRequirement
    @State private var validationMessage: String?

    init(session: NavigationSession, waypoint: RouteWaypoint) {
        self.session = session
        self.waypoint = waypoint
        _visitMinutes = State(initialValue: max(0, (waypoint.plannedVisitSeconds ?? 0) / 60))
        _windowEnabled = State(initialValue: waypoint.timeWindow != nil)
        _windowKind = State(initialValue: waypoint.timeWindow?.kind ?? .after)
        _windowStart = State(initialValue: waypoint.timeWindow?.start
            ?? Date().addingTimeInterval(3_600))
        _windowEnd = State(initialValue: waypoint.timeWindow?.end
            ?? Date().addingTimeInterval(7_200))
        _windowHard = State(initialValue: waypoint.timeWindow?.isHard ?? false)
        _locked = State(initialValue: waypoint.isLocked)
        _notes = State(initialValue: waypoint.notes ?? "")
        _openingRequirement = State(initialValue: waypoint.openingHoursRequirement)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text(waypoint.title).font(.headline)
                    if let point = waypoint.point {
                        Text(point.copyText).font(.caption).foregroundStyle(.secondary)
                    }
                }

                Section("Planned visit") {
                    HStack {
                        Text("Duration")
                        Spacer()
                        Text(visitLabel).foregroundStyle(.secondary)
                    }
                    Slider(value: $visitMinutes, in: 0...180, step: 5)
                        .accessibilityIdentifier("navigationWaypointVisitDuration")
                    Text("A planned visit is included in remaining arrival estimates. It is not a mandatory timer.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Arrival window") {
                    Toggle("Set an arrival window", isOn: $windowEnabled)
                    if windowEnabled {
                        Picker("Constraint", selection: $windowKind) {
                            ForEach([WaypointTimeWindow.Kind.after, .before, .between, .preferred],
                                    id: \.self) { kind in
                                Text(kind.title).tag(kind)
                            }
                        }
                        DatePicker("Time", selection: $windowStart,
                                   displayedComponents: [.date, .hourAndMinute])
                        if windowKind == .between {
                            DatePicker("Until", selection: $windowEnd,
                                       displayedComponents: [.date, .hourAndMinute])
                        }
                        Toggle("Hard constraint", isOn: $windowHard)
                        Text(windowHard
                             ? LocalizedStringKey("A hard conflict prevents applying an infeasible order.")
                             : LocalizedStringKey("A soft conflict is shown as a warning and does not block the trip."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Ordering") {
                    Toggle("Lock this position", isOn: $locked)
                    Text("Locked stops keep their absolute position when optimizing the remaining itinerary.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Opening hours") {
                    if let hours = waypoint.verifiedOpeningHours, hours.isUsable {
                        Text("Verified weekly hours are available for this stop.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Verified opening hours are unavailable. Unknown hours are neither open nor closed.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Picker("Planning preference", selection: $openingRequirement) {
                        Text("No requirement").tag(OpeningHoursRequirement.none)
                        Text("Prefer open on arrival").tag(OpeningHoursRequirement.preferOpen)
                        Text("Require open for the visit").tag(OpeningHoursRequirement.requireOpen)
                    }
                    if openingRequirement == .requireOpen,
                       waypoint.verifiedOpeningHours?.isUsable != true {
                        Text("This requirement cannot currently be verified. The itinerary will not be marked feasible.")
                            .font(.caption)
                            .foregroundStyle(NovaPalette.critical)
                    }
                }

                Section("Notes") {
                    TextField("Private note", text: $notes, axis: .vertical)
                        .lineLimit(3...6)
                }

                if let validationMessage {
                    Section {
                        Text(validationMessage).font(.footnote).foregroundStyle(NovaPalette.critical)
                    }
                }
            }
            .navigationTitle("Stop details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold)
                }
            }
        }
    }

    private var visitLabel: String {
        guard visitMinutes > 0 else { return String(localized: "None") }
        let minutes = Int(visitMinutes.rounded())
        if minutes >= 60 {
            let hours = minutes / 60
            let remainder = minutes % 60
            return remainder == 0
                ? String(localized: "\(hours) h")
                : String(localized: "\(hours) h \(remainder) min")
        }
        return String(localized: "\(minutes) min")
    }

    private func save() {
        var window: WaypointTimeWindow?
        if windowEnabled {
            switch windowKind {
            case .after: window = .after(windowStart, hard: windowHard)
            case .before: window = .before(windowStart, hard: windowHard)
            case .between:
                guard windowEnd > windowStart else {
                    validationMessage = String(localized: "The end of the arrival window must be after its start.")
                    return
                }
                window = .between(windowStart, windowEnd, hard: windowHard)
            case .preferred: window = .preferred(windowStart, hard: windowHard)
            }
        }
        var updated = waypoint
        updated.plannedVisitSeconds = visitMinutes > 0 ? visitMinutes * 60 : nil
        updated.timeWindow = window
        updated.isLocked = locked
        updated.notes = notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? nil : notes
        updated.openingHoursRequirement = openingRequirement
        if session.updateRemainingWaypoint(updated) {
            dismiss()
        } else {
            validationMessage = String(localized: "Stop editing is unavailable while driving.")
        }
    }
}
