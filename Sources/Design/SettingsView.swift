import SwiftUI

@MainActor
struct SettingsView: View {
    @Bindable var settings: MapSettings
    let library: LocalLibrary
    @Bindable var routes: RouteLibrary
    @Bindable var navigation: NavigationSettings
    let road: NavigationRoadIntelligence
    let radar: RadarLayerStore
    let session: NavigationSession
    let log: NavigationEventLog
    let search: SearchEngine
    let onSimulation: (RouteMode) -> Void
    var onSelectTab: ((NovaAppTab) -> Void)? = nil
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var scheme
    @State private var preferredProvider: RoutingProviderKind = RoutingSettingsStore.preferredProvider()
    @State private var confirmingReset = false
    @State private var showQuickGuide = false
    @State private var transitFavorites = FavoriteTransitStopStore()

    private var activeTint: Color {
        scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent
    }

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "3.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "54"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .top) {
                NovaPalette.canvas.ignoresSafeArea()
                NovaAuroraTopVeil(height: 175)

                VStack(spacing: 0) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            // Top Brand + Back + Settings Title (Reference 07)
                            VStack(alignment: .leading, spacing: 10) {
                                NovaBrandHeader()
                                HStack(spacing: 12) {
                                    Button {
                                        dismiss()
                                    } label: {
                                        Image(systemName: "chevron.backward")
                                            .font(.subheadline.weight(.bold))
                                            .foregroundStyle(NovaPalette.textPrimary)
                                            .frame(width: 44, height: 44)
                                            .background(NovaPalette.cardElevated, in: Circle())
                                            .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                                    }
                                    .buttonStyle(NovaPressButtonStyle())
                                    .accessibilityLabel("Done")
                                    .accessibilityIdentifier("settingsBackButton")

                                    Text("Settings")
                                        .font(.system(size: 28, weight: .bold))
                                        .foregroundStyle(NovaPalette.textPrimary)
                                        .accessibilityAddTraits(.isHeader)
                                    Spacer()
                                }
                            }
                            .padding(.top, 4)

                            // 1. Navigation group (Reference 07)
                            settingsCardGroup("Navigation", icon: "location.north.fill") {
                                NavigationLink {
                                    NavigationSettingsView(settings: navigation, appearance: settings, voiceOnly: true)
                                } label: {
                                    settingsNavRow(
                                        title: "Voice guidance",
                                        subtitle: navigation.value.voice.label,
                                        icon: "mic.fill"
                                    )
                                }
                                groupDivider
                                settingsToggleRow(
                                    title: "Avoid tolls",
                                    subtitle: nil,
                                    icon: "road.lanes",
                                    isOn: $routes.preferences.avoidTolls
                                )
                                groupDivider
                                settingsToggleRow(
                                    title: "Avoid ferries",
                                    subtitle: nil,
                                    icon: "ferry.fill",
                                    isOn: $routes.preferences.avoidFerries
                                )
                                groupDivider
                                settingsToggleRow(
                                    title: "Prefer faster route",
                                    subtitle: nil,
                                    icon: "arrow.up.left.and.arrow.down.right",
                                    isOn: $navigation.value.fasterRoutes
                                )
                            }

                            // 2. Traffic group (Reference 07)
                            settingsCardGroup("Traffic", icon: "car.fill") {
                                settingsToggleRow(
                                    title: "Traffic information",
                                    subtitle: "Show jams, closures and incidents",
                                    icon: "car.2.fill",
                                    isOn: $settings.integrateTrafficIntoRoute
                                )
                                groupDivider
                                settingsToggleRow(
                                    title: "Radar alerts",
                                    subtitle: "Mapped fixed, red-light and section cameras",
                                    icon: "camera.fill",
                                    isOn: $navigation.road.fixedCameras
                                )
                            }

                            // 3. Map group with 3 visual style tiles (Reference 07)
                            settingsCardGroup("Map", icon: "square.3.layers.3d") {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack(spacing: 12) {
                                        settingsIconTile("map.fill")
                                        Text("Map appearance")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(NovaPalette.textPrimary)
                                        Spacer()
                                    }

                                    HStack(spacing: 10) {
                                        settingsMapTile(
                                            title: "Default",
                                            selected: settings.style == .standard && !settings.terrain,
                                            style: .standard,
                                            is3D: false
                                        ) {
                                            NovaHaptics.selection(enabled: settings.haptics)
                                            settings.style = .standard
                                            settings.terrain = false
                                        }
                                        settingsMapTile(
                                            title: "Satellite",
                                            selected: settings.style == .satellite,
                                            style: .satellite,
                                            is3D: false
                                        ) {
                                            NovaHaptics.selection(enabled: settings.haptics)
                                            settings.style = .satellite
                                        }
                                        settingsMapTile(
                                            title: "3D",
                                            selected: settings.style == .standard && settings.terrain,
                                            style: .hybrid,
                                            is3D: true
                                        ) {
                                            NovaHaptics.selection(enabled: settings.haptics)
                                            settings.style = .standard
                                            settings.terrain = true
                                        }
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                            }

                            // 4. Units group with km / mi segmented pill (Reference 07)
                            settingsCardGroup("Units", icon: "ruler.fill") {
                                VStack(spacing: 10) {
                                    HStack(spacing: 12) {
                                        settingsIconTile("gauge.with.dots.needle.33percent")
                                        Text("Distance units")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(NovaPalette.textPrimary)
                                        Spacer(minLength: 8)
                                        unitSegmentedPill
                                    }
                                    HStack {
                                        Text("System default")
                                            .font(.caption)
                                            .foregroundStyle(NovaPalette.textSecondary)
                                        Spacer()
                                        Button {
                                            NovaHaptics.selection(enabled: settings.haptics)
                                            settings.units = .system
                                        } label: {
                                            Text("System")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(settings.units == .system ? (scheme == .dark ? NovaPalette.mintOnFill : .white) : NovaPalette.textSecondary)
                                                .padding(.horizontal, 12)
                                                .frame(minHeight: 30)
                                                .background(
                                                    settings.units == .system ? activeTint : NovaPalette.inset,
                                                    in: Capsule()
                                                )
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                                .padding(.horizontal, 14)
                                .padding(.vertical, 12)
                            }

                            // 5. Theme / Appearance selector
                            appearanceCard

                            // 6. Advanced navigation, road intelligence, radars, transit, providers & diagnostics
                            settingsCardGroup("Providers and guidance", icon: "slider.horizontal.3") {
                                NavigationLink {
                                    NavigationSettingsView(settings: navigation, appearance: settings, road: road, radar: radar)
                                } label: {
                                    dashboardRow("Navigation settings", icon: "location.north.circle.fill", tint: NovaPalette.accent,
                                                 value: Text(navigation.value.startsIn3D ? "3D" : "2D"))
                                }
                                groupDivider
                                NavigationLink {
                                    RoadIntelligenceSettingsView(settings: navigation, road: road, radar: radar)
                                } label: {
                                    dashboardRow("Road intelligence", icon: "road.lanes", tint: .cyan,
                                                 value: Text(LocalizedStringKey(navigation.road.enabled ? "On" : "Off")))
                                }
                                .accessibilityIdentifier("roadIntelligenceSettings")
                                groupDivider
                                NavigationLink {
                                    RadarSettingsView(settings: navigation, road: road, radar: radar,
                                                      session: session, units: settings.units)
                                } label: {
                                    dashboardRow("Radar map and alerts", icon: "camera.fill", tint: .orange,
                                                 value: Text(LocalizedStringKey(navigation.road.radarMapEnabled ? "On" : "Off")))
                                }
                                .accessibilityIdentifier("radarSettingsLink")
                                groupDivider
                                NavigationLink {
                                    TrafficSettingsView(settings: settings)
                                } label: {
                                    dashboardRow("Traffic display", icon: "car.2.fill", tint: .orange,
                                                 value: Text(LocalizedStringKey(settings.integrateTrafficIntoRoute ? "Route active" : "Off")))
                                }
                                .accessibilityIdentifier("trafficSettingsLink")
                                groupDivider
                                NavigationLink {
                                    AdvancedRoutingSettingsView()
                                } label: {
                                    dashboardRow("Routing provider", icon: "network", tint: NovaPalette.accentViolet,
                                                 value: Text(preferredProvider.shortName))
                                }
                                groupDivider
                                NavigationLink {
                                    DataProvidersSettingsView(settings: settings)
                                } label: {
                                    dashboardRow("Search and POI data", icon: "magnifyingglass.circle.fill", tint: NovaPalette.accent,
                                                 value: Text(settings.searchProvider.title))
                                }
                                .accessibilityIdentifier("dataProvidersSettingsLink")
                                groupDivider
                                NavigationLink {
                                    TransitFavoritesView(favorites: transitFavorites)
                                } label: {
                                    dashboardRow("Favorite transit stops", icon: "tram.fill", tint: NovaPalette.mintAccent,
                                                 value: Text(verbatim: "\(transitFavorites.stops.count)"))
                                }
                                .accessibilityIdentifier("transitFavorites")
                                groupDivider
                                NavigationLink {
                                    MapOrientationSettingsView(settings: settings)
                                } label: {
                                    dashboardRow("Map orientation", icon: "safari.fill", tint: .indigo,
                                                 value: Text(settings.walkingOrientation.title))
                                }
                                groupDivider
                                settingsToggleRow(title: "Haptic feedback", subtitle: nil, icon: "iphone.radiowaves.left.and.right", isOn: $settings.haptics)
                            }

                            settingsCardGroup("Saved data and diagnostics", icon: "lock.shield.fill") {
                                settingsToggleRow(title: "Keep route history", subtitle: nil, icon: "clock.arrow.circlepath", isOn: $routes.historyEnabled)
                                groupDivider
                                Button(role: .destructive) {
                                    library.clearHistory()
                                } label: {
                                    HStack(spacing: 12) {
                                        settingsIconTile("trash.fill", tint: NovaPalette.critical)
                                        Text("Clear search history")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(library.history.isEmpty ? NovaPalette.textSecondary : NovaPalette.critical)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 50)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .disabled(library.history.isEmpty)
                                groupDivider
                                NavigationLink {
                                    NavigationDiagnosticsView(log: log, settings: settings, navigation: navigation, road: road,
                                                              session: session,
                                                              search: search, onSimulation: onSimulation)
                                } label: {
                                    dashboardRow("Diagnostics", icon: "testtube.2", tint: .secondary, value: nil)
                                }
                                .accessibilityIdentifier("openDiagnostics")
                                groupDivider
                                Button {
                                    NovaHaptics.selection(enabled: settings.haptics)
                                    showQuickGuide = true
                                } label: {
                                    dashboardRow("Quick guide", icon: "sparkles", tint: NovaPalette.accentViolet, value: nil)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("openQuickGuide")
                                groupDivider
                                Button(role: .destructive) {
                                    confirmingReset = true
                                } label: {
                                    HStack(spacing: 12) {
                                        settingsIconTile("arrow.counterclockwise", tint: NovaPalette.critical)
                                        Text("Reset to defaults")
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(NovaPalette.critical)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 14)
                                    .frame(minHeight: 50)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("resetSettingsButton")
                            }

                            HStack {
                                Text("Nova Maps v\(versionText)")
                                Spacer()
                                Text("Saved locally on this device")
                            }
                            .font(.caption2)
                            .foregroundStyle(NovaPalette.textSecondary)
                            .padding(.horizontal, 6)
                        }
                        .padding(.horizontal, NovaLayout.gutter)
                        .padding(.bottom, 20)
                    }
                    .accessibilityIdentifier("settingsScroll")

                    if let onSelectTab {
                        NovaBottomTabBar(activeTab: .settings, onSelect: onSelectTab)
                    }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .onAppear {
                preferredProvider = RoutingSettingsStore.preferredProvider()
            }
            .alert("Reset settings?", isPresented: $confirmingReset) {
                Button("Cancel", role: .cancel) {}
                Button("Reset", role: .destructive) {
                    settings.resetToDefaults()
                    RoutingSettingsStore.setPreferredProvider(.automatic)
                    RoutingSettingsStore.setFallbackEnabled(true)
                    preferredProvider = .automatic
                    NovaHaptics.success(enabled: settings.haptics)
                }
            } message: {
                Text("Map layers, traffic options, and data provider preferences will return to their defaults. Saved places will not be deleted.")
            }
            .sheet(isPresented: $showQuickGuide) {
                AuroraQuickGuideView()
            }
        }
        .tint(activeTint)
    }

    private var groupDivider: some View {
        Divider()
            .overlay(NovaPalette.cardBorder)
            .padding(.leading, 58)
    }

    private func settingsCardGroup<Content: View>(
        _ title: LocalizedStringKey,
        icon: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(activeTint)
                    .accessibilityHidden(true)
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 8)

            Divider()
                .overlay(NovaPalette.cardBorder)
                .padding(.horizontal, 14)

            VStack(spacing: 0) {
                content()
            }
            .padding(.vertical, 4)
        }
        .background(
            scheme == .dark ? NovaPalette.panel.opacity(0.92) : Color.white,
            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(
                    scheme == .dark ? NovaPalette.cyanEdge.opacity(0.28) : NovaPalette.cardBorder,
                    lineWidth: 1
                )
        )
        .shadow(color: .black.opacity(scheme == .dark ? 0.30 : 0.06), radius: 10, y: 3)
    }

    private func settingsIconTile(_ icon: String, tint: Color? = nil) -> some View {
        Image(systemName: icon)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(tint ?? (scheme == .dark ? Color.white : NovaPalette.accent))
            .frame(width: 34, height: 30)
            .background(
                (tint ?? (scheme == .dark ? NovaPalette.accentViolet : NovaPalette.accent)).opacity(scheme == .dark ? 0.28 : 0.12),
                in: RoundedRectangle(cornerRadius: 9, style: .continuous)
            )
            .accessibilityHidden(true)
    }

    private func settingsNavRow(title: LocalizedStringKey, subtitle: LocalizedStringKey?, icon: String) -> some View {
        HStack(spacing: 12) {
            settingsIconTile(icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                }
            }
            Spacer(minLength: 8)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.bold))
                .foregroundStyle(NovaPalette.textSecondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func settingsToggleRow(title: LocalizedStringKey, subtitle: LocalizedStringKey?, icon: String, isOn: Binding<Bool>) -> some View {
        HStack(spacing: 12) {
            settingsIconTile(icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(2)
                }
            }
            Spacer(minLength: 8)
            Toggle("", isOn: isOn)
                .labelsHidden()
                .tint(activeTint)
                .accessibilityLabel(Text(title))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .frame(minHeight: 50)
    }

    private func settingsMapTile(
        title: LocalizedStringKey,
        selected: Bool,
        style: MapStyle,
        is3D: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                ZStack {
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(
                            style == .satellite
                                ? LinearGradient(colors: [Color(red: 0.14, green: 0.25, blue: 0.20), Color(red: 0.09, green: 0.17, blue: 0.22)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : is3D
                                ? LinearGradient(colors: [Color(red: 0.78, green: 0.84, blue: 0.98), Color(red: 0.65, green: 0.76, blue: 0.95)], startPoint: .topLeading, endPoint: .bottomTrailing)
                                : LinearGradient(colors: [Color(red: 0.18, green: 0.28, blue: 0.42), Color(red: 0.14, green: 0.36, blue: 0.34)], startPoint: .topLeading, endPoint: .bottomTrailing)
                        )
                    Image(systemName: is3D ? "cube.fill" : style.symbol)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(is3D ? NovaPalette.accentViolet : Color.white.opacity(0.88))

                    if selected {
                        VStack {
                            Spacer()
                            HStack {
                                Spacer()
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(scheme == .dark ? NovaPalette.mintOnFill : .white, activeTint)
                                    .padding(5)
                            }
                        }
                    }
                }
                .frame(height: 62)
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(selected ? activeTint : NovaPalette.cardBorder, lineWidth: selected ? 2.25 : 1)
                )

                Text(title)
                    .font(.caption.weight(selected ? .bold : .medium))
                    .foregroundStyle(selected ? NovaPalette.textPrimary : NovaPalette.textSecondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(NovaPressButtonStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var unitSegmentedPill: some View {
        let isMetricActive = settings.units == .metric || (settings.units == .system && Locale.current.measurementSystem == .metric)
        return HStack(spacing: 2) {
            Button {
                NovaHaptics.selection(enabled: settings.haptics)
                settings.units = .metric
            } label: {
                Text("km")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(isMetricActive ? (scheme == .dark ? NovaPalette.mintOnFill : .white) : NovaPalette.textSecondary)
                    .frame(width: 54, height: 34)
                    .background(isMetricActive ? activeTint : Color.clear, in: Capsule())
            }
            .buttonStyle(.plain)

            Button {
                NovaHaptics.selection(enabled: settings.haptics)
                settings.units = .imperial
            } label: {
                Text("mi")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(!isMetricActive ? (scheme == .dark ? NovaPalette.mintOnFill : .white) : NovaPalette.textSecondary)
                    .frame(width: 54, height: 34)
                    .background(!isMetricActive ? activeTint : Color.clear, in: Capsule())
            }
            .buttonStyle(.plain)
        }
        .padding(3)
        .background(NovaPalette.inset, in: Capsule())
        .overlay(Capsule().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
    }

    private var appearanceCard: some View {
        settingsCardGroup("Appearance", icon: "circle.lefthalf.filled") {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(Appearance.allCases, id: \.self) { mode in
                        let selected = settings.appearance == mode
                        Button {
                            NovaHaptics.selection(enabled: settings.haptics)
                            withAnimation(.snappy(duration: 0.22)) {
                                settings.appearance = mode
                            }
                        } label: {
                            VStack(spacing: 6) {
                                appearanceGlyph(mode, selected: selected)
                                Text(mode.title)
                                    .font(.caption2.weight(selected ? .bold : .semibold))
                                    .foregroundStyle(selected ? activeTint : NovaPalette.textPrimary)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.8)
                            }
                            .padding(.vertical, 10)
                            .padding(.horizontal, 4)
                            .frame(maxWidth: .infinity)
                            .novaGlassCard(radius: 14, highlighted: selected)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("appearancePicker")

                if settings.appearance == .scheduled {
                    Text("Dark mode runs from 19:00 until 07:00 local time.")
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
    }

    private func appearanceGlyph(_ mode: Appearance, selected: Bool) -> some View {
        let icon: String
        let tint: Color
        switch mode {
        case .system: icon = "circle.lefthalf.filled"; tint = .indigo
        case .light: icon = "sun.max.fill"; tint = .orange
        case .dark: icon = "moon.stars.fill"; tint = .purple
        case .scheduled: icon = "clock.fill"; tint = .blue
        }
        return Image(systemName: icon)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(selected ? (scheme == .dark ? NovaPalette.mintOnFill : Color.white) : tint)
            .frame(width: 32, height: 32)
            .background(selected ? activeTint : tint.opacity(0.14), in: Circle())
    }

    private func dashboardRow(_ title: LocalizedStringKey, icon: String, tint: Color, value: Text?) -> some View {
        HStack(spacing: 12) {
            settingsIconTile(icon, tint: tint == .secondary ? NovaPalette.textSecondary : tint)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NovaPalette.textPrimary)
            Spacer(minLength: 6)
            if let value {
                value
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NovaPalette.textSecondary)
                    .lineLimit(1)
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(NovaPalette.textSecondary)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 50)
        .contentShape(Rectangle())
    }
}

struct LayersView: View {
    @Bindable var settings: MapSettings
    var showsTrafficControl = true
    var embedded = false
    var navigation: NavigationSettings?
    @State private var showRadarConsent = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        if embedded {
            content.navigationTitle("Map layers")
        } else {
            NavigationStack {
                content.navigationTitle("Map layers")
                    .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
            .tint(NovaPalette.accent)
            .presentationDetents([.medium, .large])
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Map style")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    HStack(spacing: 10) {
                        ForEach(MapStyle.allCases, id: \.self) { style in
                            MapStylePreviewCard(style: style, selected: settings.style == style) {
                                NovaHaptics.selection(enabled: settings.haptics)
                                withAnimation(.snappy(duration: 0.24)) {
                                    settings.style = style
                                }
                            }
                        }
                    }
                    .padding(12)
                    .novaGlassCard(radius: 20)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Overlays and elevation")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                        .textCase(.uppercase)
                    VStack(spacing: 0) {
                        if showsTrafficControl {
                            Toggle("Traffic", isOn: $settings.traffic)
                                .padding(.horizontal, 14).frame(minHeight: 50)
                            Divider().padding(.leading, 14)
                        }
                        Toggle("Terrain relief", isOn: $settings.terrain)
                            .padding(.horizontal, 14).frame(minHeight: 50)
                        Divider().padding(.leading, 14)
                        Toggle("Transit stops", isOn: $settings.transitLayer)
                            .padding(.horizontal, 14).frame(minHeight: 50)
                            .accessibilityIdentifier("transitLayerToggle")
                        if settings.style != .satellite {
                            Divider().padding(.leading, 14)
                            Toggle("Points of Interest", isOn: $settings.showPOIs)
                                .padding(.horizontal, 14).frame(minHeight: 50)
                        }
                        if settings.style == .standard {
                            Divider().padding(.leading, 14)
                            Toggle("Muted map", isOn: $settings.mutedMap)
                                .padding(.horizontal, 14).frame(minHeight: 50)
                        }
                        if let navigation {
                            @Bindable var navigation = navigation
                            Divider().padding(.leading, 14)
                            Toggle("Radar layer", isOn: Binding(
                                get: { navigation.road.radarMapEnabled },
                                set: { enabled in
                                    if enabled && !navigation.road.enabled {
                                        showRadarConsent = true
                                    } else {
                                        navigation.road.radarMapEnabled = enabled
                                    }
                                }
                            ))
                            .padding(.horizontal, 14).frame(minHeight: 50)
                            .accessibilityIdentifier("radarLayerToggle")
                            if navigation.road.radarMapEnabled && !navigation.road.enabled {
                                Text("OpenStreetMap radar data consent is required. Open Radar settings to allow it.")
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 14)
                                    .padding(.bottom, 8)
                            }
                            if navigation.road.camerasEnabled {
                                Divider().padding(.leading, 14)
                                Toggle("Show mapped camera markers", isOn: $navigation.road.showCameraMarkers)
                                    .padding(.horizontal, 14).frame(minHeight: 50)
                            }
                        }
                    }
                    .font(.subheadline.weight(.semibold))
                    .novaGlassCard(radius: 20)

                    Text("Traffic, relief and 3D imagery depend on Apple Maps coverage.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(NovaLayout.gutter)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .alert("Radar map data", isPresented: $showRadarConsent) {
            Button("Allow OpenStreetMap radar data") {
                navigation?.road.enabled = true
                navigation?.road.radarMapEnabled = true
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Nova Maps sends a small map area to the OpenStreetMap Overpass service. No route geometry, sampled route points or account data are sent.")
        }
    }
}

private struct AdvancedRoutingSettingsView: View {
    @State private var selectedProvider: RoutingProviderKind = RoutingSettingsStore.preferredProvider()
    @State private var fallbackEnabled: Bool = RoutingSettingsStore.fallbackEnabled()

    var body: some View {
        Form {
            Section("Primary provider (driving, walking, cycling)") {
                Picker("Routing provider", selection: $selectedProvider) {
                    ForEach(RoutingProviderKind.selectableForNavigation, id: \.self) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .onChange(of: selectedProvider) { _, newValue in
                    RoutingSettingsStore.setPreferredProvider(newValue)
                }
                Text("Automatic uses Apple Maps for driving and walking, Valhalla (OpenStreetMap) for cycling, and Transitous for public transit.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if selectedProvider == .osrm {
                    Text("OSRM supports driving only. Walking and cycling require an eligible fallback provider.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            Section("Roundabout guidance") {
                Text(roundaboutCapabilityText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LabeledContent("Structured exit counts",
                               value: selectedProvider.capabilities.roundaboutExitCounts
                                   ? String(localized: "Available")
                                   : String(localized: "Not provided"))
            }
            Section("Lane guidance") {
                Text(laneCapabilityText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LabeledContent("Native provider lanes") { Text(nativeLaneValue) }
                LabeledContent("Independent OSM lanes") { Text(independentLaneValue) }
                Text("Native lane availability is route- and deployment-dependent. A route without lanes is not a provider failure.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Reliability") {
                Toggle("Automatic fallback routing", isOn: $fallbackEnabled)
                    .onChange(of: fallbackEnabled) { _, newValue in
                        RoutingSettingsStore.setFallbackEnabled(newValue)
                    }
                Text("When the primary provider is unavailable or does not support the travel mode, Nova Maps can try an eligible provider and shows which provider supplied each route section.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Public transit") {
                LabeledContent("Transit provider", value: "Transitous (MOTIS)")
            }
        }
        .navigationTitle("Routing provider")
    }

    private var roundaboutCapabilityText: LocalizedStringKey {
        switch selectedProvider {
        case .apple:
            return "Apple Maps supplies the localized driving instruction but no structured roundabout exit field. Nova Maps reads a verified ordinal only from that instruction and leaves the number blank when no reliable ordinal exists."
        case .valhalla, .osrm:
            return "Valhalla and OSRM can supply structured roundabout exit counts. Nova Maps also verifies the exit against independent OpenStreetMap topology when cached road data is available."
        case .automatic:
            return "Driving and walking default to Apple Maps, where exit numbers come from the localized instruction. Independent routes can use structured provider counts and verified OpenStreetMap topology."
        case .transitous:
            return "Public transit does not use roundabout exit numbers."
        }
    }

    private var laneCapabilityText: LocalizedStringKey {
        switch selectedProvider {
        case .apple:
            return "Apple MKDirections does not expose structured lane guidance. Nova Maps never associates Apple route geometry or step text with external OSM lanes. A mapped current-road layout may appear in Road Intelligence details, but it is not a route-specific recommendation."
        case .valhalla:
            return "Valhalla is requested with native turn lanes. When the deployment returns the documented lanes array, Nova Maps uses active lanes as preferred and valid lanes as recommended. When native lanes are absent, authorized OpenStreetMap lane topology is associated only after the approach and departure roads are verified."
        case .osrm:
            return "OSRM can return lane indications and valid lanes at the maneuver intersection. Nova Maps preserves provider-valid lanes and can supplement them with verified independent OpenStreetMap topology."
        case .automatic:
            return "Lane support depends on the provider selected for the route. Apple routes use Apple guidance only. Valhalla and OSRM routes may use native lanes and verified independent OpenStreetMap topology."
        case .transitous:
            return "Public transit does not use lane guidance."
        }
    }

    private var nativeLaneValue: String {
        switch selectedProvider {
        case .apple: return String(localized: "Not provided")
        case .valhalla: return String(localized: "When returned by the deployment")
        case .osrm: return String(localized: "Indications and valid lanes")
        case .automatic: return String(localized: "Provider-dependent")
        case .transitous: return String(localized: "Not applicable")
        }
    }

    private var independentLaneValue: String {
        switch selectedProvider {
        case .apple: return String(localized: "Not associated with Apple routes")
        case .valhalla, .osrm, .automatic: return String(localized: "Verified association only")
        case .transitous: return String(localized: "Not applicable")
        }
    }
}

@MainActor
private struct TrafficSettingsView: View {
    @Bindable var settings: MapSettings
    @State private var tomtomEnabled: Bool = TrafficAPIKeyStore.isTomTomEnabled()
    @State private var tomtomKeyInput: String = TrafficAPIKeyStore.loadTomTomKey() ?? ""
    @State private var keySavedNotice = false

    private var activeProviderSummary: LocalizedStringKey {
        if tomtomEnabled {
            return "TomTom Traffic (User Key) + Open Regional Feeds"
        }
        if settings.appleNativeTrafficFallback {
            return "Apple Native Translucent Fallback + Open Regional Feeds"
        }
        return "Open Regional Feeds only (no global segment feed)"
    }

    var body: some View {
        Form {
            Section("Active and planned route") {
                Toggle("Integrate traffic into active route", isOn: $settings.integrateTrafficIntoRoute)
                Toggle("Apple Native Traffic fallback", isOn: $settings.appleNativeTrafficFallback)
                    .accessibilityIdentifier("appleTrafficFallbackToggle")
                Toggle("Show traffic incidents", isOn: $settings.showTrafficIncidents)
                Toggle("Show traffic delays", isOn: $settings.showTrafficDelays)
                Text("Driving routes render as a solid blue line by default. Structured per-segment traffic colors the full route width independently of surrounding roads. Enabling Apple Native Traffic fallback switches uncovered driving routes to a continuous translucent blue fill so native MapKit traffic can show through (MapKit also shows traffic on surrounding roads in this mode).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Surrounding roads") {
                Toggle("Surrounding roads traffic", isOn: $settings.traffic)
                Text("Controls traffic visibility on roads outside your active route.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Segment data status") {
                LabeledContent("Active provider") {
                    Text(activeProviderSummary)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.trailing)
                }
                LabeledContent("Structured segment data") {
                    Text(LocalizedStringKey(tomtomEnabled ? "Configured (global)" : "Regional open data only"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(tomtomEnabled ? NovaPalette.positive : NovaPalette.warning)
                }
                Text("Apple MapKit does not expose public per-segment traffic arrays. Open keyless feeds (such as German Autobahn GmbH) cover supported motorways only. Nova Maps never invents congestion segments.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Optional TomTom API key") {
                Toggle("Enable TomTom live traffic", isOn: $tomtomEnabled)
                    .onChange(of: tomtomEnabled) { _, newValue in
                        if newValue && tomtomKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            tomtomEnabled = false
                            return
                        }
                        if newValue {
                            _ = TrafficAPIKeyStore.saveTomTomKey(tomtomKeyInput)
                        }
                        TrafficAPIKeyStore.setTomTomEnabled(newValue)
                        Task { await GlobalTrafficCoordinator.shared.invalidateAll() }
                    }
                SecureField("TomTom Developer API key", text: $tomtomKeyInput)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack {
                    Button("Save key") {
                        let saved = TrafficAPIKeyStore.saveTomTomKey(tomtomKeyInput)
                        keySavedNotice = saved
                        if saved {
                            tomtomEnabled = true
                            TrafficAPIKeyStore.setTomTomEnabled(true)
                            Task { await GlobalTrafficCoordinator.shared.invalidateAll() }
                        }
                    }
                    .disabled(tomtomKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Spacer()
                    if TrafficAPIKeyStore.loadTomTomKey() != nil {
                        Button("Remove key", role: .destructive) {
                            TrafficAPIKeyStore.deleteTomTomKey()
                            TrafficAPIKeyStore.setTomTomEnabled(false)
                            tomtomKeyInput = ""
                            tomtomEnabled = false
                            keySavedNotice = false
                            Task { await GlobalTrafficCoordinator.shared.invalidateAll() }
                        }
                    }
                }
                if keySavedNotice {
                    Text("API key stored securely in Keychain.")
                        .font(.caption)
                        .foregroundStyle(NovaPalette.positive)
                }
                Text("Optional and disabled by default. Stored locally in iOS Keychain. Requires your own TomTom Developer key (© TomTom attribution).")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Traffic")
    }
}

@MainActor
private struct DataProvidersSettingsView: View {
    @Bindable var settings: MapSettings
    private var tracker = OpenDataRequestTracker.shared

    var body: some View {
        Form {
            Section("Search provider") {
                Picker("Search provider", selection: $settings.searchProvider) {
                    ForEach(PlaceProviderPreference.allCases, id: \.self) { option in
                        Text(option.title).tag(option)
                    }
                }
                Text(settings.searchProvider.subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Points of Interest") {
                Picker("POI provider", selection: $settings.poiProvider) {
                    ForEach(POIProviderMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            }

            Section("Place enrichment") {
                Toggle("OpenStreetMap details for Photon places", isOn: $settings.externalPlaceEnrichmentEnabled)
                    .accessibilityIdentifier("externalPlaceEnrichment")
                Text("Off by default. When enabled, opening a Photon result with a verified OpenStreetMap object ID loads that exact object's opening hours, phone, website, amenities and verified Wikimedia/Wikidata imagery. Apple places are never matched by name or proximity, and no request is made until you open a detail.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Text("Only fields present on the exact OSM object are shown. Missing or deleted objects simply leave the section unavailable. © OpenStreetMap contributors (ODbL); Wikimedia attribution is shown per image.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Map basemap") {
                LabeledContent("Active basemap", value: "Apple MapKit")
                Text("Apple MapKit is used as the default basemap. No paid services or API keys are required.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Zero-cost open data usage") {
                Toggle("Low-data mode", isOn: $settings.lowDataMode)
                LabeledContent("Photon requests", value: "\(tracker.photonRequests)")
                LabeledContent("OpenStreetMap requests", value: "\(tracker.overpassRequests)")
                LabeledContent("Wikimedia & Wikidata requests", value: "\(tracker.wikimediaRequests)")
                LabeledContent("Cache hits", value: "\(tracker.cacheHits)")
                Button("Reset counters", role: .destructive) {
                    tracker.resetCounts()
                }
                .disabled(tracker.totalRequests == 0 && tracker.cacheHits == 0)
            }

            Section("Attribution") {
                Text("Apple Maps · © OpenStreetMap contributors (ODbL) · Photon by Komoot · Wikimedia Commons · Wikidata (CC0) · Transitous")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Data providers")
    }
}

@MainActor
private struct MapOrientationSettingsView: View {
    @Bindable var settings: MapSettings

    var body: some View {
        Form {
            Section("Default orientation by mode") {
                Picker("Map browsing", selection: $settings.browseOrientation) {
                    Text(MapOrientationMode.northUp.title).tag(MapOrientationMode.northUp)
                    Text(MapOrientationMode.headingUp.title).tag(MapOrientationMode.headingUp)
                }
                Picker("Walking navigation", selection: $settings.walkingOrientation) {
                    Text(MapOrientationMode.northUp.title).tag(MapOrientationMode.northUp)
                    Text(MapOrientationMode.headingUp.title).tag(MapOrientationMode.headingUp)
                }
                Picker("Driving navigation", selection: $settings.drivingOrientation) {
                    Text(MapOrientationMode.courseUp.title).tag(MapOrientationMode.courseUp)
                    Text(MapOrientationMode.northUp.title).tag(MapOrientationMode.northUp)
                }
                Picker("Cycling navigation", selection: $settings.cyclingOrientation) {
                    Text(MapOrientationMode.courseUp.title).tag(MapOrientationMode.courseUp)
                    Text(MapOrientationMode.northUp.title).tag(MapOrientationMode.northUp)
                }
                Picker("Free Drive", selection: $settings.freeDriveOrientation) {
                    Text(MapOrientationMode.courseUp.title).tag(MapOrientationMode.courseUp)
                    Text(MapOrientationMode.northUp.title).tag(MapOrientationMode.northUp)
                }
            }
            Section {
                Text("You can switch orientation at any time with a single tap on the map compass button. In North Up mode, rotating your phone moves only the blue location heading cone, never the map.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Map orientation")
    }
}
