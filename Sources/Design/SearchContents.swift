import SwiftUI

@MainActor
struct SearchContents: View {
    @Bindable var search: SearchEngine
    let library: LocalLibrary
    let map: MapEngine
    let onSubmit: (String) -> Void
    let onCategory: (PlaceCategory) -> Void
    let onSuggestion: (PlaceSuggestion) -> Void
    let onResult: (PlaceResult) -> Void
    let onSavedPin: (SavedPin) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            if map.measurementOrigin != nil {
                HStack {
                    Label("Choose a second point", systemImage: "ruler")
                    Spacer()
                    Button("End measurement") { map.measurementOrigin = nil }
                }
                .font(.subheadline)
            }

            Toggle("Search in this map area", isOn: $search.inVisibleRegion)
                .font(.subheadline)
                .frame(minHeight: 44)
                .onChange(of: search.inVisibleRegion) {
                    if case .idle = search.state {
                        search.queryChanged(region: map.region)
                    }
                }

            switch search.state {
            case .idle:
                if search.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    browse
                } else {
                    suggestions
                }
            case .loading:
                ProgressView("Searching Apple Maps").frame(maxWidth: .infinity, alignment: .leading)
            case let .results(places):
                header("Search results")
                ForEach(places) { place in
                    row(title: Text(place.title), subtitle: place.subtitle, icon: "mappin.circle") { onResult(place) }
                }
            case .empty:
                Label("No places found", systemImage: "magnifyingglass")
            case .failed:
                Label("Search is temporarily unavailable", systemImage: "exclamationmark.triangle")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var suggestions: some View {
        VStack(alignment: .leading, spacing: 5) {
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
        VStack(alignment: .leading, spacing: 12) {
            header("Explore nearby")
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    ForEach(PlaceCategory.allCases.prefix(4)) { category in categoryButton(category) }
                }
                VStack(alignment: .leading) {
                    ForEach(PlaceCategory.allCases.prefix(4)) { category in categoryButton(category) }
                }
            }
            Menu {
                ForEach(PlaceCategory.allCases) { category in
                    Button { onCategory(category) } label: { Label(category.title, systemImage: category.symbol) }
                }
            } label: {
                Label("All categories", systemImage: "square.grid.2x2")
                    .frame(minHeight: 44)
            }

            if !library.pins.isEmpty {
                header("Saved places")
                ForEach(library.pins) { pin in
                    row(title: pin.name.isEmpty ? Text(pin.role.title) : Text(pin.name), subtitle: nil, icon: pin.role.symbol) {
                        onSavedPin(pin)
                    }
                    .contextMenu {
                        Button("Remove saved place", systemImage: "trash", role: .destructive) { library.remove(pin) }
                    }
                    .accessibilityAction(named: Text("Remove saved place")) { library.remove(pin) }
                }
            }

            if !library.history.isEmpty {
                header("Recent searches")
                ForEach(library.history, id: \.self) { query in
                    row(title: Text(query), subtitle: nil, icon: "clock") { onSubmit(query) }
                }
            }
        }
    }

    private func categoryButton(_ category: PlaceCategory) -> some View {
        Button {
            onCategory(category)
        } label: {
            Label(category.title, systemImage: category.symbol)
                .font(.subheadline.weight(.semibold))
                .fixedSize(horizontal: true, vertical: false)
                .padding(.horizontal, 10)
                .frame(minHeight: 44)
                .background(NovaPalette.accent.opacity(0.10), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.headline).accessibilityAddTraits(.isHeader)
    }

    private func row(title: Text, subtitle: String?, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .foregroundStyle(NovaPalette.accent)
                    .frame(width: 27)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    title.font(.body.weight(.medium))
                    if let subtitle, !subtitle.isEmpty { Text(subtitle).font(.footnote).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
