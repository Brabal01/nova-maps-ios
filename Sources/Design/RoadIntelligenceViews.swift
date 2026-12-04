import Foundation
import SwiftUI

struct RoadSpeedSign: View {
    let value: Int
    let unit: String
    @ScaledMetric(relativeTo: .title3) private var diameter: CGFloat = 52

    var body: some View {
        ZStack {
            Circle()
                .fill(.white)
                .shadow(color: .black.opacity(0.24), radius: 8, y: 3)
            Circle()
                .strokeBorder(Color(red: 0.88, green: 0.11, blue: 0.14), lineWidth: 5)
            Text(value.formatted(.number.grouping(.never)))
                .font(.system(.title3, design: .rounded).weight(.black).monospacedDigit())
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(7)
        }
        .frame(width: diameter, height: diameter)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Posted speed limit"))
        .accessibilityValue(Text(verbatim: "\(value) \(unit)"))
        .accessibilityIdentifier("roadSpeedLimit")
    }
}

@MainActor
struct RoadContextView: View {
    let info: RoadDrivingInfo
    let options: NavigationSettings.RoadValues
    let units: DistanceUnits
    let locale: Locale
    let navigation: NavigationSettings
    var includeRoadName: Bool = true

    private var hasDetails: Bool {
        (includeRoadName && options.showRoadName && info.roadName != nil) ||
            (options.showStructures && info.structure != nil) ||
            (options.showToll && info.toll == .yes) ||
            (options.showRestrictions && info.attributes.mostImportantRestriction != nil) ||
            (options.showRestrictions && info.attributes.surface?.isUnpaved == true) ||
            (options.upcomingLimit && info.upcoming != nil)
    }

    private func restrictionText(_ restriction: RoadRestriction) -> String? {
        switch restriction.value {
        case let .meters(meters):
            return units.navigationDistance(meters: meters, locale: locale)
        case let .tonnes(tonnes):
            return String(format: "%.1f t", tonnes)
        case let .text(text):
            return text
        }
    }

    var body: some View {
        if hasDetails {
            VStack(alignment: .leading, spacing: 5) {
                if includeRoadName, options.showRoadName, let name = info.roadName {
                    Text(verbatim: name)
                        .font(.caption.weight(.bold))
                        .lineLimit(1)
                        .accessibilityIdentifier("roadCurrentName")
                }
                if options.showStructures, let structure = info.structure {
                    Label(LocalizedStringKey(structure == .tunnel ? "Tunnel" : "Bridge"),
                          systemImage: structure == .tunnel ? "car.tunnel" : "road.lanes")
                        .font(.caption.weight(.semibold))
                }
                if options.showToll && info.toll == .yes {
                    Label("Toll road", systemImage: "banknote")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                }
                if options.showRestrictions, let restriction = info.attributes.mostImportantRestriction,
                   let value = restrictionText(restriction) {
                    Label {
                        Text(verbatim: "\(restriction.title): \(value)")
                    } icon: {
                        Image(systemName: "exclamationmark.triangle.fill")
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
                    .lineLimit(2)
                    .accessibilityIdentifier("roadRestriction")
                }
                if options.showRestrictions, info.attributes.surface?.isUnpaved == true {
                    Label("Unpaved road", systemImage: "road.lanes")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                        .accessibilityIdentifier("roadSurface")
                }
                if options.upcomingLimit, let next = info.upcoming, let limit = next.limit.numeric {
                    let distance = units.navigationDistance(meters: next.distance, locale: locale)
                    Label("\(limit.value) \(limit.symbol) in \(distance)", systemImage: "arrow.up.circle.fill")
                        .font(.caption.weight(.bold))
                        .accessibilityIdentifier("roadUpcomingLimit")
                }
                OSMAttribution().font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 11)
            .padding(.vertical, 8)
            .frame(maxWidth: 224, alignment: .leading)
            .fixedSize(horizontal: true, vertical: false)
            .novaSurface(floatingControl: true, radius: 16)
        }
    }

}

@MainActor
struct RoadAlertCard: View {
    let info: RoadDrivingInfo
    let options: NavigationSettings.RoadValues
    let units: DistanceUnits
    let locale: Locale
    let speed: Double?
    let navigation: NavigationSettings

    private var camera: SpeedCameraEncounter? {
        guard options.cameraVisual, let camera = info.camera, options.cameraEnabled(camera.kind) else { return nil }
        return camera
    }

    private var average: AverageSpeedZoneTracker.Reading? {
        options.averageSpeedZones && options.cameraVisual && options.showAverageSpeed ? info.average : nil
    }

    var body: some View {
        if let camera {
            cameraCard(camera)
        } else if let average {
            averageCard(average)
        }
    }

    private func cameraCard(_ camera: SpeedCameraEncounter) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: camera.kind.symbol)
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(camera.kind == .redLight ? Color.red : Color.orange)
                .frame(width: 36, height: 36)
                .background((camera.kind == .redLight ? Color.red : Color.orange).opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: camera.kind.shortTitle)
                    .font(.subheadline.weight(.bold))
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(verbatim: units.navigationDistance(meters: camera.distance, locale: locale))
                    if let numeric = camera.limit?.numeric {
                        Text(verbatim: "Limit \(numeric.value) \(numeric.symbol)")
                    }
                    if let speed {
                        let display = navigation.speedPresentation(speed, locale: locale)
                        Text(verbatim: "\(display.amount) \(display.unit)")
                    }
                }
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(.secondary)
                Text("OpenStreetMap mapped data")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: 620, alignment: .leading)
        .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder((camera.kind == .redLight ? Color.red : Color.orange).opacity(0.42), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 7, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roadAlertCard")
    }

    private func averageCard(_ reading: AverageSpeedZoneTracker.Reading) -> some View {
        let current = speed.map { navigation.speedPresentation($0, locale: locale) }
        let mean = reading.meanSpeed.map { navigation.speedPresentation($0, locale: locale) }
        let averageText = mean.map { "\($0.amount) \($0.unit)" } ?? "—"
        return VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: SpeedCameraEncounter.Kind.averageSpeed.symbol)
                    .font(.system(size: 16, weight: .bold))
                    .foregroundStyle(NovaPalette.accent)
                Text("Average speed section")
                    .font(.subheadline.weight(.bold))
                if reading.isPartial {
                    Text("Partial measurement")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.orange)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Color.orange.opacity(0.14), in: Capsule())
                }
                Spacer(minLength: 0)
                if reading.confidence < 0.6 {
                    Text("Low confidence")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 10) {
                if let numeric = reading.limit?.numeric {
                    Text(verbatim: "Limit \(numeric.value) \(numeric.symbol)")
                }
                if let current {
                    Text(verbatim: "Now \(current.amount) \(current.unit)")
                }
                Text(verbatim: "Avg \(averageText)")
                Text(verbatim: "\(units.navigationDistance(meters: reading.remaining, locale: locale)) left")
            }
            .font(.caption.weight(.semibold).monospacedDigit())
            .foregroundStyle(.secondary)
            ProgressView(value: reading.progress)
                .tint(NovaPalette.accent)
                .accessibilityLabel("Section progress")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: 620, alignment: .leading)
        .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(NovaPalette.accent.opacity(0.42), lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.12), radius: 7, y: 3)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("roadAverageSectionHUD")
    }
}

struct OSMAttribution: View {
    var body: some View {
        Link("© OpenStreetMap contributors", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
            .accessibilityIdentifier("osmAttribution")
    }
}

@MainActor
struct RoadIntelligenceSettingsView: View {
    @Bindable var settings: NavigationSettings
    let road: NavigationRoadIntelligence
    @State private var bytes: Int?

    var body: some View {
        Form {
            Section {
                Toggle("Use OpenStreetMap road data", isOn: $settings.road.enabled)
                    .accessibilityIdentifier("roadDataEnabled")
                Text("Road data requests may reveal your approximate location to the OpenStreetMap Overpass service. Nova Maps sends a small geographic area.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Section("Speed") {
                Toggle("Show posted speed limit", isOn: $settings.road.showLimit)
                Toggle("Warn when exceeding the limit", isOn: $settings.road.warnOverspeed)
                if settings.road.warnOverspeed {
                    Stepper("Warning tolerance \(Int(settings.road.tolerance)) km/h",
                            value: $settings.road.tolerance, in: 0...15)
                    Toggle("Play warning sound", isOn: $settings.road.soundOverspeed)
                    Toggle("Speak speed warning", isOn: $settings.road.speakOverspeed)
                    Text("Tolerance affects when warnings begin. Always follow the posted limit.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                Toggle("Show upcoming speed limits", isOn: $settings.road.upcomingLimit)
            }
            Section("Enforcement cameras") {
                Toggle("Fixed speed cameras", isOn: $settings.road.fixedCameras)
                    .accessibilityIdentifier("roadFixedCameras")
                Toggle("Red-light cameras", isOn: $settings.road.redLightCameras)
                Toggle("Average speed zones", isOn: $settings.road.averageSpeedZones)
                Toggle("Reported mobile enforcement", isOn: $settings.road.mobileCameras)
                    .disabled(true)
                    .accessibilityIdentifier("roadMobileCameras")
                Text("No authorised live mobile-enforcement source is available in this build. The category is ready for a future provider and does not show invented reports.")
                    .font(.footnote).foregroundStyle(.secondary)
                if settings.road.camerasEnabled {
                    Toggle("Show camera alerts", isOn: $settings.road.cameraVisual)
                    if settings.road.averageSpeedZones {
                        Toggle("Show estimated average speed", isOn: $settings.road.showAverageSpeed)
                    }
                    Toggle("Play camera warning sound", isOn: $settings.road.cameraSound)
                    Toggle("Speak camera warnings", isOn: $settings.road.cameraVoice)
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
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Stepper("Camera warning distance \(Int(settings.road.cameraDistance)) m",
                                value: $settings.road.cameraDistance, in: 75...300, step: 25)
                    }
                }
                Text(verbatim: cameraPolicy).font(.footnote).foregroundStyle(.secondary)
            }
            Section("Current road") {
                Toggle("Show road name or number", isOn: $settings.road.showRoadName)
                Toggle("Advanced lane guidance", isOn: $settings.road.showLaneGuidance)
                if settings.road.showLaneGuidance {
                    Toggle("Lane voice", isOn: $settings.road.laneVoice)
                    Picker("Advance timing", selection: $settings.road.laneAdvanceTiming) {
                        ForEach(NavigationSettings.LaneAdvanceTiming.allCases, id: \.self) { timing in
                            Text(timing.title).tag(timing)
                        }
                    }
                    Toggle("Show mapped lane layout", isOn: $settings.road.showMappedLaneLayout)
                }
                Toggle("Show highway signboards", isOn: $settings.road.showHighwaySignboards)
                if settings.road.showLaneGuidance, settings.road.showMappedLaneLayout,
                   let layout = road.details?.lanes {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Mapped lane layout")
                            .font(.subheadline.weight(.semibold))
                        LaneGuidanceStripView(guidance: layout, onDarkBackground: false, compact: true)
                        Text("Mapped from OpenStreetMap for the current road only. This is layout information, not a turn recommendation.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityIdentifier("roadMappedLaneLayout")
                }
                Toggle("Show traffic signals", isOn: $settings.road.showTrafficSignals)
                Toggle("Show stop and give-way signs", isOn: $settings.road.showStopSigns)
                Toggle("Show railway crossings", isOn: $settings.road.showRailwayCrossings)
                Toggle("Show tunnels and bridges", isOn: $settings.road.showStructures)
                Toggle("Show toll roads", isOn: $settings.road.showToll)
                Toggle("Show height, weight and access restrictions", isOn: $settings.road.showRestrictions)
                Toggle("Show mapped camera markers", isOn: $settings.road.showCameraMarkers)
            }
            Section("Road fees") {
                NavigationLink {
                    RoadFeeCatalogView()
                } label: {
                    Label("Tolls and vignettes", systemImage: "eurosign.circle")
                }
                .accessibilityIdentifier("openRoadFeeCatalog")
                Text("Verified official-source information for Czechia, Slovakia, Austria, Germany, Poland and Hungary. No prices are stored.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Cache and attribution") {
                LabeledContent("Road data status") { Text(status) }
                if let bytes {
                    LabeledContent("Road data cache", value: ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file))
                }
                Button("Clear road data cache", role: .destructive) {
                    Task {
                        await road.clear()
                        bytes = await road.cacheBytes()
                    }
                }
                .disabled(bytes == nil || bytes == 0)
                OSMAttribution()
            }
        }
        .navigationTitle("Road intelligence")
        .task(id: road.coverage) { bytes = await road.cacheBytes() }
    }

    private var cameraPolicy: String {
        guard let country = road.cameraCountry, !country.isEmpty else {
            return String(localized: "Camera alerts need a confirmed location in a supported country.")
        }
        if JurisdictionPolicy.permitsMappedEnforcement(in: country) {
            return String(localized: "Mapped camera alerts are permitted here. Coverage varies and mapped data does not certify active equipment.") + " (\(country))"
        }
        return String(localized: "Camera alerts are disabled for this location by the regional policy.") + " (\(country))"
    }

    private var status: LocalizedStringKey {
        if !settings.road.enabled { return "Off" }
        switch road.coverage {
        case .idle: return "Waiting for a driving location"
        case .loading: return "Loading road data"
        case .available: return "Road data available"
        case .unavailable: return "Road data unavailable"
        case .stale: return "Road data out of date"
        }
    }
}
