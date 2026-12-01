import SwiftUI

@MainActor
struct SearchContents: View {
    @Bindable var search: SearchEngine
    let library: LocalLibrary
    let map: MapEngine
    let units: DistanceUnits
    let offline: Bool
    let onSubmit: (String) -> Void
    let onCategory: (PlaceCategory) -> Void
    let onSuggestion: (PlaceSuggestion) -> Void
    let onResult: (PlaceResult) -> Void
    let onSavedPin: (SavedPin) -> Void
    let onShowResults: () -> Void
    let onSearchArea: () -> Void
    let onRetry: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        VStack(alignment: .leading, spacing: NovaLayout.spacing) {
            switch search.state {
            case .idle:
                if search.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    browse
                } else {
                    suggestions
                }
                Toggle("Search in this map area", isOn: $search.inVisibleRegion)
                    .font(.subheadline)
                    .frame(minHeight: NovaLayout.tap)
                    .onChange(of: search.inVisibleRegion) { search.queryChanged(region: map.region) }
            case .loading:
                ProgressView("Searching Apple Maps")
                    .frame(maxWidth: .infinity, minHeight: NovaLayout.tap, alignment: .leading)
            case let .results(places):
                header("Search results")
                ViewThatFits(in: .horizontal) {
                    HStack { mapActions }
                    VStack(alignment: .leading) { mapActions }
                }
                if let origin = map.routingLocation() {
                    resultRows(places, origin: origin)
                } else {
                    resultRows(places, origin: nil)
                }
            case .empty:
                NovaNotice(title: offline ? "No internet connection" : "No places found",
                           icon: offline ? "wifi.slash" : "magnifyingglass", tone: offline ? .warning : .information)
                Button("Search this area", systemImage: "viewfinder", action: onSearchArea)
                    .novaHitTarget().disabled(offline)
            case .failed:
                NovaNotice(title: offline ? "No internet connection" : "Search is temporarily unavailable",
                           icon: offline ? "wifi.slash" : "exclamationmark.triangle", tone: .warning)
                Button("Try again", systemImage: "arrow.clockwise", action: onRetry)
                    .novaHitTarget().disabled(offline)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("placeSearchContents")
    }

    @ViewBuilder
    private var mapActions: some View {
        Button("Show results on map", systemImage: "map", action: onShowResults)
            .novaHitTarget()
            .accessibilityIdentifier("showSearchResultsOnMap")
        Button("Search this area", systemImage: "viewfinder", action: onSearchArea)
            .novaHitTarget().disabled(offline)
    }

    private func resultRows(_ places: [PlaceResult], origin: GeoPoint?) -> some View {
        ForEach(places) { place in
            row(title: Text(place.title), subtitle: place.subtitle, icon: place.symbol,
                trailing: origin.map { units.format(meters: $0.distance(to: place.point), locale: locale) }) {
                onResult(place)
            }
            .accessibilityIdentifier("searchResultRow")
            Divider().padding(.leading, 40)
        }
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(search.suggestions) { suggestion in
                row(title: Text(suggestion.title), subtitle: suggestion.subtitle, icon: "magnifyingglass") {
                    onSuggestion(suggestion)
                }
            }
            row(title: Text("Search for \(search.query)"), subtitle: nil, icon: "arrow.turn.down.left") {
                onSubmit(search.query)
            }
        }
    }

    private var browse: some View {
        VStack(alignment: .leading, spacing: NovaLayout.spacing) {
            if !library.history.isEmpty {
                header("Recent searches")
                ForEach(library.history, id: \.self) { query in
                    row(title: Text(query), subtitle: nil, icon: "clock") { onSubmit(query) }
                }
            }

            if !library.pins.isEmpty {
                header("Saved places")
                ForEach(library.pins) { pin in
                    row(title: pinLabel(pin), subtitle: nil, icon: pin.role.symbol) { onSavedPin(pin) }
                }
            }

            header("Explore nearby")
            let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: dynamicType.isAccessibilitySize ? 1 : 2)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 8) {
                ForEach([PlaceCategory.restaurants, .fuel, .parking, .shops]) { category in categoryButton(category) }
            }
            Menu {
                ForEach(PlaceCategory.allCases) { category in
                    Button { onCategory(category) } label: { Label(category.title, systemImage: category.symbol) }
                }
            } label: {
                Label("All categories", systemImage: "square.grid.2x2").novaHitTarget()
            }
        }
    }

    private func categoryButton(_ category: PlaceCategory) -> some View {
        Button {
            onCategory(category)
        } label: {
            Label(category.title, systemImage: category.symbol)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: NovaLayout.tap, alignment: .leading)
                .padding(.horizontal, 12)
                .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: NovaLayout.radius))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("placeCategory.\(category.id)")
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.headline).accessibilityAddTraits(.isHeader)
    }

    private func row(title: Text, subtitle: String?, icon: String, trailing: String? = nil,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(NovaPalette.accent)
                    .frame(width: 30, height: 34)
                    .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    title.font(.body.weight(.medium))
                    if let subtitle, !subtitle.isEmpty { Text(subtitle).font(.footnote).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
                if let trailing, !dynamicType.isAccessibilitySize {
                    Text(trailing).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            .frame(minHeight: NovaLayout.tap)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

struct SavedPlacesSheet: View {
    let library: LocalLibrary
    let onSelect: (SavedPin) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if library.pins.isEmpty {
                    ContentUnavailableView("No saved places", systemImage: "bookmark")
                } else {
                    List(library.pins) { pin in
                        Button { onSelect(pin) } label: {
                            Label { pinLabel(pin) } icon: { Image(systemName: pin.role.symbol) }
                                .novaHitTarget()
                        }
                        .swipeActions {
                            Button("Remove saved place", systemImage: "trash", role: .destructive) {
                                library.remove(pin)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Saved places")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

private func pinLabel(_ pin: SavedPin) -> Text {
    pin.name.isEmpty ? Text(pin.role.title) : Text(pin.name)
}
