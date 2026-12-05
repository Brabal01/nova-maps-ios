import SwiftUI

@MainActor
struct SearchContents: View {
    @Bindable var search: SearchEngine
    let library: LocalLibrary
    let map: MapEngine
    let units: DistanceUnits
    let offline: Bool
    var clusterPlaces: [PlaceResult]? = nil
    var onClearCluster: (() -> Void)? = nil
    /// Compact map-first summary shown while the results panel is collapsed. The complete list is
    /// one deliberate expansion away instead of occupying the map by default.
    var compactResults = false
    var onExpandResults: (() -> Void)? = nil
    let onSubmit: (String) -> Void
    let onCategory: (PlaceCategory) -> Void
    let onSuggestion: (PlaceSuggestion) -> Void
    let onResult: (PlaceResult) -> Void
    let onDirections: (PlaceResult) -> Void
    let onSavedPin: (SavedPin) -> Void
    var onRecentPlace: ((RecentPlaceEntry) -> Void)? = nil
    var onHistory: ((String) -> Void)? = nil
    let onShowResults: () -> Void
    var onSearchWider: (() -> Void)? = nil
    let onRetry: () -> Void
    var googleSelected: Bool = false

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
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Searching")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                .novaGlassCard(radius: 16)
                if !search.places.isEmpty {
                    resultRows(search.places, origin: map.routingLocation())
                }
            case let .results(places):
                if compactResults, clusterPlaces == nil {
                    compactResultSummary(places)
                } else if let cluster = clusterPlaces, !cluster.isEmpty {
                    HStack(spacing: 8) {
                        Text("Places at this location")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        if let onClearCluster {
                            Button("Show all", action: onClearCluster)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.accent)
                        }
                    }
                    resultRows(cluster, origin: map.routingLocation())
                } else {
                    HStack(spacing: 8) {
                        Text("Search results")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                            .textCase(.uppercase)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        Button(action: onShowResults) {
                            Label("Show on map", systemImage: "arrow.up.left.and.arrow.down.right")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.accent)
                                .padding(.horizontal, 11)
                                .frame(minHeight: 44)
                                .background(NovaPalette.accent.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Show results on map")
                        .accessibilityIdentifier("showSearchResultsOnMap")
                    }
                    if googleSelected {
                        googleProviderStatus
                    }
                    if let partition = search.partition, partition.hasDistantOutliers {
                        let local = partition.inAreaResults + partition.nearbyResults
                        if !local.isEmpty {
                            Text("In this area")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                            resultRows(local, origin: map.routingLocation())
                        }
                        if !partition.distantResults.isEmpty {
                            Text("Further away")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.secondary)
                                .accessibilityAddTraits(.isHeader)
                            resultRows(partition.distantResults, origin: map.routingLocation())
                        }
                    } else {
                        resultRows(places, origin: map.routingLocation())
                    }
                }
            case .empty:
                VStack(alignment: .leading, spacing: 10) {
                    NovaNotice(title: offline ? "No internet connection" : "No places found in this area",
                               icon: offline ? "wifi.slash" : "magnifyingglass", tone: offline ? .warning : .information)
                        .accessibilityIdentifier("searchEmpty")
                    if googleSelected {
                        googleProviderStatus
                    }
                    HStack(spacing: 10) {
                        if let onSearchWider {
                            Button(action: onSearchWider) {
                                Label("Search wider area", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 40)
                                    .background(NovaPalette.accent.opacity(0.14), in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(NovaPalette.accent)
                            .disabled(offline)
                        }
                        Button(action: onRetry) {
                            Label("Try again", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 14)
                                .frame(minHeight: 40)
                                .background(NovaPalette.inset, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.primary)
                        .disabled(offline)
                    }
                }
            case .failed:
                VStack(alignment: .leading, spacing: 10) {
                    NovaNotice(title: offline ? "No internet connection" : "Search is temporarily unavailable",
                               icon: offline ? "wifi.slash" : "exclamationmark.triangle", tone: .warning)
                        .accessibilityIdentifier("searchFailed")
                    Button(action: onRetry) {
                        Label("Try again", systemImage: "arrow.clockwise")
                            .font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 16)
                            .frame(minHeight: 40)
                            .background(NovaPalette.accent.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(NovaPalette.accent)
                    .disabled(offline)
                    if !search.places.isEmpty {
                        resultRows(search.places, origin: map.routingLocation())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func compactResultSummary(_ places: [PlaceResult]) -> some View {
        let first = places.first
        return HStack(spacing: 12) {
            Button {
                if let first { onResult(first) }
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: first?.symbol ?? "mappin.and.ellipse")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(
                            (first?.category.map { Color(uiColor: $0.markerTint) } ?? NovaPalette.accent).gradient,
                            in: Circle()
                        )
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(places.count == 1
                             ? String(localized: "1 result")
                             : String(localized: "\(places.count) results"))
                            .font(.caption.weight(.bold))
                            .foregroundStyle(.secondary)
                        Text(first?.title ?? String(localized: "Search results"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("compactSearchResult")

            if let onExpandResults {
                Button(action: onExpandResults) {
                    Text("All results")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(NovaPalette.accent)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(NovaPalette.accent.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("expandSearchResults")
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(minHeight: 56)
        .novaGlassCard(radius: 18)
    }

    private func resultRows(_ places: [PlaceResult], origin: GeoPoint?) -> some View {
        VStack(spacing: 0) {
            ForEach(places) { place in
                let category = place.category
                let tint = category.map { Color(uiColor: $0.markerTint) } ?? NovaPalette.accent
                HStack(spacing: 4) {
                    row(title: Text(place.title), subtitle: place.shortAddress, icon: place.symbol,
                        tint: tint,
                        trailing: origin.map { units.format(meters: $0.distance(to: place.point), locale: locale) },
                        isResult: true) {
                        onResult(place)
                    }
                    .accessibilityIdentifier("searchResultRow")
                    Button {
                        onDirections(place)
                    } label: {
                        Image(systemName: "arrow.triangle.turn.up.right.diamond")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(NovaPalette.accent)
                            .novaHitTarget()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Directions to \(place.title)")
                    .accessibilityIdentifier("searchResultDirections")
                }
                if place.id != places.last?.id {
                    Divider().padding(.leading, 56)
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .novaGlassCard(radius: 20)
    }

    @ViewBuilder
    private var googleProviderStatus: some View {
        let store = GooglePlacesStatusStore.shared
        let descriptor = googleStatusDescriptor(store.state)
        HStack(spacing: 7) {
            Image(systemName: descriptor.icon)
                .font(.caption2.weight(.bold))
                .foregroundStyle(descriptor.tint)
            Text(descriptor.text)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(NovaPalette.inset, in: Capsule())
        .accessibilityIdentifier("googleProviderStatus")
    }

    private func googleStatusDescriptor(_ state: GooglePlacesStatusStore.State)
        -> (text: LocalizedStringKey, icon: String, tint: Color) {
        switch state {
        case .active:
            return ("Results from Google Places", "checkmark.seal.fill", NovaPalette.positive)
        case .connecting, .selected:
            return ("Google Places is connecting", "antenna.radiowaves.left.and.right", NovaPalette.accent)
        case .empty:
            return ("Google Places returned no results", "magnifyingglass", Color.orange)
        case .fallback:
            return ("Apple + Photon fallback is active", "arrow.triangle.swap", Color.orange)
        case .restricted:
            return ("Google Places is restricted here", "lock.fill", Color.orange)
        case .unsupported:
            return ("Google response is not supported", "questionmark.circle", Color.orange)
        case .unavailable:
            return ("Google Places is temporarily unavailable", "wifi.exclamationmark", Color.orange)
        case .idle:
            return ("Google Places", "globe", Color.secondary)
        }
    }

    private var suggestions: some View {
        VStack(spacing: 0) {
            ForEach(search.suggestions) { suggestion in
                row(title: Text(suggestion.title), subtitle: suggestion.subtitle, icon: "magnifyingglass", tint: .secondary) {
                    onSuggestion(suggestion)
                }
                Divider().padding(.leading, 48)
            }
            row(title: Text("Search for \(search.query)"), subtitle: nil, icon: "arrow.turn.down.left", tint: NovaPalette.accent) {
                onSubmit(search.query)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
        .novaGlassCard(radius: 20)
    }

    private var browse: some View {
        VStack(alignment: .leading, spacing: 14) {
            let quickShortcuts = library.pins.filter { $0.role == .home || $0.role == .work }
            if !quickShortcuts.isEmpty {
                HStack(spacing: 8) {
                    ForEach(quickShortcuts) { pin in
                        Button { onSavedPin(pin) } label: {
                            HStack(spacing: 7) {
                                Image(systemName: pin.role.symbol)
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 26, height: 26)
                                    .background(pinRoleTint(pin.role).gradient, in: Circle())
                                savedPinTitle(pin)
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .novaGlassCard(radius: 16)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !library.recentPlaces.isEmpty, let onRecentPlace {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        header("Recent places")
                        Spacer()
                        Button("Clear") { library.clearRecentPlaces() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.accent)
                    }
                    VStack(spacing: 0) {
                        let places = Array(library.recentPlaces.prefix(5))
                        ForEach(places) { entry in
                            HStack(spacing: 6) {
                                row(title: Text(entry.title), subtitle: entry.subtitle, icon: "mappin.and.ellipse", tint: NovaPalette.accent) {
                                    onRecentPlace(entry)
                                }
                                Button {
                                    library.removeRecentPlace(id: entry.id)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.tertiary)
                                        .novaHitTarget()
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove")
                            }
                            if entry.id != places.last?.id {
                                Divider().padding(.leading, 46)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .novaGlassCard(radius: 20)
                }
            }

            if !library.history.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        header("Recent searches")
                        Spacer()
                        Button("Clear") { library.clearHistory() }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.accent)
                    }
                    VStack(spacing: 0) {
                        let recentItems = Array(library.history.prefix(6))
                        ForEach(recentItems, id: \.self) { query in
                            HStack(spacing: 6) {
                                row(title: Text(query), subtitle: nil, icon: "clock.arrow.circlepath", tint: .secondary) {
                                    (onHistory ?? onSubmit)(query)
                                }
                                Button {
                                    library.removeHistoryItem(query)
                                } label: {
                                    Image(systemName: "xmark")
                                        .font(.caption2.weight(.bold))
                                        .foregroundStyle(.tertiary)
                                        .novaHitTarget()
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Remove")
                            }
                            if query != recentItems.last {
                                Divider().padding(.leading, 46)
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .novaGlassCard(radius: 20)
                }
            }

            if !library.pins.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    header("Saved places")
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(library.pins.prefix(8)) { pin in
                                Button { onSavedPin(pin) } label: {
                                    HStack(spacing: 7) {
                                        Image(systemName: pin.role.symbol)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 24, height: 24)
                                            .background(pinRoleTint(pin.role).gradient, in: Circle())
                                        savedPinTitle(pin)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                    .padding(.leading, 7)
                                    .padding(.trailing, 13)
                                    .frame(minHeight: 38)
                                    .novaGlassCard(radius: 999)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                header("Find Nearby")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 148), spacing: 10)], spacing: 10) {
                    ForEach(PlaceCategory.allCases) { category in
                        categoryButton(category)
                    }
                }
            }

            Toggle("Search in this map area", isOn: $search.inVisibleRegion)
                .font(.subheadline.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .novaGlassCard(radius: 16)
        }
    }

    private func categoryButton(_ category: PlaceCategory) -> some View {
        let tint = Color(uiColor: category.markerTint)
        return Button { onCategory(category) } label: {
            HStack(spacing: 10) {
                Image(systemName: category.symbol)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(tint.gradient, in: Circle())
                Text(category.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 50, alignment: .leading)
            .novaGlassCard(radius: 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("placeCategory.\(category.id)")
    }

    private func header(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.secondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(title: Text, subtitle: String?, icon: String, tint: Color = .secondary,
                     trailing: String? = nil, isResult: Bool = false,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if isResult {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .background(tint.gradient, in: Circle())
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: icon)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(tint)
                        .frame(width: 28, height: 28)
                        .background(tint.opacity(0.12), in: Circle())
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    title.font(.subheadline.weight(isResult ? .semibold : .medium))
                        .foregroundStyle(.primary)
                        .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                    }
                }
                Spacer(minLength: 0)
                if let trailing, !dynamicType.isAccessibilitySize {
                    Text(trailing)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(NovaPalette.inset, in: Capsule())
                }
                if isResult {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 8)
            .frame(minHeight: NovaLayout.tap)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}

func pinRoleTint(_ role: SavedPinRole) -> Color {
    switch role {
    case .home: NovaPalette.accent
    case .work: NovaPalette.accentSecondary
    case .favorite: .orange
    }
}

func savedPinTitle(_ pin: SavedPin) -> Text {
    pin.name.isEmpty ? Text(pin.role.title) : Text(pin.name)
}
