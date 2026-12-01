import SwiftUI

struct SettingsView: View {
    @Bindable var settings: MapSettings
    let library: LocalLibrary
    let navigation: NavigationSettings
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                NavigationLink("Navigation settings") {
                    NavigationSettingsView(settings: navigation, appearance: settings)
                }
                Section("Display") {
                    Picker("Appearance", selection: $settings.appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    if settings.appearance == .scheduled {
                        Text("Dark mode runs from 19:00 until 07:00 local time.").font(.footnote)
                    }
                    Picker("Distance units", selection: $settings.units) {
                        ForEach(DistanceUnits.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                    Toggle("Haptic feedback", isOn: $settings.haptics)
                }
                Section("Privacy") {
                    Button("Clear search history", role: .destructive) { library.clearHistory() }
                        .disabled(library.history.isEmpty)
                    Text("Saved places and search history stay in this app’s local storage.")
                        .font(.footnote)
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
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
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
                            .frame(minHeight: 34)
                        }
                        .accessibilityAddTraits(settings.style == style ? .isSelected : [])
                    }
                }
                Section("Overlays and elevation") {
                    Toggle("Traffic", isOn: $settings.traffic)
                    Toggle("Terrain relief", isOn: $settings.terrain)
                    Text("Traffic, relief and 3D imagery depend on Apple Maps coverage.")
                        .font(.footnote)
                }
            }
            .navigationTitle("Map layers")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .tint(NovaPalette.accent)
        .presentationDetents([.medium, .large])
    }
}
