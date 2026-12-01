import SwiftUI

struct SettingsView: View {
    @Bindable var settings: MapSettings
    let library: LocalLibrary
    @Bindable var routes: RouteLibrary
    let navigation: NavigationSettings
    let onSimulation: (RouteMode) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Map and appearance") {
                    NavigationLink {
                        LayersView(settings: settings, embedded: true)
                    } label: {
                        Label("Map layers", systemImage: "square.2.layers.3d")
                    }
                    Picker("Appearance", selection: $settings.appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    .accessibilityIdentifier("appearancePicker")
                    if settings.appearance == .scheduled {
                        Text("Dark mode runs from 19:00 until 07:00 local time.").font(.footnote)
                    }
                    Picker("Distance units", selection: $settings.units) {
                        ForEach(DistanceUnits.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Toggle("Haptic feedback", isOn: $settings.haptics)
                }
                Section("Routes and navigation") {
                    NavigationLink {
                        NavigationSettingsView(settings: navigation, appearance: settings)
                    } label: {
                        Label("Navigation settings", systemImage: "location.north.circle")
                    }
                    NavigationLink("Default route preferences") {
                        Form {
                            Toggle("Avoid highways", isOn: $routes.preferences.avoidHighways)
                            Toggle("Avoid tolls", isOn: $routes.preferences.avoidTolls)
                        }
                        .navigationTitle("Default route preferences")
                    }
                }
                Section("Privacy") {
                    Toggle("Keep route history", isOn: $routes.historyEnabled)
                    Button("Clear search history", role: .destructive) { library.clearHistory() }
                        .disabled(library.history.isEmpty)
                    Text("Saved places and search history stay in this app’s local storage.")
                        .font(.footnote)
                }
                Section("About Nova Maps") {
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                       let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                        LabeledContent("Version", value: "\(version) (\(build))")
                    }
                    #if DEBUG
                    NavigationLink("Diagnostics") {
                        Form {
                            Section("Navigation simulation") {
                                Button("Simulate driving") { onSimulation(.driving) }
                                    .accessibilityIdentifier("openNavigationSimulation")
                                Button("Simulate walking") { onSimulation(.walking) }
                                    .accessibilityIdentifier("openWalkingSimulation")
                            }
                        }
                        .navigationTitle("Diagnostics")
                    }
                    .accessibilityIdentifier("openDiagnostics")
                    #endif
                }
            }
            .navigationTitle("Settings")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(NovaPalette.accent)
    }
}

struct LayersView: View {
    @Bindable var settings: MapSettings
    var showsTrafficControl = true
    var embedded = false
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
                ForEach(MapStyle.allCases, id: \.self) { style in
                    Button {
                        settings.style = style
                    } label: {
                        HStack {
                            Label(style.title, systemImage: style.symbol)
                            Spacer()
                            if settings.style == style { Image(systemName: "checkmark").accessibilityHidden(true) }
                        }
                        .novaHitTarget()
                    }
                    .accessibilityAddTraits(settings.style == style ? .isSelected : [])
                }
            }
            Section("Overlays and elevation") {
                if showsTrafficControl { Toggle("Traffic", isOn: $settings.traffic) }
                Toggle("Terrain relief", isOn: $settings.terrain)
                Text("Traffic, relief and 3D imagery depend on Apple Maps coverage.")
                    .font(.footnote)
            }
        }
    }
}
