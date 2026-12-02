import SwiftUI

@MainActor
struct RouteLibraryView: View {
    let flow: RouteFlow
    @State private var editedRecord: RouteRecord?
    @State private var showingRename = false
    @State private var name = ""
    @State private var clearing = false
    @Environment(\.locale) private var locale

    var body: some View {
        @Bindable var library = flow.session.library
        VStack(alignment: .leading, spacing: 10) {
            Text("Saved routes").font(.headline).accessibilityAddTraits(.isHeader)
            if library.saved.isEmpty {
                Text("No saved itineraries").font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(library.saved) { record in
                row(record, saved: true)
            }
            Divider()
            Text("Recent routes").font(.headline).accessibilityAddTraits(.isHeader)
            Toggle("Keep route history", isOn: $library.historyEnabled)
                .frame(minHeight: 44)
            if library.recent.isEmpty {
                Text("No recent routes").font(.footnote).foregroundStyle(.secondary)
            }
            ForEach(library.recent) { record in
                row(record, saved: false)
            }
            if !library.recent.isEmpty {
                Button("Clear route history", role: .destructive) { clearing = true }
                    .frame(minHeight: 44)
            }
        }
        .alert("Rename itinerary", isPresented: $showingRename) {
            TextField("Route name", text: $name)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                if let editedRecord { library.rename(editedRecord.id, to: name) }
            }
            .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .confirmationDialog("Clear route history?", isPresented: $clearing) {
            Button("Clear route history", role: .destructive) { library.clearHistory() }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func row(_ record: RouteRecord, saved: Bool) -> some View {
        HStack {
            Button {
                flow.openRecord(record)
            } label: {
                VStack(alignment: .leading, spacing: 4) {
                    if !record.name.isEmpty { Text(record.name).font(.headline) }
                    Text("\(waypointTitle(record.itinerary.waypoints.first)) → \(waypointTitle(record.itinerary.waypoints.last))")
                        .font(.subheadline)
                    Text("\(record.itinerary.mode.title) · \(RouteText.date(record.lastUsedAt, locale: locale))")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu {
                if saved {
                    Button("Rename itinerary", systemImage: "pencil") {
                        name = record.name
                        editedRecord = record
                        showingRename = true
                    }
                }
                Button("Delete itinerary", systemImage: "trash", role: .destructive) {
                    if saved { flow.session.library.removeSaved(record.id) }
                    else { flow.session.library.removeRecent(record.id) }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Manage itinerary")
        }
    }

    private func waypointTitle(_ waypoint: RouteItinerary.Waypoint?) -> String {
        guard let waypoint else { return "—" }
        if let name = waypoint.customName, !name.isEmpty { return name }
        switch waypoint.reference {
        case .currentLocation: return String(localized: "Current location")
        case let .coordinate(point): return point.displayText(locale: locale)
        case .applePlace: return String(localized: "Saved Apple Maps place")
        }
    }
}

struct RouteNearbyDetail: View {
    let place: AlongRoutePlace
    let units: DistanceUnits
    let canAdd: Bool
    let add: () -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(place.place.title).font(.title2.bold()).accessibilityAddTraits(.isHeader)
            if let subtitle = place.place.subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Text("\(units.navigationDistance(meters: place.proximity.distance, locale: locale)) from route")
                .font(.subheadline)
            if let phone = place.place.item.phoneNumber, !phone.isEmpty {
                Label(phone, systemImage: "phone")
            }
            if let url = place.place.item.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                Link(destination: url) { Label("Website", systemImage: "safari").frame(minHeight: 44) }
            }
            Button("Add as stop", systemImage: "plus.circle", action: add)
                .buttonStyle(.borderedProminent)
                .disabled(!canAdd)
            if !canAdd { Text("Remove a stop to add another.").font(.footnote) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
