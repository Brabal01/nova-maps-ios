import SwiftUI

/// Unified Library experience (Phase I / Section 4) consolidating Places, Routes, and History
/// over the existing `LocalLibrary`, `RouteLibrary`, and `FavoriteTransitStopStore` storage keys.
@MainActor
struct LibraryExperience: View {
    enum SectionTab: String, CaseIterable, Identifiable {
        case places, routes, history
        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .places: "Places"
            case .routes: "Routes"
            case .history: "History"
            }
        }
    }

    let library: LocalLibrary
    let routeLibrary: RouteLibrary
    let transitFavorites: FavoriteTransitStopStore
    let onSelectPin: (SavedPin) -> Void
    let onNavigatePin: (SavedPin) -> Void
    let onSelectRecentPlace: (RecentPlaceEntry) -> Void
    let onSelectHistoryQuery: (String) -> Void
    let onSelectTransitStop: (TransitStopSummary) -> Void
    let onOpenRouteRecord: (RouteRecord) -> Void
    var onSelectTab: ((NovaAppTab) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var tab: SectionTab = .places

    var body: some View {
        VStack(spacing: 0) {
            Picker("Library", selection: $tab) {
                ForEach(SectionTab.allCases) { item in
                    Text(item.title).tag(item)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, NovaLayout.gutter)
            .padding(.vertical, 10)
            .background(NovaPalette.cardSolid)
            .accessibilityIdentifier("librarySectionPicker")

            switch tab {
            case .places:
                SavedPlacesSheet(
                    library: library,
                    onSelect: onSelectPin,
                    onNavigate: onNavigatePin
                )
            case .routes:
                routesTab
            case .history:
                historyTab
            }

            if let onSelectTab {
                NovaBottomTabBar(activeTab: .saved, onSelect: onSelectTab)
            }
        }
        .background(NovaPalette.canvas)
    }

    private var routesTab: some View {
        NavigationStack {
            List {
                if routeLibrary.saved.isEmpty && routeLibrary.recent.isEmpty {
                    ContentUnavailableView("No saved routes yet", systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                } else {
                    if !routeLibrary.saved.isEmpty {
                        Section("Saved routes") {
                            ForEach(routeLibrary.saved) { record in
                                Button {
                                    onOpenRouteRecord(record)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(record.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(NovaPalette.textPrimary)
                                        Text(record.itinerary.mode.title)
                                            .font(.caption)
                                            .foregroundStyle(NovaPalette.textSecondary)
                                    }
                                    .frame(minHeight: NovaLayout.tap, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    if !routeLibrary.recent.isEmpty {
                        Section("Recent routes") {
                            ForEach(routeLibrary.recent) { record in
                                Button {
                                    onOpenRouteRecord(record)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(record.name)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(NovaPalette.textPrimary)
                                        Text(record.itinerary.mode.title)
                                            .font(.caption)
                                            .foregroundStyle(NovaPalette.textSecondary)
                                    }
                                    .frame(minHeight: NovaLayout.tap, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(NovaPalette.canvas)
            .navigationTitle("Routes")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private var historyTab: some View {
        NavigationStack {
            List {
                if !transitFavorites.stops.isEmpty {
                    Section("Favorite transit stops") {
                        ForEach(transitFavorites.stops) { stop in
                            Button {
                                onSelectTransitStop(stop)
                            } label: {
                                Label(stop.name, systemImage: "tram.fill")
                                    .foregroundStyle(NovaPalette.textPrimary)
                                    .frame(minHeight: NovaLayout.tap, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if !library.recentPlaces.isEmpty {
                    Section("Recent places") {
                        ForEach(library.recentPlaces) { entry in
                            Button {
                                onSelectRecentPlace(entry)
                            } label: {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(NovaPalette.textPrimary)
                                    if let subtitle = entry.subtitle, !subtitle.isEmpty {
                                        Text(subtitle)
                                            .font(.caption)
                                            .foregroundStyle(NovaPalette.textSecondary)
                                    }
                                }
                                .frame(minHeight: NovaLayout.tap, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if !library.history.isEmpty {
                    Section("Recent searches") {
                        ForEach(library.history, id: \.self) { query in
                            Button {
                                onSelectHistoryQuery(query)
                            } label: {
                                Label(query, systemImage: "clock.arrow.circlepath")
                                    .foregroundStyle(NovaPalette.textPrimary)
                                    .frame(minHeight: NovaLayout.tap, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                if transitFavorites.stops.isEmpty && library.recentPlaces.isEmpty && library.history.isEmpty {
                    ContentUnavailableView("No history yet", systemImage: "clock.arrow.circlepath")
                }
            }
            .scrollContentBackground(.hidden)
            .background(NovaPalette.canvas)
            .navigationTitle("History")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}
