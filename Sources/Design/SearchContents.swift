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
    var onDirectionsToSavedPin: ((SavedPin) -> Void)? = nil
    var onRecentPlace: ((RecentPlaceEntry) -> Void)? = nil
    var onHistory: ((String) -> Void)? = nil
    let onShowResults: () -> Void
    var onSearchWider: (() -> Void)? = nil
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
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Searching for places…")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                .novaGlassCard(radius: 16)
                if !search.places.isEmpty {
                    header("Previous results")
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
                    NovaNotice(title: offline ? "You’re offline" : "No places found in this area",
                               icon: offline ? "wifi.slash" : "magnifyingglass", tone: offline ? .warning : .information)
                        .accessibilityIdentifier("searchEmpty")
                    if offline {
                        Text("Saved places and history are still available.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 10) {
                        if let onSearchWider {
                            Button(action: onSearchWider) {
                                Label("Search a wider area", systemImage: "arrow.up.left.and.arrow.down.right")
                                    .font(.subheadline.weight(.semibold))
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 44)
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
                                .frame(minHeight: 44)
                                .background(NovaPalette.inset, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.primary)
                        .disabled(offline)
                    }
                }
            case .failed:
                VStack(alignment: .leading, spacing: 10) {
                    let isCategoriesDisabled = search.failureReason == .categoriesDisabled
                    let isOfflineFailure = !isCategoriesDisabled && (offline || search.failureReason == .offline)
                    let isThrottledFailure = !isCategoriesDisabled && !isOfflineFailure && search.failureReason == .throttled
                    NovaNotice(
                        title: isCategoriesDisabled
                            ? "Category search is off"
                            : isOfflineFailure
                            ? "You’re offline"
                            : isThrottledFailure
                            ? "Search is temporarily limited"
                            : "Search is unavailable right now",
                        icon: isCategoriesDisabled
                            ? "eye.slash"
                            : isOfflineFailure ? "wifi.slash" : isThrottledFailure ? "hourglass" : "exclamationmark.triangle",
                        tone: .warning
                    )
                        .accessibilityIdentifier("searchFailed")
                    if isCategoriesDisabled {
                        Text("Enable a category data provider in Settings to search nearby categories.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else if isOfflineFailure {
                        Text("Saved places and history are still available.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else if isThrottledFailure {
                        Text("Try again in a moment.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    if !isCategoriesDisabled {
                        Button(action: onRetry) {
                            Label("Try again", systemImage: "arrow.clockwise")
                                .font(.subheadline.weight(.semibold))
                                .padding(.horizontal, 16)
                                .frame(minHeight: 44)
                                .background(NovaPalette.accent.opacity(0.14), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(NovaPalette.accent)
                        .disabled(offline)
                    }
                    if !search.places.isEmpty {
                        header("Previous results")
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
                    Text("Show list")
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
                    let straightDistance = origin.map { units.format(meters: $0.distance(to: place.point), locale: locale) }
                    row(title: Text(place.title), subtitle: place.shortAddress, icon: place.symbol,
                        tint: tint,
                        trailing: straightDistance,
                        trailingAccessibilityPrefix: String(localized: "Straight-line distance"),
                        isResult: true) {
                        onResult(place)
                    }
                    .accessibilityIdentifier("searchResultRow")
                    Button {
                        onDirections(place)
                    } label: {
                        Image(systemName: "arrow.turn.up.right")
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
    private var suggestions: some View {
        if let point = GeoPoint.parse(search.query) {
            row(title: Text("Open coordinates on map"), subtitle: point.displayText(locale: locale),
                icon: "location.viewfinder", tint: NovaPalette.accent) { onSubmit(search.query) }
                .padding(.horizontal, 12)
                .novaGlassCard(radius: 20)
        } else {
            let query = LocalSearchQuery(search.query)
            let pins = Array(library.pins.lazy.filter { query.matches($0) }.prefix(4))
            let recents = Array(library.recentPlaces.lazy.filter { entry in
                query.matches(entry.title, entry.subtitle) && !pins.contains { $0.resolvedCoordinate == entry.point }
            }.prefix(3))
            if !pins.isEmpty || (!recents.isEmpty && onRecentPlace != nil) {
                VStack(alignment: .leading, spacing: 6) {
                    header("Saved and recent matches")
                    VStack(spacing: 0) {
                        ForEach(pins) { pin in
                            row(title: savedPinTitle(pin), subtitle: nil, icon: pin.role.symbol,
                                tint: pinRoleTint(pin.role)) { onSavedPin(pin) }
                                .accessibilityIdentifier("searchSavedMatch")
                        }
                        if let onRecentPlace {
                            ForEach(recents) { entry in
                                row(title: Text(entry.title), subtitle: entry.subtitle, icon: "clock") {
                                    onRecentPlace(entry)
                                }
                                .accessibilityIdentifier("searchRecentMatch")
                            }
                        }
                    }
                    .padding(.horizontal, 10)
                    .novaGlassCard(radius: 20)
                }
            }

            VStack(spacing: 0) {
                row(title: Text("Search for \(search.query)"), subtitle: nil,
                    icon: "arrow.turn.down.left", tint: NovaPalette.accent) { onSubmit(search.query) }
                ForEach(search.suggestions) { suggestion in
                    Divider().padding(.leading, 48)
                    row(title: Text(suggestion.title), subtitle: suggestion.subtitle,
                        icon: "magnifyingglass", tint: .secondary) { onSuggestion(suggestion) }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .novaGlassCard(radius: 20)
        }
    }

    private static let priorityCategories: [PlaceCategory] = {
        let head: [PlaceCategory] = [.restaurants, .cafes, .parking, .fuel, .pharmacies]
        let tail = PlaceCategory.allCases.filter { !head.contains($0) }
        return head + tail
    }()

    private var browse: some View {
        VStack(alignment: .leading, spacing: 14) {
            let pinned = library.pinnedDestinations
            if !pinned.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    header("Pinned destinations")
                    VStack(spacing: 0) {
                        ForEach(pinned) { pin in
                            HStack(spacing: 6) {
                                Button { onSavedPin(pin) } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: pin.role.symbol)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 28, height: 28)
                                            .background(pinRoleTint(pin.role).gradient, in: Circle())
                                            .accessibilityHidden(true)
                                        savedPinTitle(pin)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                            .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                                        Spacer(minLength: 0)
                                    }
                                    .padding(.vertical, 8)
                                    .frame(minHeight: NovaLayout.tap)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("pinnedDestinationRow")

                                if let onDirectionsToSavedPin {
                                    Button {
                                        onDirectionsToSavedPin(pin)
                                    } label: {
                                        Image(systemName: "arrow.turn.up.right")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(NovaPalette.accent)
                                            .novaHitTarget()
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel("Directions to \(pin.name.isEmpty ? String(localized: "Place") : pin.name)")
                                    .accessibilityIdentifier("pinnedDestinationDirections")
                                }
                            }
                            if pin.id != pinned.last?.id {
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
                        let recentItems = Array(library.history.prefix(4))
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
                        let places = Array(library.recentPlaces.prefix(3))
                        ForEach(places) { entry in
                            HStack(spacing: 6) {
                                row(title: Text(entry.title), subtitle: entry.subtitle, icon: "mappin.and.ellipse", tint: NovaPalette.accent) {
                                    onRecentPlace(entry)
                                }
                                .accessibilityIdentifier("recentPlaceRow")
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

            VStack(alignment: .leading, spacing: 8) {
                header("Categories")
                let columns = dynamicType.isAccessibilitySize
                    ? [GridItem(.flexible(), spacing: 10)]
                    : [GridItem(.adaptive(minimum: 148), spacing: 10)]
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(Self.priorityCategories) { category in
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
                     trailing: String? = nil, trailingAccessibilityPrefix: String? = nil,
                     isResult: Bool = false,
                     action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                if isResult {
                    Image(systemName: icon)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 32, height: 32)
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
                            .lineLimit(dynamicType.isAccessibilitySize ? nil : 2)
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
                        .accessibilityLabel(trailingAccessibilityPrefix.map { "\($0) \(trailing)" } ?? trailing)
                }
                if isResult {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, 8)
            .frame(minHeight: isResult ? 60 : 52)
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
