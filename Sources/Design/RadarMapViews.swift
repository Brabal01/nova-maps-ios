import AVFoundation
import SwiftUI
import UIKit

enum RadarMarkerStyle {
    static func tint(for kind: SpeedCameraEncounter.Kind) -> UIColor {
        switch kind {
        case .fixedSpeed: .systemOrange
        case .redLight: .systemRed
        case .averageSpeed: .systemPurple
        case .mobileEnforcement: .systemYellow
        case .combinedSpeedAndRedLight: .systemPink
        }
    }

    static func symbol(for marker: RadarEnforcementMarker) -> String {
        switch marker.role {
        case .sectionStart: return "arrow.down.to.line.compact"
        case .sectionEnd: return "flag.checkered"
        case .device:
            switch marker.kind {
            case .fixedSpeed: return "camera.fill"
            case .redLight: return "trafficlight"
            case .averageSpeed: return "gauge.with.dots.needle.50percent"
            case .mobileEnforcement: return "camera.metering.center.weighted"
            case .combinedSpeedAndRedLight: return "exclamationmark.camera.fill"
            }
        }
    }
}

/// Compact, non-blocking layer status. It is deliberately independent of the maneuver HUD.
struct RadarLayerStatusPill: View {
    let store: RadarLayerStore
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 6) {
                Image(systemName: "camera.fill")
                    .font(.caption.weight(.bold))
                Text(store.statusTitle)
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                if !store.visibleMarkers.isEmpty {
                    Text(store.visibleMarkers.count.formatted())
                        .font(.caption2.weight(.bold))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(.white.opacity(0.22), in: Capsule())
                }
                Text("© OSM")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .novaGlassPill()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Radar layer"))
        .accessibilityValue(Text(store.statusTitle))
        .accessibilityIdentifier("radarLayerStatus")
    }
}

struct RadarCameraDetailView: View {
    let marker: RadarEnforcementMarker
    @Environment(\.dismiss) private var dismiss

    private var isFixture: Bool {
        #if DEBUG
        marker.id.hasPrefix("fixture-radar-")
        #else
        false
        #endif
    }

    var body: some View {
        Form {
            Section {
                Label(marker.title, systemImage: RadarMarkerStyle.symbol(for: marker))
                    .font(.headline)
                if let limit = marker.limit?.numeric {
                    LabeledContent("Mapped speed limit") {
                        Text("\(limit.value) \(limit.symbol)")
                    }
                } else {
                    LabeledContent("Mapped speed limit", value: String(localized: "Unknown"))
                }
                if marker.isSectionBoundary {
                    LabeledContent("Section boundary",
                                   value: marker.role == .sectionStart
                                       ? String(localized: "Start")
                                       : String(localized: "End"))
                    if let length = marker.sectionLength, length > 0 {
                        LabeledContent("Mapped section length",
                                       value: String(localized: "\(Int(length.rounded())) m"))
                    }
                }
            } header: {
                Text("Camera")
            }

            Section("Direction and evidence") {
                if let degrees = marker.directionDegrees {
                    LabeledContent("Mapped direction", value: "\(Int(degrees.rounded()))°")
                } else if let raw = marker.directionRaw {
                    if raw.lowercased() == "both" {
                        LabeledContent("Mapped direction", value: String(localized: "Both directions mapped"))
                    } else {
                        LabeledContent("Mapped direction", value: raw)
                    }
                } else {
                    LabeledContent("Mapped direction", value: String(localized: "Unknown"))
                }
                Text("A mapped direction is source information. Nova Maps uses the independently matched road and travel direction before issuing a driving warning.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LabeledContent("Evidence", value: evidenceText)
            }

            Section("Source") {
                LabeledContent("Provider", value: isFixture
                               ? String(localized: "TEST FIXTURE") : String(localized: "OpenStreetMap"))
                LabeledContent("Object", value: "\(marker.osmType) \(marker.osmID)")
                if let relationID = marker.relationID {
                    LabeledContent("Enforcement relation", value: String(relationID))
                }
                if let updated = marker.sourceUpdatedAt {
                    LabeledContent("Data timestamp",
                                   value: updated.formatted(date: .abbreviated, time: .shortened))
                }
                if !isFixture {
                    Link(destination: osmURL) {
                        Label("OpenStreetMap object", systemImage: "arrow.up.right.square")
                    }
                }
                Text("Mapped data does not certify that equipment is active. Always follow the posted limit.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(NovaPalette.canvas)
        .navigationTitle(isFixture ? "TEST FIXTURE" : "Mapped camera")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .accessibilityIdentifier("radarCameraDetail")
    }

    private var evidenceText: String {
        switch marker.evidence {
        case .mappedNode: String(localized: "Standalone mapped node")
        case .enforcementRelation: String(localized: "Enforcement relation")
        case .relationDevice: String(localized: "Relation device")
        case .coincidentNodeAndRelation: String(localized: "Node and relation agree")
        case .sectionBoundary: String(localized: "Average-section boundary")
        }
    }

    private var osmURL: URL {
        let type = marker.osmType == "relation" ? "relation" : marker.osmType
        return URL(string: "https://www.openstreetmap.org/\(type)/\(marker.osmID)")!
    }
}

@MainActor
struct RadarSettingsView: View {
    @Bindable var settings: NavigationSettings
    let road: NavigationRoadIntelligence
    let radar: RadarLayerStore
    var session: NavigationSession? = nil
    var units: DistanceUnits = .system
    @State private var cachedBytes: Int?

    var body: some View {
        Form {
            Section("Radar map layer") {
                Toggle("Show radar layer on the map", isOn: $settings.road.radarMapEnabled)
                    .accessibilityIdentifier("radarMapEnabled")
                Text("Displays independently mapped cameras in browsing, route planning and driving. The layer does not need an active route.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if !settings.road.allowsRadarMapData {
                    Button {
                        settings.road.radarMapConsent = true
                        radar.configure(options: settings.road, hasConsent: true)
                    } label: {
                        Label("Allow OpenStreetMap radar data", systemImage: "hand.raised.fill")
                    }
                    .accessibilityIdentifier("radarConsent")
                    Text("Radar acquisition sends a small map area to the public Overpass service. No route geometry, sampled route points or account data are sent.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Button("Revoke radar map consent", role: .destructive) {
                        settings.road.radarMapConsent = false
                        radar.configure(options: settings.road, hasConsent: false)
                    }
                }
                LabeledContent("Layer status", value: radar.statusTitle)
                LabeledContent("Visible mapped cameras", value: radar.visibleMarkers.count.formatted())
                LabeledContent("Data source", value: radar.diagnostics.source)
                if let updated = radar.diagnostics.sourceUpdatedAt {
                    LabeledContent("Source data",
                                   value: updated.formatted(date: .abbreviated, time: .shortened))
                }
                Button {
                    radar.refresh()
                } label: {
                    Label("Refresh radar data", systemImage: "arrow.clockwise")
                }
                .disabled(!settings.road.allowsRadarMapData || !settings.road.radarMapEnabled)
            }

            Section("Camera categories") {
                Toggle("Fixed speed cameras", isOn: $settings.road.fixedCameras)
                    .accessibilityIdentifier("radarFixedCameras")
                Toggle("Red-light cameras", isOn: $settings.road.redLightCameras)
                Toggle("Average speed sections", isOn: $settings.road.averageSpeedZones)
                Toggle("Reported mobile enforcement", isOn: $settings.road.mobileCameras)
                    .disabled(true)
                    .accessibilityIdentifier("radarMobileCameras")
                Text("No authorised live mobile-enforcement source is available. The category is ready for a future provider and never shows invented reports.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Driving warnings") {
                Toggle("Show camera warning card", isOn: $settings.road.cameraVisual)
                if settings.road.averageSpeedZones {
                    Toggle("Show measured average speed", isOn: $settings.road.showAverageSpeed)
                }
                Toggle("Show camera markers during navigation", isOn: $settings.road.showCameraMarkers)
                Picker("Warning distance", selection: $settings.road.cameraWarningMode) {
                    ForEach(NavigationSettings.CameraWarningMode.allCases, id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
                if settings.road.cameraWarningMode == .adaptive {
                    Picker("Warning lead", selection: $settings.road.cameraWarningPreference) {
                        ForEach(NavigationSettings.CameraWarningPreference.allCases, id: \.self) { preference in
                            Text(preference.title).tag(preference)
                        }
                    }
                    Text("Adaptive uses about 10 seconds of travel, clamped to 150–600 m, then applies the selected lead. Average-section entry is warned slightly earlier. The final bound is 700 m.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    Stepper("Camera warning distance \(Int(settings.road.cameraDistance)) m",
                            value: $settings.road.cameraDistance, in: 75...300, step: 25)
                }
            }

            Section("Warning audio") {
                Toggle("Play camera warning tone", isOn: $settings.road.cameraSound)
                    .accessibilityIdentifier("radarCameraSound")
                Toggle("Speak camera warnings", isOn: $settings.road.cameraVoice)
                    .accessibilityIdentifier("radarCameraVoice")
                Button {
                    RadarTonePreview.play()
                } label: {
                    Label("Preview warning tone", systemImage: "speaker.wave.2.fill")
                }
                .accessibilityIdentifier("radarTonePreview")
                Text("Preview only. This plays the local warning tone once and does not change navigation audio.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Regional policy") {
                Text(JurisdictionPolicy.explanation(for: radar.diagnostics.country))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                LabeledContent("Confirmed region", value: radar.diagnostics.country ?? String(localized: "Unknown"))
            }

            Section("Diagnostics and attribution") {
                NavigationLink {
                    RadarDiagnosticsView(radar: radar, road: road, session: session)
                } label: {
                    Label("Radar diagnostics", systemImage: "stethoscope")
                }
                .accessibilityIdentifier("radarDiagnostics")
                LabeledContent("Radar cache",
                               value: ByteCountFormatter.string(fromByteCount: Int64(cachedBytes ?? radar.cachedBytes),
                                                               countStyle: .file))
                Button(role: .destructive) {
                    Task {
                        await radar.clearCache()
                        await radar.loadCacheBytes()
                        cachedBytes = radar.cachedBytes
                    }
                } label: {
                    Label("Clear radar cache", systemImage: "trash")
                }
                .disabled((cachedBytes ?? radar.cachedBytes) == 0)
                OSMAttribution()
            }
        }
        .scrollContentBackground(.hidden)
        .background(NovaPalette.canvas)
        .navigationTitle("Radar and road alerts")
        .task {
            radar.configure(options: settings.road, hasConsent: settings.road.allowsRadarMapData)
            await radar.loadCacheBytes()
            cachedBytes = radar.cachedBytes
        }
        .onChange(of: settings.road) { _, value in
            radar.configure(options: value, hasConsent: value.allowsRadarMapData)
        }
    }
}

@MainActor
struct RadarDiagnosticsView: View {
    let radar: RadarLayerStore
    let road: NavigationRoadIntelligence
    var session: NavigationSession? = nil

    var body: some View {
        Form {
            Section("Eligibility and consent") {
                LabeledContent("Radar layer", value: radar.isEnabled ? String(localized: "Enabled") : String(localized: "Off"))
                LabeledContent("OpenStreetMap consent", value: radar.hasConsent ? String(localized: "Granted") : String(localized: "Required"))
                LabeledContent("Country", value: radar.diagnostics.country ?? String(localized: "Unknown"))
                LabeledContent("Jurisdiction policy", value: policyText)
                LabeledContent("Layer state", value: radar.statusTitle)
            }
            Section("Acquisition") {
                LabeledContent("Phase", value: radar.diagnostics.phase)
                LabeledContent("Source", value: radar.diagnostics.source)
                LabeledContent("Received OSM objects", value: radar.diagnostics.receivedElements.formatted())
                LabeledContent("Parsed candidates", value: radar.diagnostics.parsedCandidates.formatted())
                LabeledContent("Deduplicated", value: radar.diagnostics.deduplicated.formatted())
                LabeledContent("Rejected", value: radar.diagnostics.rejected.formatted())
                LabeledContent("Visible markers", value: radar.visibleMarkers.count.formatted())
                LabeledContent("Last request", value: dateText(radar.diagnostics.lastRequestAt))
                LabeledContent("Source timestamp", value: dateText(radar.diagnostics.sourceUpdatedAt))
                LabeledContent("Last error", value: radar.diagnostics.lastError ?? String(localized: "None"))
            }
            Section("Road matching and warnings") {
                LabeledContent("Road data phase", value: road.objectDiagnostics.phase.rawValue)
                LabeledContent("Verified sections", value: road.enforcementDiagnostics.sections.formatted())
                LabeledContent("Mapped devices", value: road.enforcementDiagnostics.devices.formatted())
                LabeledContent("Standalone nodes", value: road.enforcementDiagnostics.standaloneDevices.formatted())
                LabeledContent("Relation devices", value: road.enforcementDiagnostics.relationDevices.formatted())
                LabeledContent("Navigation markers", value: road.enforcementDiagnostics.visibleMarkers.formatted())
                LabeledContent("Active average section",
                               value: road.enforcementDiagnostics.activeAverageID.map(String.init) ?? String(localized: "None"))
                LabeledContent("Average section partial",
                               value: road.enforcementDiagnostics.activeAveragePartial ? String(localized: "Yes") : String(localized: "No"))
            }
            if let session {
                Section("Last alert delivery") {
                    LabeledContent("Phase", value: session.radarDeliveryInfo.phase)
                    LabeledContent("Last event", value: session.radarDeliveryInfo.lastEvent)
                    LabeledContent("Last outcome", value: session.radarDeliveryInfo.lastOutcome)
                    LabeledContent("Last suppression", value: session.radarDeliveryInfo.lastSuppression ?? String(localized: "None"))
                    LabeledContent("Attempts", value: session.radarDeliveryInfo.attempts.formatted())
                    LabeledContent("Delivered", value: session.radarDeliveryInfo.delivered.formatted())
                    LabeledContent("Expired", value: session.radarDeliveryInfo.expired.formatted())
                }
            }
            Section("Privacy") {
                Text("This screen shows counts, policy and delivery states. It does not export coordinates, route geometry, location history or credentials.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Radar diagnostics")
    }

    private var policyText: String {
        switch JurisdictionPolicy.decision(in: radar.diagnostics.country) {
        case .allowed: String(localized: "Allowed")
        case .disabled: String(localized: "Disabled by regional policy")
        case .unknown: String(localized: "Needs a confirmed location")
        }
    }

    private func dateText(_ date: Date?) -> String {
        guard let date else { return String(localized: "None") }
        return date.formatted(date: .abbreviated, time: .shortened)
    }
}

@MainActor
enum RadarTonePreview {
    private static var player: AVAudioPlayer?

    static func play() {
        guard let url = Bundle.main.url(forResource: "RoadSpeedWarning", withExtension: "wav") else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .voicePrompt, options: [.mixWithOthers])
        try? session.setActive(true)
        player = try? AVAudioPlayer(contentsOf: url)
        player?.play()
    }
}
