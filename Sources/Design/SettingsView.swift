import SwiftUI

@MainActor
struct SettingsView: View {
    @Bindable var settings: MapSettings
    let library: LocalLibrary
    @Bindable var routes: RouteLibrary
    let navigation: NavigationSettings
    let road: NavigationRoadIntelligence
    let radar: RadarLayerStore
    let session: NavigationSession
    let log: NavigationEventLog
    let search: SearchEngine
    let onSimulation: (RouteMode) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var preferredProvider: RoutingProviderKind = RoutingSettingsStore.preferredProvider()
    @State private var confirmingReset = false
    @State private var transitFavorites = FavoriteTransitStopStore()

    private var versionText: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "9"
        return "\(version) (\(build))"
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    heroHeader
                    appearanceCard

                    sectionGroup("Map and appearance") {
                        NavigationLink {
                            LayersView(settings: settings, embedded: true, navigation: navigation)
                        } label: {
                            dashboardRow("Map layers", icon: "square.3.layers.3d", tint: .blue,
                                         value: Text(settings.style.title))
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            Form {
                                Picker("Distance units", selection: $settings.units) {
                                    ForEach(DistanceUnits.allCases, id: \.self) { Text($0.title).tag($0) }
                                }
                            }
                            .navigationTitle("Distance units")
                        } label: {
                            dashboardRow("Distance units", icon: "ruler", tint: .orange,
                                         value: Text(settings.units.title))
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            MapOrientationSettingsView(settings: settings)
                        } label: {
                            dashboardRow("Map orientation", icon: "safari.fill", tint: .indigo,
                                         value: Text(settings.walkingOrientation.title))
                        }
                        Divider().padding(.leading, 56)
                        HStack(spacing: 12) {
                            iconBadge("iphone.radiowaves.left.and.right", tint: .teal)
                            Toggle("Haptic feedback", isOn: $settings.haptics)
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                    }

                    sectionGroup("Navigation") {
                        NavigationLink {
                            NavigationSettingsView(settings: navigation, appearance: settings, road: road, radar: radar)
                        } label: {
                            dashboardRow("Navigation settings", icon: "location.north.circle.fill", tint: .blue,
                                         value: Text(navigation.value.startsIn3D ? "3D" : "2D"))
                        }
                    }

                    sectionGroup("Voice and audio") {
                        NavigationLink {
                            NavigationSettingsView(settings: navigation, appearance: settings, voiceOnly: true)
                        } label: {
                            dashboardRow("Voice and audio", icon: "speaker.wave.2.fill", tint: .purple,
                                         value: Text(navigation.value.voice.label))
                        }
                    }

                    sectionGroup("Road intelligence") {
                        NavigationLink {
                            RoadIntelligenceSettingsView(settings: navigation, road: road, radar: radar)
                        } label: {
                            dashboardRow("Road intelligence", icon: "road.lanes", tint: .cyan,
                                         value: Text(LocalizedStringKey(navigation.road.enabled ? "On" : "Off")))
                        }
                        .accessibilityIdentifier("roadIntelligenceSettings")
                    }

                    sectionGroup("Radar warnings") {
                        NavigationLink {
                            RadarSettingsView(settings: navigation, road: road, radar: radar,
                                              session: session, units: settings.units)
                        } label: {
                            dashboardRow("Radar map and alerts", icon: "camera.fill", tint: .orange,
                                         value: Text(LocalizedStringKey(navigation.road.radarMapEnabled ? "On" : "Off")))
                        }
                        .accessibilityIdentifier("radarSettingsLink")
                    }

                    sectionGroup("Public transport") {
                        HStack(spacing: 12) {
                            iconBadge("tram.fill", tint: .teal)
                            Toggle("Transit stops", isOn: $settings.transitLayer)
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            TransitFavoritesView(favorites: transitFavorites)
                        } label: {
                            dashboardRow("Favorite transit stops", icon: "tram.fill", tint: .teal,
                                         value: Text(verbatim: "\(transitFavorites.stops.count)"))
                        }
                        .accessibilityIdentifier("transitFavorites")
                    }

                    sectionGroup("Routing providers") {
                        NavigationLink {
                            AdvancedRoutingSettingsView()
                        } label: {
                            dashboardRow("Routing provider", icon: "network", tint: .indigo,
                                         value: Text(preferredProvider.shortName))
                        }
                        Divider().padding(.leading, 56)
                        NavigationLink {
                            Form {
                                Toggle("Avoid highways", isOn: $routes.preferences.avoidHighways)
                                Toggle("Avoid tolls", isOn: $routes.preferences.avoidTolls)
                                Toggle("Avoid ferries", isOn: $routes.preferences.avoidFerries)
                            }
                            .navigationTitle("Default route preferences")
                        } label: {
                            dashboardRow("Default route preferences", icon: "point.topleft.down.to.point.bottomright.curvepath",
                                         tint: .teal, value: Text(avoidSummaryText))
                        }
                    }

                    sectionGroup("Traffic") {
                        NavigationLink {
                            TrafficSettingsView(settings: settings)
                        } label: {
                            dashboardRow("Traffic display", icon: "car.2.fill", tint: .orange,
                                         value: Text(LocalizedStringKey(settings.integrateTrafficIntoRoute ? "Route active" : "Off")))
                        }
                        .accessibilityIdentifier("trafficSettingsLink")
                    }

                    sectionGroup("Data providers") {
                        NavigationLink {
                            DataProvidersSettingsView(settings: settings)
                        } label: {
                            dashboardRow("Search and POI data", icon: "magnifyingglass.circle.fill", tint: .blue,
                                         value: Text(settings.searchProvider.title))
                        }
                        .accessibilityIdentifier("dataProvidersSettingsLink")
                    }

                    sectionGroup("Saved data and privacy") {
                        HStack(spacing: 12) {
                            iconBadge("clock.arrow.circlepath", tint: .blue)
                            Toggle("Keep route history", isOn: $routes.historyEnabled)
                                .font(.subheadline.weight(.semibold))
                        }
                        .padding(.horizontal, 14)
                        .frame(minHeight: 52)
                        Divider().padding(.leading, 56)
                        Button(role: .destructive) {
                            library.clearHistory()
                        } label: {
                            HStack(spacing: 12) {
                                iconBadge("trash.fill", tint: .red)
                                Text("Clear search history")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(library.history.isEmpty ? Color.secondary : NovaPalette.critical)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(library.history.isEmpty)
                    }

                    sectionGroup("Advanced diagnostics") {
                        NavigationLink {
                            NavigationDiagnosticsView(log: log, settings: settings, navigation: navigation, road: road,
                                                      session: session,
                                                      search: search, onSimulation: onSimulation)
                        } label: {
                            dashboardRow("Diagnostics", icon: "testtube.2", tint: .secondary, value: nil)
                        }
                        .accessibilityIdentifier("openDiagnostics")
                        Divider().padding(.leading, 56)
                        Button(role: .destructive) {
                            confirmingReset = true
                        } label: {
                            HStack(spacing: 12) {
                                iconBadge("arrow.counterclockwise", tint: .red)
                                Text("Reset to defaults")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(NovaPalette.critical)
                                Spacer()
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 52)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("resetSettingsButton")
                    }

                    Text("Saved places and search history stay in this app’s local storage.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                }
                .padding(.horizontal, NovaLayout.gutter)
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .accessibilityIdentifier("settingsScroll")
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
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
        }
        .tint(NovaPalette.accent)
    }

    private var avoidSummaryText: LocalizedStringKey {
        if routes.preferences.avoidHighways || routes.preferences.avoidTolls || routes.preferences.avoidFerries {
            return "Avoid (active)"
        }
        return "Off"
    }

    private var heroHeader: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(NovaPalette.accentGradient)
                    .frame(width: 56, height: 56)
                    .shadow(color: NovaPalette.accent.opacity(0.32), radius: 10, y: 4)
                Image(systemName: "location.north.fill")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
            }
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 8) {
                    Text("Nova Maps")
                        .font(.title3.weight(.bold))
                    Text("v\(versionText)")
                        .font(.caption2.weight(.bold).monospacedDigit())
                        .foregroundStyle(NovaPalette.accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(NovaPalette.accent.opacity(0.14), in: Capsule())
                }
                Text("MapKit · \(preferredProvider.shortName) · Transitous")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
        .novaGlassCard(radius: 22)
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Appearance")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)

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
                                .foregroundStyle(selected ? NovaPalette.accent : Color.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity)
                        .novaGlassCard(radius: 16, highlighted: selected)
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
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 4)
            }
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
            .foregroundStyle(selected ? Color.white : tint)
            .frame(width: 32, height: 32)
            .background(selected ? tint : tint.opacity(0.14), in: Circle())
    }

    private func sectionGroup<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .textCase(.uppercase)
                .padding(.horizontal, 4)
            VStack(spacing: 0) {
                content()
            }
            .novaGlassCard(radius: 20)
        }
    }

    private func dashboardRow(_ title: LocalizedStringKey, icon: String, tint: Color, value: Text?) -> some View {
        HStack(spacing: 12) {
            iconBadge(icon, tint: tint)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
            Spacer(minLength: 6)
            if let value {
                value
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Image(systemName: "chevron.right")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.tertiary)
        }
        .padding(.horizontal, 14)
        .frame(minHeight: 52)
        .contentShape(Rectangle())
    }

    private func iconBadge(_ icon: String, tint: Color) -> some View {
        Image(systemName: icon)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.white)
            .frame(width: 32, height: 32)
            .background(tint.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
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
                LabeledContent("Google Places") {
                    Text("Experimental")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(NovaPalette.warning)
                }
                Text("Google Places is an experimental, independently selectable provider. It uses the public Google Maps place search with no account, API key or billing, never bypasses consent or access controls, and falls back to Apple + Photon whenever Google is unavailable. Place details, opening hours, contact information and photographs are shown only when Google returned them in that public response; review text is not available there and is never simulated.")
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
