import SwiftUI

struct SettingsView: View {
    @Bindable var settings: MapSettings
    let library: LocalLibrary
    @Bindable var routes: RouteLibrary
    let navigation: NavigationSettings
    let road: NavigationRoadIntelligence
    let log: NavigationEventLog
    let onSimulation: (RouteMode) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Map and appearance") {
                    NavigationLink {
                        LayersView(settings: settings, embedded: true, navigation: navigation)
                    } label: {
                        settingsRow("Map layers", icon: "square.3.layers.3d", tint: .blue)
                    }
                    NavigationLink {
                        Form {
                            Picker("Appearance", selection: $settings.appearance) {
                                ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                            .accessibilityIdentifier("appearancePicker")
                            if settings.appearance == .scheduled {
                                Text("Dark mode runs from 19:00 until 07:00 local time.").font(.footnote)
                            }
                            Toggle("Haptic feedback", isOn: $settings.haptics)
                        }
                        .navigationTitle("Appearance")
                    } label: {
                        settingsRow("Appearance", icon: "circle.lefthalf.filled", tint: .indigo)
                    }
                }
                Section("Routes and navigation") {
                    NavigationLink {
                        NavigationSettingsView(settings: navigation, appearance: settings, road: road)
                    } label: {
                        settingsRow("Navigation settings", icon: "location.north.circle", tint: .blue)
                    }
                    NavigationLink {
                        RoadIntelligenceSettingsView(settings: navigation, road: road)
                    } label: {
                        settingsRow("Road intelligence", icon: "road.lanes", tint: .blue)
                    }
                    .accessibilityIdentifier("roadIntelligenceSettings")
                    NavigationLink {
                        Form {
                            Toggle("Avoid highways", isOn: $routes.preferences.avoidHighways)
                            Toggle("Avoid tolls", isOn: $routes.preferences.avoidTolls)
                        }
                        .navigationTitle("Default route preferences")
                    } label: {
                        settingsRow("Default route preferences", icon: "point.topleft.down.to.point.bottomright.curvepath", tint: .teal)
                    }
                    NavigationLink {
                        NavigationSettingsView(settings: navigation, appearance: settings, voiceOnly: true)
                    } label: {
                        settingsRow("Voice and audio", icon: "speaker.wave.2", tint: .purple)
                    }
                    NavigationLink {
                        Form {
                            Picker("Distance units", selection: $settings.units) {
                                ForEach(DistanceUnits.allCases, id: \.self) { Text($0.title).tag($0) }
                            }
                        }
                        .navigationTitle("Distance units")
                    } label: {
                        settingsRow("Distance units", icon: "ruler", tint: .orange)
                    }
                }
                Section("Privacy") {
                    Toggle("Keep route history", isOn: $routes.historyEnabled)
                    Button("Clear search history", role: .destructive) { library.clearHistory() }
                        .disabled(library.history.isEmpty)
                    Text("Saved places and search history stay in this app’s local storage.")
                        .font(.footnote)
                }
                Section("Advanced") {
                    NavigationLink {
                        AdvancedRoutingSettingsView()
                    } label: {
                        settingsRow("Routing provider", icon: "network", tint: .indigo)
                    }
                    NavigationLink {
                        NavigationDiagnosticsView(log: log, onSimulation: onSimulation)
                    } label: {
                        settingsRow("Diagnostics", icon: "testtube.2", tint: .secondary)
                    }
                    .accessibilityIdentifier("openDiagnostics")
                }
                Section("About Nova Maps") {
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                       let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                        LabeledContent("Version", value: "\(version) (\(build))")
                    }
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(NovaPalette.accent)
    }

    private func settingsRow(_ title: LocalizedStringKey, icon: String, tint: Color) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 30, height: 30)
                .background(tint.opacity(0.13), in: Circle())
        }
        .frame(minHeight: 34)
    }
}

struct LayersView: View {
    @Bindable var settings: MapSettings
    var showsTrafficControl = true
    var embedded = false
    var navigation: NavigationSettings?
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
        Form {
            Section("Map style") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 8)], spacing: 8) {
                    ForEach(MapStyle.allCases, id: \.self) { style in
                        let selected = settings.style == style
                        Button {
                            settings.style = style
                        } label: {
                            VStack(spacing: 8) {
                                Image(systemName: style.symbol).font(.title2)
                                Text(style.title).font(.caption.weight(.semibold))
                                Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                    .font(.caption)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(selected ? NovaPalette.accent.opacity(0.12) : NovaPalette.inset,
                                        in: RoundedRectangle(cornerRadius: NovaLayout.radius))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(style.title))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                        .accessibilityIdentifier("mapStyle.\(style.rawValue)")
                    }
                }
                .listRowInsets(EdgeInsets(top: 8, leading: 8, bottom: 8, trailing: 8))
            }
            Section("Overlays and elevation") {
                if showsTrafficControl { Toggle("Traffic", isOn: $settings.traffic) }
                Toggle("Terrain relief", isOn: $settings.terrain)
                Text("Traffic, relief and 3D imagery depend on Apple Maps coverage.")
                    .font(.footnote)
            }
            if let navigation, navigation.road.camerasEnabled {
                Section("Road intelligence") {
                    @Bindable var navigation = navigation
                    Toggle("Show mapped camera markers", isOn: $navigation.road.showCameraMarkers)
                }
            }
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
            }
            Section("Reliability") {
                Toggle("Automatic fallback routing", isOn: $fallbackEnabled)
                    .onChange(of: fallbackEnabled) { _, newValue in
                        RoutingSettingsStore.setFallbackEnabled(newValue)
                    }
                Text("If the primary provider fails or is throttled, Nova Maps automatically calculates a complete route using an alternative provider without mixing geometries.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Public transit") {
                LabeledContent("Transit provider", value: "Transitous (MOTIS)")
            }
        }
        .navigationTitle("Routing provider")
    }
}
