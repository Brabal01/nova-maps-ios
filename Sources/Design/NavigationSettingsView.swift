import SwiftUI

@MainActor
struct NavigationSettingsView: View {
    @Bindable var settings: NavigationSettings
    let appearance: MapSettings
    var road: NavigationRoadIntelligence? = nil
    var radar: RadarLayerStore? = nil
    var voiceOnly = false
    @State private var voices: [NavigationVoice.VoiceChoice] = []
    @AppStorage(TripHistoryStore.enabledKey) private var tripHistoryEnabled = false

    var body: some View {
        Form {
            Section("Guidance") {
                NavigationLink {
                    List(NavigationVoiceMode.allCases, id: \.self) { mode in
                        Button {
                            settings.value.voice = mode
                        } label: {
                            HStack {
                                Text(mode.label)
                                Spacer()
                                if mode == settings.value.voice {
                                    Image(systemName: "checkmark").accessibilityHidden(true)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .accessibilityAddTraits(mode == settings.value.voice ? .isSelected : [])
                        .accessibilityIdentifier("navigationVoice.\(mode.rawValue)")
                    }
                    .navigationTitle("Voice guidance")
                } label: {
                    LabeledContent {
                        Text(settings.value.voice.label)
                    } label: {
                        Text("Voice guidance")
                    }
                }
                .accessibilityValue(Text(settings.value.voice.label))
                .accessibilityIdentifier("navigationVoiceGuidance")
                Picker("Voice language", selection: $settings.value.language) {
                    ForEach(NavigationSettings.SpeechLanguage.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                Picker("System voice", selection: $settings.value.voiceIdentifier) {
                    Text("System").tag("")
                    ForEach(voices, id: \.identifier) { voice in
                        Text(voice.name).tag(voice.identifier)
                    }
                }
                Toggle("Lower other audio during prompts", isOn: $settings.value.duckAudio)
                Text("The voice reads the original Apple maneuver text. Voice selection does not translate it.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if !voiceOnly {
                if let road {
                    NavigationLink("Road intelligence") {
                        RoadIntelligenceSettingsView(settings: settings, road: road, radar: radar)
                    }
                    .accessibilityIdentifier("roadIntelligenceSettings")
                }
                Section("Navigation display") {
                    Picker("Presentation", selection: Binding(
                        get: { settings.value.resolvedPresentationMode },
                        set: { settings.value.presentationMode = $0 }
                    )) {
                        ForEach(NavigationSettings.NavigationPresentationMode.allCases, id: \.self) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .accessibilityIdentifier("navigationPresentationMode")
                    Text(settings.value.resolvedPresentationMode.subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    Text("Individual display toggles remain active within the selected mode. Important safety warnings stay available in every mode.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("Map and camera") {
                    Picker("Speed units", selection: $settings.value.speedUnits) {
                        ForEach(NavigationSettings.SpeedUnits.allCases, id: \.self) { Text($0.label).tag($0) }
                    }
                    Toggle("Start in 3D", isOn: $settings.value.startsIn3D)
                    Toggle("Automatic zoom", isOn: $settings.value.automaticZoom)
                    Toggle("Return to navigation camera", isOn: $settings.value.resumeCamera)
                    if settings.value.resumeCamera {
                        Stepper("Return after \(Int(settings.value.resumeSeconds)) seconds",
                                value: $settings.value.resumeSeconds, in: 6...30, step: 2)
                    }
                    @Bindable var appearance = appearance
                    Picker("Appearance", selection: $appearance.appearance) {
                        ForEach(Appearance.allCases, id: \.self) { Text($0.title).tag($0) }
                    }
                }
                Section("Trip history") {
                    Toggle("Save trip summaries", isOn: $tripHistoryEnabled)
                        .accessibilityIdentifier("tripHistoryEnabled")
                    Text("Optional and local-only. Summaries contain observed duration, distance and completed or skipped stops, never a continuous location trace.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Section("During guidance") {
                    Toggle("Continue automatically at stops", isOn: $settings.value.continueAtStops)
                    Toggle("Suggest faster routes", isOn: $settings.value.fasterRoutes)
                    if settings.value.fasterRoutes {
                        Stepper("Minimum saving \(Int(settings.value.fasterMinutes)) minutes",
                                value: $settings.value.fasterMinutes, in: 2...12)
                        Stepper("Check every \(Int(settings.value.alternativeInterval / 60)) minutes",
                                value: $settings.value.alternativeInterval, in: 120...600, step: 60)
                    }
                    Toggle("Suggest parking near destination", isOn: $settings.value.parking)
                    Toggle("Continue guidance in background", isOn: $settings.value.background)
                }
            }
        }
        .navigationTitle(LocalizedStringKey(voiceOnly ? "Voice and audio" : "Navigation settings"))
        .task(id: settings.value.language) {
            let language = settings.value.language
            voices = []
            let choices = await NavigationVoice.voiceChoices(language)
            if !Task.isCancelled, settings.value.language == language {
                voices = choices
            }
        }
        .onChange(of: settings.value.language) {
            settings.value.voiceIdentifier = ""
        }
    }
}

extension NavigationVoiceMode {
    var label: LocalizedStringKey {
        switch self {
        case .full: "All instructions"
        case .alerts: "Important alerts only"
        case .muted: "Silent"
        }
    }
}

private extension NavigationSettings.SpeechLanguage {
    var label: LocalizedStringKey {
        switch self {
        case .automatic: "System"
        case .czech: "Czech"
        case .english: "English"
        }
    }
}

private extension NavigationSettings.SpeedUnits {
    var label: LocalizedStringKey {
        switch self {
        case .automatic: "System"
        case .kilometers: "Kilometers per hour"
        case .miles: "Miles per hour"
        }
    }
}
