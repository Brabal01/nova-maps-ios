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
            case .loading:
                ProgressView("Searching Apple Maps")
                    .frame(maxWidth: .infinity, minHeight: NovaLayout.tap, alignment: .leading)
                if !search.places.isEmpty {
                    resultRows(search.places, origin: map.routingLocation())
                }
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
                .padding(.bottom, -6)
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
                if !search.places.isEmpty {
                    resultRows(search.places, origin: map.routingLocation())
                }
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
                if place.id != places.last?.id { Divider().padding(.leading, 48) }
            }
        }
        .padding(.horizontal, 8)
        .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var suggestions: some View {
        VStack(spacing: 0) {
            ForEach(search.suggestions) { suggestion in
                row(title: Text(suggestion.title), subtitle: suggestion.subtitle, icon: "magnifyingglass") {
                    onSuggestion(suggestion)
                }
                Divider().padding(.leading, 44)
            }
            row(title: Text("Search for \(search.query)"), subtitle: nil, icon: "arrow.turn.down.left", tint: NovaPalette.accent) {
                onSubmit(search.query)
            }
        }
        .padding(.horizontal, 8)
        .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var browse: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !library.history.isEmpty {
                HStack {
                    header("Recent searches")
                    Spacer()
                    Button("Clear") { library.clearHistory() }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(NovaPalette.accent)
                }
                VStack(spacing: 0) {
                    let recentItems = Array(library.history.prefix(6))
                    ForEach(recentItems, id: \.self) { query in
                        row(title: Text(query), subtitle: nil, icon: "magnifyingglass") { onSubmit(query) }
                        if query != recentItems.last { Divider().padding(.leading, 42) }
                    }
                }
                .padding(.horizontal, 8)
                .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }

            if !library.pins.isEmpty {
                header("Saved places")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(library.pins.prefix(6)) { pin in
                            Button { onSavedPin(pin) } label: {
                                Label { pinLabel(pin) } icon: {
                                    Image(systemName: pin.role.symbol).foregroundStyle(NovaPalette.accent)
                                }
                                .font(.subheadline.weight(.medium))
                                .padding(.horizontal, 12)
                                .frame(minHeight: 38)
                                .background(NovaPalette.card, in: Capsule())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            header("Find Nearby")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 8)], spacing: 8) {
                ForEach(PlaceCategory.allCases) { category in
                    categoryButton(category)
                }
            }

            Toggle("Search in this map area", isOn: $search.inVisibleRegion)
                .font(.subheadline)
                .onChange(of: search.inVisibleRegion) { search.queryChanged(region: map.region) }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
    }

    private func categoryButton(_ category: PlaceCategory) -> some View {
        Button { onCategory(category) } label: {
            Label {
                Text(category.title).lineLimit(1)
            } icon: {
                Image(systemName: category.symbol)
                    .foregroundStyle(Color(uiColor: category.markerTint))
            }
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: NovaLayout.tap, alignment: .leading)
            .padding(.horizontal, 12)
            .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: NovaLayout.radius, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("placeCategory.\(category.id)")
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.subheadline.weight(.bold)).foregroundStyle(.primary).accessibilityAddTraits(.isHeader)
    }

    private func row(title: Text, subtitle: String?, icon: String, tint: Color = .secondary,
                     trailing: String? = nil, isResult: Bool = false,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: isResult ? 16 : 14, weight: .semibold))
                    .foregroundStyle(tint)
                    .frame(width: isResult ? 34 : 26, height: isResult ? 34 : 26)
                    .background(tint.opacity(isResult ? 0.14 : 0.08), in: Circle())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    title.font(.subheadline.weight(isResult ? .semibold : .medium))
                        .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle).font(.caption).foregroundStyle(.secondary)
                            .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                    }
                }
                Spacer(minLength: 0)
                if let trailing, !dynamicType.isAccessibilitySize {
                    Text(trailing).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                if isResult {
                    Image(systemName: "chevron.right").font(.caption2.weight(.semibold))
                        .foregroundStyle(.tertiary).accessibilityHidden(true)
                }
            }
            .padding(.vertical, 6)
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
