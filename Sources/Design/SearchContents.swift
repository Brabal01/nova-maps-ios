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
    var compactResults = false
    var sortByDistance = false
    var openNowOnly = false
    /// The active parking filter. The "Free" filter only keeps confirmed facts.
    var parkingFilter: ParkingFilter = .all
    var onParkingFilterChange: ((ParkingFilter) -> Void)? = nil
    var onOpenFilters: (() -> Void)? = nil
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
    @Environment(\.colorScheme) private var scheme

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
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Searching for places…")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(NovaPalette.textSecondary)
                    }
                    .padding(.horizontal, 14)
                    .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                    .novaGlassCard(radius: 16)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("searchLoadingIndicator")
                    if search.places.isEmpty {
                        NovaSkeletonRow()
                        NovaSkeletonRow()
                        NovaSkeletonRow()
                    } else {
                        header("Previous results")
                        resultRows(sorted(search.places), origin: map.routingLocation())
                    }
                }
            case let .results(places):
                if compactResults, clusterPlaces == nil {
                    compactResultSummary(places)
                } else if let cluster = clusterPlaces, !cluster.isEmpty {
                    HStack(spacing: 8) {
                        Text("Places at this location")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                            .accessibilityAddTraits(.isHeader)
                        Spacer()
                        if let onClearCluster {
                            Button("Show all", action: onClearCluster)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.accent)
                        }
                    }
                    resultRows(sorted(cluster), origin: map.routingLocation())
                } else {
                    resultsHeader(count: places.count)
                    parkingChips
                    if let partition = search.partition, partition.hasDistantOutliers {
                        let local = sorted(partition.inAreaResults + partition.nearbyResults)
                        if !local.isEmpty {
                            Text("In this area")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.textSecondary)
                                .accessibilityAddTraits(.isHeader)
                            resultRows(local, origin: map.routingLocation())
                        }
                        if !partition.distantResults.isEmpty {
                            Text("Further away")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.textSecondary)
                                .accessibilityAddTraits(.isHeader)
                            resultRows(sorted(partition.distantResults), origin: map.routingLocation())
                        }
                    } else {
                        resultRows(sorted(places), origin: map.routingLocation())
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
                            .foregroundStyle(NovaPalette.textSecondary)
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
                        .foregroundStyle(NovaPalette.textPrimary)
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
                            .foregroundStyle(NovaPalette.textSecondary)
                    } else if isOfflineFailure {
                        Text("Saved places and history are still available.")
                            .font(.subheadline)
                            .foregroundStyle(NovaPalette.textSecondary)
                    } else if isThrottledFailure {
                        Text("Try again in a moment.")
                            .font(.subheadline)
                            .foregroundStyle(NovaPalette.textSecondary)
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
                        resultRows(sorted(search.places), origin: map.routingLocation())
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func sorted(_ places: [PlaceResult]) -> [PlaceResult] {
        let filtered = parkingFiltered(places)
        guard sortByDistance, let origin = map.routingLocation() else { return filtered }
        return filtered.sorted { origin.distance(to: $0.point) < origin.distance(to: $1.point) }
    }

    /// Applies the parking filter.
    ///
    /// The "Free" filter only keeps confirmed facts, so a place without a verified fee is never
    /// presented as free. The "Paid" filter keeps a conditional tariff as well, because it is
    /// not free either.
    private func parkingFiltered(_ places: [PlaceResult]) -> [PlaceResult] {
        guard parkingFilter != .all else { return places }
        let service = ParkingFeeService.shared
        return places.filter { place in
            switch parkingFilter {
            case .all:
                return true
            case .free:
                return service.summary(for: place.id)?.state == .free
            case .paid:
                let state = service.summary(for: place.id)?.state
                return state == .paid || state == .conditional
            case .garages:
                let profile = service.profile(for: place.id)
                return profile == .multiStorey || profile == .underground
            case .parkAndRide:
                return service.profile(for: place.id) == .parkAndRide
            }
        }
    }

    /// The parking filter chips. They only appear for a parking result batch.
    @ViewBuilder
    private var parkingChips: some View {
        if placesContainParking {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(ParkingFilter.allCases) { filter in
                        Button {
                            onParkingFilterChange?(filter)
                        } label: {
                            Text(LocalizedStringKey(filter.titleKey))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(parkingFilter == filter ? NovaPalette.textPrimary : NovaPalette.textSecondary)
                                .padding(.horizontal, 12)
                                .frame(minHeight: 34)
                                .background(parkingFilter == filter ? NovaPalette.inset : Color.clear, in: Capsule())
                                .overlay(Capsule().strokeBorder(NovaPalette.cardBorder, lineWidth: 0.75))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("parkingFilter-\(filter.rawValue)")
                    }
                }
                .padding(.horizontal, 2)
            }
            .accessibilityIdentifier("parkingFilterChips")
        }
    }

    private var placesContainParking: Bool {
        if case let .results(places) = search.state {
            return places.contains { $0.category == .parking }
        }
        return false
    }

    // MARK: - Results Header (Ref 05 Dark & Ref 10 Light)

    private func resultsHeader(count: Int) -> some View {
        HStack(spacing: 8) {
            if scheme == .light {
                Image(systemName: "mappin.circle.fill")
                    .font(.title3)
                    .foregroundStyle(NovaPalette.accent)
                    .accessibilityHidden(true)
            }
            HStack(spacing: 5) {
                Text("Results")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                Text("(\(count))")
                    .font(.title3.weight(.medium).monospacedDigit())
                    .foregroundStyle(NovaPalette.textSecondary)
            }
            .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 8)

            Button(action: onShowResults) {
                Image(systemName: "map")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.accent)
                    .frame(width: 40, height: 40)
                    .background(NovaPalette.inset, in: Circle())
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Show results on map")
            .accessibilityIdentifier("showSearchResultsOnMap")

            if let onOpenFilters {
                Button(action: onOpenFilters) {
                    if scheme == .dark {
                        Image(systemName: "slider.horizontal.3")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.textPrimary)
                            .frame(width: 42, height: 42)
                            .background(NovaPalette.cardElevated, in: Circle())
                            .overlay(Circle().strokeBorder(NovaPalette.cyanEdge.opacity(0.35), lineWidth: 1))
                            .frame(minWidth: 44, minHeight: 44)
                    } else {
                        HStack(spacing: 5) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.caption.weight(.bold))
                            Text("Filters")
                                .font(.caption.weight(.bold))
                        }
                        .foregroundStyle(NovaPalette.textPrimary)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(NovaPalette.inset, in: Capsule())
                        .overlay(Capsule().strokeBorder(NovaPalette.cardBorder, lineWidth: 0.75))
                        .frame(minHeight: 44)
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Filters")
                .accessibilityIdentifier("searchFiltersButton")
            }
        }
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
                        .frame(width: 36, height: 36)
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
                            .foregroundStyle(NovaPalette.textSecondary)
                        Text(first?.title ?? String(localized: "Search results"))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.textPrimary)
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
                        .background(NovaPalette.accent.opacity(0.14), in: Capsule())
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

    private func parkingFeeLabel(_ summary: ParkingFeeSummary) -> some View {
        HStack(spacing: 4) {
            Image(systemName: parkingFeeSymbol(summary.state))
                .accessibilityHidden(true)
            Text(LocalizedStringKey(ParkingFeeStateLabel.titleKey(for: summary.state)))
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(parkingFeeTint(summary.state))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("parkingFeeLabel")
    }

    private func parkingFeeSymbol(_ state: ParkingFeeState) -> String {
        switch state {
        case .free: "checkmark.circle.fill"
        case .paid: "eurosign.circle.fill"
        case .conditional: "clock.badge.questionmark"
        case .unknown: "questionmark.circle"
        }
    }

    private func parkingFeeTint(_ state: ParkingFeeState) -> Color {
        switch state {
        case .free: NovaPalette.positive
        case .paid: NovaPalette.warning
        case .conditional: NovaPalette.accent
        case .unknown: NovaPalette.textSecondary
        }
    }

    // MARK: - Rich Result Cards (Ref 05 Dark & Ref 10 Light)

    private func resultRows(_ places: [PlaceResult], origin: GeoPoint?) -> some View {
        VStack(spacing: 10) {
            ForEach(places) { place in
                resultCard(place, origin: origin)
            }
        }
        .task(id: places.map(\.id)) {
            // Thumbnails are resolved for a bounded window of the committed result batch only.
            await PlacePhotoProvider.shared.prepareWindow(places)
            await ParkingFeeService.shared.prepareWindow(places)
        }
    }

    private func resultCard(_ place: PlaceResult, origin: GeoPoint?) -> some View {
        let category = place.category
        let tint = category.map { Color(uiColor: $0.markerTint) } ?? NovaPalette.accent
        let straightDistance = origin.map { units.format(meters: $0.distance(to: place.point), locale: locale) }

        return HStack(spacing: 12) {
            Button {
                onResult(place)
            } label: {
                HStack(spacing: 12) {
                    // Left artwork slot. It keeps the category artwork as the base layer so a
                    // missing or failed image never shifts the row.
                    PlaceResultThumbnail(place: place, tint: tint)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(place.title)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                            .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)

                        HStack(spacing: 4) {
                            if let category {
                                Text(category.title)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(NovaPalette.textSecondary)
                            }
                            if scheme == .light, let straightDistance {
                                if category != nil {
                                    Text("·").foregroundStyle(NovaPalette.textSecondary)
                                }
                                Text(straightDistance)
                                    .font(.caption.weight(.semibold).monospacedDigit())
                                    .foregroundStyle(NovaPalette.textSecondary)
                            }
                        }
                        .lineLimit(1)

                        if let address = place.shortAddress, !address.isEmpty {
                            Text(address)
                                .font(.caption)
                                .foregroundStyle(NovaPalette.textSecondary)
                                .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                        }

                        if let summary = ParkingFeeService.shared.summary(for: place.id) {
                            parkingFeeLabel(summary)
                        }
                    }
                    Spacer(minLength: 4)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("searchResultRow")

            VStack(alignment: .trailing, spacing: 4) {
                if scheme == .dark, let straightDistance {
                    Text(straightDistance)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(NovaPalette.textSecondary)
                        .accessibilityLabel("\(String(localized: "Straight-line distance")) \(straightDistance)")
                }

                Button {
                    onDirections(place)
                } label: {
                    Group {
                        if scheme == .dark {
                            Image(systemName: "location.fill")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(NovaPalette.cyanEdge)
                                .frame(width: 40, height: 40)
                                .background(NovaPalette.cardElevated, in: Circle())
                                .overlay(Circle().strokeBorder(NovaPalette.cyanEdge.opacity(0.45), lineWidth: 1))
                        } else {
                            Image(systemName: "arrow.turn.up.right")
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(NovaPalette.accent)
                                .frame(width: 40, height: 40)
                                .background(NovaPalette.inset, in: Circle())
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(NovaPressButtonStyle())
                .accessibilityLabel("Directions to \(place.title)")
                .accessibilityIdentifier("searchResultDirections")
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 9)
        .background(
            scheme == .dark ? NovaPalette.card : Color.white,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(
                    scheme == .dark ? NovaPalette.cyanEdge.opacity(0.24) : NovaPalette.cardBorder,
                    lineWidth: 1
                )
        )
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
                        icon: "magnifyingglass", tint: NovaPalette.textSecondary) { onSuggestion(suggestion) }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .novaGlassCard(radius: 20)
        }
    }

    private static let priorityCategories: [PlaceCategory] = {
        let head: [PlaceCategory] = [.restaurants, .cafes, .parking, .fuel, .shops, .hotels, .pharmacies]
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
                                            .foregroundStyle(NovaPalette.textPrimary)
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
                                row(title: Text(query), subtitle: nil, icon: "clock.arrow.circlepath", tint: NovaPalette.textSecondary) {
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
                .tint(scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent)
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
                    .foregroundStyle(NovaPalette.textPrimary)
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
            .foregroundStyle(NovaPalette.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }

    private func row(title: Text, subtitle: String?, icon: String, tint: Color = NovaPalette.textSecondary,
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
                        .background(tint.opacity(0.14), in: Circle())
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 2) {
                    title.font(.subheadline.weight(isResult ? .semibold : .medium))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(NovaPalette.textSecondary)
                            .lineLimit(dynamicType.isAccessibilitySize ? nil : 2)
                    }
                }
                Spacer(minLength: 0)
                if let trailing, !dynamicType.isAccessibilitySize {
                    Text(trailing)
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(NovaPalette.textSecondary)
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
    case .work: NovaPalette.accentViolet
    case .favorite: NovaPalette.favoritePink
    }
}

func savedPinTitle(_ pin: SavedPin) -> Text {
    pin.name.isEmpty ? Text(pin.role.title) : Text(pin.name)
}
