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
    let onRetry: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicType

    var body: some View {
        VStack(alignment: .leading, spacing: NovaLayout.spacing) {
            switch search.state {
            case .idle, .typing, .suggesting:
                if search.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    browse
                } else {
                    suggestions
                }
                Menu {
                    Toggle("Search in this map area", isOn: $search.inVisibleRegion)
                        .onChange(of: search.inVisibleRegion) { search.queryChanged(region: map.region) }
                } label: {
                    Label("Search scope", systemImage: "slider.horizontal.3")
                        .font(.subheadline.weight(.medium))
                        .novaHitTarget()
                }
            case .loading:
                ProgressView("Searching Apple Maps")
                    .frame(maxWidth: .infinity, minHeight: NovaLayout.tap, alignment: .leading)
                resultRows(search.places, origin: map.routingLocation())
            case let .results(places):
                HStack(spacing: 0) {
                    Text("Search results").font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer()
                    NovaIconButton(title: "Show results on map", icon: "arrow.up.left.and.arrow.down.right",
                                   tint: NovaPalette.accent, action: onShowResults)
                        .accessibilityIdentifier("showSearchResultsOnMap")
                }
                .padding(.bottom, -12)
                resultRows(places, origin: map.routingLocation())
            case .empty:
                NovaNotice(title: offline ? "No internet connection" : "No places found",
                           icon: offline ? "wifi.slash" : "magnifyingglass", tone: offline ? .warning : .information)
                Button("Try again", systemImage: "arrow.clockwise", action: onRetry)
                    .novaHitTarget().disabled(offline)
            case .failed:
                NovaNotice(title: offline ? "No internet connection" : "Search is temporarily unavailable",
                           icon: offline ? "wifi.slash" : "exclamationmark.triangle", tone: .warning)
                Button("Try again", systemImage: "arrow.clockwise", action: onRetry)
                    .novaHitTarget().disabled(offline)
                resultRows(search.places, origin: map.routingLocation())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func resultRows(_ places: [PlaceResult], origin: GeoPoint?) -> some View {
        VStack(spacing: 0) {
            ForEach(places) { place in
                let category = place.category
                row(title: Text(place.title), subtitle: place.shortAddress, icon: place.symbol,
                    tint: category.map { Color(uiColor: $0.markerTint) } ?? .secondary,
                    trailing: origin.map { units.format(meters: $0.distance(to: place.point), locale: locale) },
                    isResult: true) {
                    onResult(place)
                }
                .accessibilityIdentifier("searchResultRow")
                if place.id != places.last?.id { Divider().padding(.leading, 54) }
            }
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
                ForEach([PlaceCategory.restaurants, .cafes, .parking, .fuel]) { category in categoryButton(category) }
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
            Label {
                Text(category.title)
            } icon: {
                Image(systemName: category.symbol)
                    .foregroundStyle(Color(uiColor: category.markerTint))
            }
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

    private func row(title: Text, subtitle: String?, icon: String, tint: Color = .secondary,
                     trailing: String? = nil, isResult: Bool = false,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: isResult ? 18 : 15, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: isResult ? 40 : 30, height: isResult ? 40 : 30)
                    .background(tint.opacity(isResult ? 0.14 : 0.08), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    title.font(.body.weight(isResult ? .semibold : .medium))
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                            .lineLimit(dynamicType.isAccessibilitySize ? nil : 2)
                    }
                }
                Spacer(minLength: 0)
                if let trailing, !dynamicType.isAccessibilitySize {
                    Text(trailing).font(.footnote.monospacedDigit()).foregroundStyle(.secondary)
                }
                if isResult {
                    Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary).accessibilityHidden(true)
                }
            }
            .padding(.vertical, isResult ? 8 : 1)
            .frame(minHeight: isResult ? 65 : NovaLayout.tap)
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
