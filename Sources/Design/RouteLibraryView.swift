import SwiftUI

@MainActor
struct RouteLibraryView: View {
    private enum LibrarySheet: Identifiable {
        case notes(RouteRecord)
        case share(RouteRecord)

        var id: String {
            switch self {
            case let .notes(record): "notes-\(record.id)"
            case let .share(record): "share-\(record.id)"
            }
        }
    }

    let flow: RouteFlow
    @State private var editedRecord: RouteRecord?
    @State private var showingRename = false
    @State private var name = ""
    @State private var clearing = false
    @State private var activeSheet: LibrarySheet?
    @Environment(\.locale) private var locale

    var body: some View {
        @Bindable var library = flow.session.library
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Saved routes")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                if library.saved.isEmpty {
                    Text("No saved itineraries")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .novaGlassCard(radius: 16)
                } else {
                    VStack(spacing: 0) {
                        ForEach(library.saved) { record in
                            row(record, saved: true)
                            if record.id != library.saved.last?.id {
                                Divider().padding(.leading, 48)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .novaGlassCard(radius: 18)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Recent routes")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                Toggle("Keep route history", isOn: $library.historyEnabled)
                    .font(.subheadline.weight(.medium))
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    .novaGlassCard(radius: 16)

                if library.recent.isEmpty {
                    Text("No recent routes")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 4)
                } else {
                    VStack(spacing: 0) {
                        ForEach(library.recent) { record in
                            row(record, saved: false)
                            if record.id != library.recent.last?.id {
                                Divider().padding(.leading, 48)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .novaGlassCard(radius: 18)

                    Button("Clear route history", role: .destructive) { clearing = true }
                        .font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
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
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case let .notes(record):
                RouteNotesEditorView(record: record, library: library)
            case let .share(record):
                RouteSharePreviewView(record: record)
            }
        }
    }

    private func row(_ record: RouteRecord, saved: Bool) -> some View {
        HStack(spacing: 6) {
            if saved {
                Button {
                    NovaHaptics.selection()
                    flow.session.library.setFavorite(record.id, !record.favorite)
                } label: {
                    Image(systemName: record.favorite ? "star.fill" : "star")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(record.favorite ? Color.yellow : Color.secondary)
                        .frame(width: 34, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(record.favorite ? "Remove favorite" : "Mark favorite")
                .accessibilityIdentifier("routeFavorite")
            }

            Button {
                flow.openRecord(record)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: record.itinerary.mode.symbol)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 30, height: 30)
                        .background(NovaPalette.accentGradient, in: Circle())
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            if !record.name.isEmpty {
                                Text(record.name).font(.subheadline.weight(.bold)).foregroundStyle(.primary)
                            }
                            if record.notes?.isEmpty == false {
                                Image(systemName: "note.text")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .accessibilityLabel("Has notes")
                            }
                        }
                        Text("\(waypointTitle(record.itinerary.waypoints.first)) → \(waypointTitle(record.itinerary.waypoints.last))")
                            .font(.subheadline.weight(record.name.isEmpty ? .semibold : .regular))
                            .foregroundStyle(record.name.isEmpty ? Color.primary : Color.secondary)
                            .lineLimit(1)
                        Text("\(record.itinerary.mode.title) · \(RouteText.date(record.lastUsedAt, locale: locale))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                if saved {
                    Button(record.favorite
                           ? LocalizedStringKey("Remove favorite")
                           : LocalizedStringKey("Mark favorite"),
                           systemImage: record.favorite ? "star.slash" : "star") {
                        flow.session.library.setFavorite(record.id, !record.favorite)
                    }
                    Button("Rename itinerary", systemImage: "pencil") {
                        name = record.name
                        editedRecord = record
                        showingRename = true
                    }
                    Button("Duplicate itinerary", systemImage: "plus.square.on.square") {
                        flow.session.library.duplicate(record.id)
                    }
                    Button("Trip notes", systemImage: "note.text") {
                        activeSheet = .notes(record)
                    }
                }
                Button("Share itinerary", systemImage: "square.and.arrow.up") {
                    activeSheet = .share(record)
                }
                Button("Delete itinerary", systemImage: "trash", role: .destructive) {
                    if saved { flow.session.library.removeSaved(record.id) }
                    else { flow.session.library.removeRecent(record.id) }
                }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .foregroundStyle(.secondary)
                    .frame(width: 40, height: 44)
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
            Text(place.place.title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
            if let subtitle = place.place.subtitle, !subtitle.isEmpty {
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
            }
            Text("\(units.navigationDistance(meters: place.proximity.distance, locale: locale)) from route")
                .font(.subheadline.weight(.medium))
                .foregroundStyle(NovaPalette.accent)
            if let phone = place.place.item.phoneNumber, !phone.isEmpty {
                Label(phone, systemImage: "phone").font(.subheadline)
            }
            if let url = place.place.item.url, ["http", "https"].contains(url.scheme?.lowercased() ?? "") {
                Link(destination: url) { Label("Website", systemImage: "safari").frame(minHeight: 44) }
            }
            Button(action: add) {
                Label("Add as stop", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(NovaPalette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .disabled(!canAdd)
            if !canAdd { Text("Remove a stop to add another.").font(.footnote).foregroundStyle(.secondary) }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 20)
    }
}
