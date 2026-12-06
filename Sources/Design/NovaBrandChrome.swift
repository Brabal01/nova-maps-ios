import SwiftUI

// MARK: - Nova Spark Emblem

struct NovaSparkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let midX = rect.midX
        let midY = rect.midY
        let w = rect.width
        let h = rect.height
        let inner = min(w, h) * 0.22
        var path = Path()
        path.move(to: CGPoint(x: midX, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX, y: midY),
                          control: CGPoint(x: midX + inner * 0.55, y: midY - inner * 0.55))
        path.addQuadCurve(to: CGPoint(x: midX, y: rect.maxY),
                          control: CGPoint(x: midX + inner * 0.55, y: midY + inner * 0.55))
        path.addQuadCurve(to: CGPoint(x: rect.minX, y: midY),
                          control: CGPoint(x: midX - inner * 0.55, y: midY + inner * 0.55))
        path.addQuadCurve(to: CGPoint(x: midX, y: rect.minY),
                          control: CGPoint(x: midX - inner * 0.55, y: midY - inner * 0.55))
        path.closeSubpath()
        return path
    }
}

struct NovaSparkLogo: View {
    var size: CGFloat = 26

    var body: some View {
        NovaSparkShape()
            .fill(
                LinearGradient(
                    colors: [
                        Color(red: 0.141, green: 0.847, blue: 0.980), // #24D8FA
                        Color(red: 0.329, green: 0.260, blue: 0.945),
                        Color(red: 0.659, green: 0.333, blue: 0.969)  // violet glow
                    ],
                    startPoint: .topTrailing,
                    endPoint: .bottomLeading
                )
            )
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

// MARK: - Top Brand Header & Aurora Veil

struct NovaAuroraTopVeil: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    var height: CGFloat = 172

    var body: some View {
        Group {
            if reduceTransparency {
                LinearGradient(
                    colors: [
                        NovaPalette.canvas,
                        NovaPalette.canvas.opacity(0.92),
                        NovaPalette.canvas.opacity(0)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else if scheme == .dark {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.039, green: 0.075, blue: 0.153).opacity(0.95),
                            Color(red: 0.039, green: 0.075, blue: 0.153).opacity(0.76),
                            Color(red: 0.039, green: 0.075, blue: 0.153).opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    RadialGradient(
                        colors: [
                            Color(red: 0.44, green: 0.18, blue: 0.95).opacity(0.36),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.68, y: 0.0),
                        startRadius: 10,
                        endRadius: 190
                    )
                    RadialGradient(
                        colors: [
                            Color(red: 0.00, green: 0.78, blue: 0.94).opacity(0.30),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.96, y: 0.34),
                        startRadius: 8,
                        endRadius: 140
                    )
                }
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            Color(red: 0.975, green: 0.980, blue: 1.000).opacity(0.96),
                            Color(red: 0.975, green: 0.980, blue: 1.000).opacity(0.72),
                            Color(red: 0.975, green: 0.980, blue: 1.000).opacity(0)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    RadialGradient(
                        colors: [
                            Color(red: 0.79, green: 0.68, blue: 1.00).opacity(0.36),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.72, y: 0.0),
                        startRadius: 8,
                        endRadius: 185
                    )
                    RadialGradient(
                        colors: [
                            Color(red: 0.56, green: 0.87, blue: 1.00).opacity(0.34),
                            Color.clear
                        ],
                        center: UnitPoint(x: 0.96, y: 0.35),
                        startRadius: 6,
                        endRadius: 135
                    )
                }
            }
        }
        .frame(height: height)
        .frame(maxWidth: .infinity)
        .ignoresSafeArea(edges: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct NovaBrandHeader<Trailing: View>: View {
    @Environment(\.colorScheme) private var scheme
    @ScaledMetric(relativeTo: .title2) private var titleSize: CGFloat = 24
    var compact: Bool = false
    @ViewBuilder var trailing: () -> Trailing

    var body: some View {
        HStack(spacing: 8) {
            NovaSparkLogo(size: compact ? 22 : 26)
            HStack(spacing: 4) {
                Text("Nova")
                    .font(.system(size: compact ? max(18, titleSize - 4) : titleSize, weight: .bold, design: .default))
                    .foregroundStyle(NovaPalette.textPrimary)
                Text("Maps")
                    .font(.system(size: compact ? max(18, titleSize - 4) : titleSize, weight: .regular, design: .default))
                    .foregroundStyle(
                        scheme == .dark
                            ? Color(red: 0.65, green: 0.77, blue: 0.99)
                            : NovaPalette.textSecondary
                    )
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 8)
            trailing()
        }
        .accessibilityElement(children: .contain)
    }
}

extension NovaBrandHeader where Trailing == EmptyView {
    init(compact: Bool = false) {
        self.compact = compact
        self.trailing = { EmptyView() }
    }
}

// MARK: - Transport Mode Pill Row (Navigovat / MHD / Kolo / Pěšky)

@MainActor
struct TransportModePillRow: View {
    let selectedMode: RouteMode
    let onSelect: (RouteMode) -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    static let orderedModes: [RouteMode] = [.driving, .transit, .cycling, .walking]

    var body: some View {
        if dynamicTypeSize.isAccessibilitySize {
            let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(Self.orderedModes, id: \.self) { mode in
                    pill(for: mode)
                }
            }
        } else {
            HStack(spacing: 7) {
                ForEach(Self.orderedModes, id: \.self) { mode in
                    pill(for: mode)
                }
            }
        }
    }

    private func pill(for mode: RouteMode) -> some View {
        let isSelected = mode == selectedMode
        return Button {
            onSelect(mode)
        } label: {
            HStack(spacing: 5) {
                Image(systemName: modeIcon(for: mode))
                    .font(.subheadline.weight(.semibold))
                    .accessibilityHidden(true)
                Text(modeShortLabel(for: mode))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.76)
            }
            .foregroundStyle(isSelected ? Color.white : NovaPalette.textPrimary)
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background {
                if isSelected {
                    Capsule().fill(NovaPalette.primaryFillGradient(for: scheme))
                } else {
                    Capsule().fill(scheme == .dark ? NovaPalette.panel.opacity(0.92) : Color.white.opacity(0.96))
                }
            }
            .overlay {
                if isSelected && scheme == .dark {
                    Capsule().strokeBorder(NovaPalette.cyanEdge.opacity(0.55), lineWidth: 1)
                } else if !isSelected {
                    Capsule().strokeBorder(
                        scheme == .dark ? NovaPalette.cyanEdge.opacity(0.28) : NovaPalette.cardBorder,
                        lineWidth: 1
                    )
                }
            }
            .shadow(color: .black.opacity(scheme == .dark ? 0.32 : 0.10), radius: 8, y: 2)
            .contentShape(Capsule())
        }
        .buttonStyle(NovaPressButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("routeMode.\(mode.rawValue)")
    }

    private func modeIcon(for mode: RouteMode) -> String {
        switch mode {
        case .driving: "car.fill"
        case .transit: "tram.fill"
        case .cycling: "bicycle"
        case .walking: "figure.walk"
        }
    }

    private func modeShortLabel(for mode: RouteMode) -> LocalizedStringKey {
        switch mode {
        case .driving: "Drive"
        case .transit: "Transit"
        case .cycling: "Cycle"
        case .walking: "Walk mode"
        }
    }
}

// MARK: - Right-Edge Map Control Stack (Layers + My Location + Contextual Compass)

@MainActor
struct MapRightControlStack: View {
    let heading: Double
    let orientation: MapOrientationMode
    let tracking: TrackingMode
    let waitingForLocation: Bool
    let onNorth: () -> Void
    let onLayers: () -> Void
    let onTracking: (TrackingMode) -> Void
    var onMoreOptions: (() -> Void)? = nil

    @Environment(\.colorScheme) private var scheme

    private var compassRelevant: Bool {
        let normalized = NavigationMath.angle(heading)
        return min(normalized, 360 - normalized) > 6 || orientation != .northUp
    }

    var body: some View {
        VStack(spacing: 8) {
            if compassRelevant {
                CompassControlButton(mapHeading: heading, orientation: orientation, size: 48, action: onNorth)
            }

            Button(action: onLayers) {
                Image(systemName: "square.3.layers.3d")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .novaGlassCircle(size: 48)
            }
            .buttonStyle(NovaPressButtonStyle())
            .accessibilityLabel("Map layers")
            .accessibilityIdentifier("mapLayersButton")

            MapLocationButton(
                tracking: tracking,
                waitingForLocation: waitingForLocation,
                onTracking: onTracking
            )

            if let onMoreOptions {
                Button(action: onMoreOptions) {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .novaGlassCircle(size: 48)
                }
                .buttonStyle(NovaPressButtonStyle())
                .accessibilityLabel("Options")
                .accessibilityIdentifier("navigationQuickOptions")
            }
        }
    }
}

// MARK: - Home Bottom Sheet Content (Reference 01)

@MainActor
struct NovaHomeSheetContent: View {
    let library: LocalLibrary
    let map: MapEngine
    let units: DistanceUnits
    let onSeeAllFavorites: () -> Void
    let onOpenHistory: () -> Void
    let onSelectPin: (SavedPin) -> Void
    let onSelectRecentPlace: (RecentPlaceEntry) -> Void
    let onSelectHistoryQuery: (String) -> Void
    let onSearchThisArea: () -> Void
    let onStartSearch: () -> Void

    @Environment(\.colorScheme) private var scheme
    @Environment(\.locale) private var locale

    private var favoritePins: [SavedPin] {
        let pinned = library.pinnedDestinations
        let pinnedSet = Set(pinned.map(\.id))
        let rest = library.pins.filter { !pinnedSet.contains($0.id) }
        return Array((pinned + rest).prefix(10))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            favoritesSection
            recentSection
            searchAreaFooter
        }
    }

    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "heart")
                    .font(.headline.weight(.semibold))
                    .foregroundStyle(NovaPalette.favoritePink)
                    .accessibilityHidden(true)
                Text("Favorite places")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Button(action: onSeeAllFavorites) {
                    HStack(spacing: 3) {
                        Text("See all")
                            .font(.subheadline.weight(.semibold))
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                    }
                    .foregroundStyle(NovaPalette.accent)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("openSavedPlaces")
            }

            if favoritePins.isEmpty {
                HStack(spacing: 12) {
                    Image(systemName: "star.circle.fill")
                        .font(.title2)
                        .foregroundStyle(NovaPalette.favoritePink)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("No saved places yet")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.textPrimary)
                        Text("Save favorite spots for quick access here.")
                            .font(.caption)
                            .foregroundStyle(NovaPalette.textSecondary)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    Button("Search", action: onStartSearch)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(NovaPalette.accent)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(NovaPalette.inset, in: Capsule())
                        .buttonStyle(.plain)
                }
                .padding(12)
                .novaGlassCard(radius: 16)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(favoritePins) { pin in
                            favoriteCard(for: pin)
                        }
                    }
                    .padding(.vertical, 2)
                }
            }
        }
    }

    private func favoriteCard(for pin: SavedPin) -> some View {
        let colors = cardColors(for: pin)
        let distanceText: String? = {
            guard let origin = map.routingLocation(), let coord = pin.resolvedCoordinate else { return nil }
            return units.format(meters: origin.distance(to: coord), locale: locale)
        }()

        return Button {
            onSelectPin(pin)
        } label: {
            ZStack(alignment: .bottomLeading) {
                LinearGradient(
                    colors: colors,
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )

                Image(systemName: cardIcon(for: pin))
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(Color.white.opacity(0.28))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(12)
                    .accessibilityHidden(true)

                LinearGradient(
                    colors: [Color.clear, Color.black.opacity(0.68)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(pin.name.isEmpty ? String(localized: "Saved place") : pin.name)
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if let distanceText {
                        Text(distanceText)
                            .font(.caption2.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Color.white.opacity(0.86))
                            .lineLimit(1)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.bottom, 9)
                .frame(maxWidth: .infinity, alignment: .leading)

                Image(systemName: "star.fill")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(NovaPalette.favoritePink, in: Circle())
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                    .padding(7)
                    .accessibilityHidden(true)
            }
            .frame(width: 112, height: 96)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(scheme == .dark ? 0.16 : 0.25), lineWidth: 0.75)
            )
            .shadow(color: .black.opacity(scheme == .dark ? 0.30 : 0.10), radius: 6, y: 2)
        }
        .buttonStyle(NovaPressButtonStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("homeFavoriteCard")
    }

    private func cardColors(for pin: SavedPin) -> [Color] {
        switch pin.role {
        case .home:
            return [Color(red: 0.14, green: 0.44, blue: 0.94), Color(red: 0.34, green: 0.24, blue: 0.85)]
        case .work:
            return [Color(red: 0.08, green: 0.56, blue: 0.72), Color(red: 0.05, green: 0.34, blue: 0.64)]
        case .favorite:
            let bucket = abs(pin.name.hashValue) % 3
            switch bucket {
            case 0: return [Color(red: 0.20, green: 0.45, blue: 0.88), Color(red: 0.12, green: 0.26, blue: 0.54)]
            case 1: return [Color(red: 0.48, green: 0.26, blue: 0.84), Color(red: 0.24, green: 0.14, blue: 0.48)]
            default: return [Color(red: 0.11, green: 0.58, blue: 0.40), Color(red: 0.07, green: 0.36, blue: 0.25)]
            }
        }
    }

    private func cardIcon(for pin: SavedPin) -> String {
        switch pin.role {
        case .home: "house.fill"
        case .work: "briefcase.fill"
        case .favorite: "mappin.and.ellipse"
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: onOpenHistory) {
                HStack(spacing: 8) {
                    Image(systemName: "clock")
                        .font(.headline.weight(.semibold))
                        .foregroundStyle(NovaPalette.textSecondary)
                        .accessibilityHidden(true)
                    Text("Recent places")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(NovaPalette.textSecondary)
                        .accessibilityHidden(true)
                }
                .frame(minHeight: 34)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if !library.recentPlaces.isEmpty {
                VStack(spacing: 8) {
                    ForEach(library.recentPlaces.prefix(2)) { entry in
                        Button {
                            onSelectRecentPlace(entry)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "mappin.and.ellipse")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(NovaPalette.textSecondary)
                                    .frame(width: 34, height: 34)
                                    .background(NovaPalette.inset, in: Circle())
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(entry.title)
                                        .font(.subheadline.weight(.bold))
                                        .foregroundStyle(NovaPalette.textPrimary)
                                        .lineLimit(1)
                                    if let subtitle = entry.subtitle, !subtitle.isEmpty {
                                        Text(subtitle)
                                            .font(.caption)
                                            .foregroundStyle(NovaPalette.textSecondary)
                                            .lineLimit(1)
                                    }
                                }
                                Spacer(minLength: 6)
                                Image(systemName: "chevron.right")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(NovaPalette.textSecondary)
                                    .accessibilityHidden(true)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 10)
                            .frame(minHeight: 54)
                            .novaGlassCard(radius: 16)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(NovaPressButtonStyle())
                        .accessibilityIdentifier("recentPlaceRow")
                    }
                }
            } else if let latestQuery = library.history.first {
                Button {
                    onSelectHistoryQuery(latestQuery)
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(NovaPalette.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(NovaPalette.inset, in: Circle())
                            .accessibilityHidden(true)
                        Text(latestQuery)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.textPrimary)
                            .lineLimit(1)
                        Spacer(minLength: 6)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.textSecondary)
                            .accessibilityHidden(true)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(minHeight: 50)
                    .novaGlassCard(radius: 16)
                }
                .buttonStyle(NovaPressButtonStyle())
            } else {
                Text("Places you view appear here.")
                    .font(.subheadline)
                    .foregroundStyle(NovaPalette.textSecondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .novaGlassCard(radius: 16)
            }
        }
    }

    private var searchAreaFooter: some View {
        Button(action: onSearchThisArea) {
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NovaPalette.accent)
                    .accessibilityHidden(true)
                Text("Search this area")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(NovaPalette.accent)
                Spacer(minLength: 6)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NovaPalette.textSecondary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity, minHeight: 48)
            .background {
                Capsule().fill(
                    LinearGradient(
                        colors: scheme == .dark
                            ? [Color(red: 0.11, green: 0.21, blue: 0.36), Color(red: 0.15, green: 0.19, blue: 0.39)]
                            : [Color(red: 0.91, green: 0.94, blue: 1.00), Color(red: 0.93, green: 0.90, blue: 0.99)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
            }
            .overlay(
                Capsule().strokeBorder(
                    scheme == .dark ? NovaPalette.cyanEdge.opacity(0.28) : NovaPalette.cardBorder,
                    lineWidth: 0.85
                )
            )
            .contentShape(Capsule())
        }
        .buttonStyle(NovaPressButtonStyle())
        .accessibilityIdentifier("homeSearchThisArea")
    }
}

// MARK: - Bottom Navigation Bar for Settings & Library (Reference 07)

@MainActor
struct NovaBottomTabBar: View {
    let activeTab: NovaAppTab
    let onSelect: (NovaAppTab) -> Void

    @Environment(\.colorScheme) private var scheme

    private var activeTint: Color {
        scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent
    }

    var body: some View {
        HStack(spacing: 4) {
            tabButton(.map, title: "Map", icon: "house")
            tabButton(.search, title: "Search", icon: "magnifyingglass")
            tabButton(.saved, title: "Saved places", icon: "bookmark")
            tabButton(.settings, title: "Settings", icon: "gearshape.fill")
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background {
            UnevenRoundedRectangle(
                topLeadingRadius: 26,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: 26,
                style: .continuous
            )
            .fill(NovaPalette.panelBackgroundGradient(for: scheme))
            .overlay(
                UnevenRoundedRectangle(
                    topLeadingRadius: 26,
                    bottomLeadingRadius: 0,
                    bottomTrailingRadius: 0,
                    topTrailingRadius: 26,
                    style: .continuous
                )
                .strokeBorder(
                    scheme == .dark ? NovaPalette.cyanEdge.opacity(0.32) : NovaPalette.cardBorder,
                    lineWidth: 1
                )
            )
            .ignoresSafeArea(edges: .bottom)
        }
        .shadow(color: .black.opacity(scheme == .dark ? 0.40 : 0.10), radius: 14, y: -3)
    }

    private func tabButton(_ tab: NovaAppTab, title: LocalizedStringKey, icon: String) -> some View {
        let isSelected = activeTab == tab
        return Button {
            onSelect(tab)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 19, weight: isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? activeTint : NovaPalette.textSecondary)
                Text(title)
                    .font(.caption2.weight(isSelected ? .bold : .medium))
                    .foregroundStyle(isSelected ? activeTint : NovaPalette.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .padding(.vertical, 6)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .fill(activeTint.opacity(scheme == .dark ? 0.16 : 0.12))
                        .overlay(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .strokeBorder(activeTint.opacity(0.38), lineWidth: 1)
                        )
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("appTab.\(tab.rawValue)")
    }
}
