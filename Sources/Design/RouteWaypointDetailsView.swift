import SwiftUI

/// Native editor for the optional V6.8 stop metadata. It is intentionally a form: visit duration,
/// arrival window, lock, opening-hours preference and private notes. One Save produces one undo
/// entry and one debounced route recalculation.
@MainActor
struct RouteWaypointDetailsView: View {
    let session: RoutePlanningSession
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

    init(session: RoutePlanningSession, waypoint: RouteWaypoint) {
        self.session = session
        self.waypoint = waypoint
        _visitMinutes = State(initialValue: max(0, (waypoint.plannedVisitSeconds ?? 0) / 60))
        _windowEnabled = State(initialValue: waypoint.timeWindow != nil)
        _windowKind = State(initialValue: waypoint.timeWindow?.kind ?? .after)
        _windowStart = State(initialValue: waypoint.timeWindow?.start ?? Date().addingTimeInterval(3_600))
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
                        .accessibilityIdentifier("waypointVisitDuration")
                    HStack(spacing: 8) {
                        ForEach([0.0, 5, 15, 30, 60], id: \.self) { value in
                            Button(shortDuration(value)) { visitMinutes = value }
                                .font(.caption.weight(.semibold))
                                .buttonStyle(.bordered)
                                .tint(visitMinutes == value ? NovaPalette.accent : Color.gray)
                        }
                    }
                    Text("A planned visit is not a mandatory timer. It is included in arrival estimates and optimization.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Arrival window") {
                    Toggle("Set an arrival window", isOn: $windowEnabled)
                        .accessibilityIdentifier("waypointWindowEnabled")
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
                             ? LocalizedStringKey("A hard conflict prevents applying an infeasible optimized order.")
                             : LocalizedStringKey("A soft conflict is shown as a warning and does not block the trip."))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Section("Ordering") {
                    Toggle("Lock this position", isOn: $locked)
                    Text("A locked stop keeps its absolute position during optimization.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Opening hours") {
                    if let hours = waypoint.verifiedOpeningHours, hours.isUsable {
                        Text("Verified weekly hours are available for this stop.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else {
                        Text("Verified opening hours are unavailable for this stop. Unknown hours are neither open nor closed.")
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

                if let message = validationMessage {
                    Section {
                        Text(message).font(.footnote).foregroundStyle(NovaPalette.critical)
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
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .accessibilityIdentifier("waypointDetailsSave")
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

    private func shortDuration(_ value: Double) -> String {
        switch value {
        case 0: String(localized: "None")
        case 60: String(localized: "1 h")
        default: String(localized: "\(Int(value)) min")
        }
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
        session.updateWaypointDetails(
            id: waypoint.id,
            visitSeconds: visitMinutes > 0 ? visitMinutes * 60 : nil,
            timeWindow: window,
            notes: notes,
            locked: locked,
            openingHoursRequirement: openingRequirement
        )
        dismiss()
    }
}
