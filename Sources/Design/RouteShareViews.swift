import SwiftUI

/// Plain-text itinerary share builder. It deliberately carries only public itinerary information:
/// stop order, public titles, planned schedule and optional visit durations. Provider route geometry,
/// maneuver text and restricted metadata are never included.
enum RouteShareBuilder {
    static func text(record: RouteRecord, includePrivateDetails: Bool, locale: Locale) -> String {
        let itinerary = record.itinerary
        var lines: [String] = []
        lines.append(record.name.isEmpty ? String(localized: "Nova Maps trip") : record.name)
        lines.append(itinerary.mode.title)
        switch itinerary.schedule {
        case .now:
            lines.append(String(localized: "Departure: now"))
        case let .depart(date):
            lines.append(String(localized: "Departure: \(date.formatted(date: .abbreviated, time: .shortened))"))
        case let .arrive(date):
            lines.append(String(localized: "Arrive by: \(date.formatted(date: .abbreviated, time: .shortened))"))
        }
        lines.append("")

        for (index, waypoint) in itinerary.waypoints.enumerated() {
            let role: String
            if index == 0 { role = String(localized: "Origin") }
            else if index == itinerary.waypoints.count - 1 { role = String(localized: "Destination") }
            else { role = String(localized: "Stop \(index)") }
            let title = displayTitle(waypoint, includePrivateDetails: includePrivateDetails,
                                     locale: locale)
            lines.append("\(index + 1). \(role): \(title)")
            if let visit = waypoint.plannedVisitSeconds, visit > 0 {
                lines.append("   \(String(localized: "Planned visit")): \(duration(visit))")
            }
            if let window = waypoint.timeWindow, window.isValid {
                lines.append("   \(window.summary)\(window.isHard ? " (\(String(localized: "hard")))" : "")")
            }
            if waypoint.locked {
                lines.append("   \(String(localized: "Position locked"))")
            }
            if includePrivateDetails, let notes = waypoint.notes, !notes.isEmpty {
                lines.append("   \(String(localized: "Note")): \(notes)")
            }
            if includePrivateDetails, case let .coordinate(point) = waypoint.reference {
                lines.append("   \(point.latitude), \(point.longitude)")
            }
        }
        lines.append("")
        lines.append(String(localized: "Shared from Nova Maps. Times are estimates; future traffic is not predicted."))
        return lines.joined(separator: "\n")
    }

    private static func displayTitle(_ waypoint: RouteItinerary.Waypoint,
                                     includePrivateDetails: Bool, locale: Locale) -> String {
        if includePrivateDetails, let name = waypoint.customName, !name.isEmpty { return name }
        if let title = waypoint.publicTitle, !title.isEmpty { return title }
        if let name = waypoint.customName, !name.isEmpty { return name }
        switch waypoint.reference {
        case .currentLocation:
            return String(localized: "Current location")
        case let .coordinate(point):
            return point.displayText(locale: locale)
        case .applePlace:
            return String(localized: "Saved place")
        }
    }

    private static func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        if minutes >= 60 {
            let hours = minutes / 60
            let remainder = minutes % 60
            return remainder == 0 ? "\(hours) h" : "\(hours) h \(remainder) min"
        }
        return "\(minutes) min"
    }
}

@MainActor
struct RouteSharePreviewView: View {
    let record: RouteRecord
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var includePrivateDetails = false

    private var text: String {
        RouteShareBuilder.text(record: record, includePrivateDetails: includePrivateDetails,
                               locale: locale)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Toggle("Include private labels and notes", isOn: $includePrivateDetails)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .novaGlassCard(radius: 16)
                    .accessibilityIdentifier("shareIncludePrivate")

                ScrollView {
                    Text(text)
                        .font(.callout.monospaced())
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                }
                .background(Color.gray.opacity(0.08), in: RoundedRectangle(cornerRadius: 16, style: .continuous))

                Text("Only the itinerary order, public titles and planned schedule are shared. Route geometry, provider identifiers and restricted metadata are never included.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
            .padding(NovaLayout.gutter)
            .navigationTitle("Share itinerary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    ShareLink(item: text) {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                    .accessibilityIdentifier("shareItineraryAction")
                }
            }
        }
    }
}

@MainActor
struct RouteNotesEditorView: View {
    let record: RouteRecord
    let library: RouteLibrary
    @Environment(\.dismiss) private var dismiss
    @State private var notes: String

    init(record: RouteRecord, library: RouteLibrary) {
        self.record = record
        self.library = library
        _notes = State(initialValue: record.notes ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Trip notes") {
                    TextField("Private notes", text: $notes, axis: .vertical)
                        .lineLimit(4...10)
                }
                Section {
                    Text("Notes are stored locally and are excluded from sharing unless you explicitly include private details.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Trip notes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        library.updateNotes(record.id, notes: notes)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }
}
