import SwiftUI

struct RoadSpeedSign: View {
    let value: Int
    let unit: String
    @ScaledMetric(relativeTo: .title3) private var diameter: CGFloat = 42

    var body: some View {
        VStack(spacing: 2) {
            Text(value.formatted(.number.grouping(.never)))
                .font(.system(.title3, design: .rounded).bold().monospacedDigit())
                .foregroundStyle(.black)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .padding(4)
                .frame(width: diameter, height: diameter)
                .background(.white, in: Circle())
                .overlay(Circle().strokeBorder(.red, lineWidth: 3))
            Text(verbatim: unit).font(.caption2.weight(.semibold))
        }
        .padding(4)
        .novaSurface(radius: 14)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Posted speed limit"))
        .accessibilityValue(Text(verbatim: "\(value) \(unit)"))
        .accessibilityIdentifier("roadSpeedLimit")
    }
}

struct RoadContextView: View {
    let info: RoadDrivingInfo
    let options: NavigationSettings.RoadValues
    let units: DistanceUnits
    let locale: Locale

    private var hasDetails: Bool {
        options.showRoadName && info.roadName != nil || options.showStructures && info.structure != nil ||
            options.showLimit && info.limit?.numeric != nil || options.warnOverspeed && info.overspeed ||
            options.showToll && info.toll || options.upcomingLimit && info.upcoming != nil
    }

    var body: some View {
        if hasDetails {
            VStack(alignment: .leading, spacing: 3) {
                if options.showRoadName, let name = info.roadName {
                    Text(verbatim: name).font(.caption.weight(.semibold)).lineLimit(1)
                        .accessibilityIdentifier("roadCurrentName")
                }
                if options.showStructures, let structure = info.structure {
                    Label(LocalizedStringKey(structure == .tunnel ? "Tunnel" : "Bridge"), systemImage: structure == .tunnel ? "car.tunnel" : "road.lanes")
                        .font(.caption.weight(.medium))
                }
                if options.showToll && info.toll {
                    Label("Toll road", systemImage: "exclamationmark.circle").font(.caption.weight(.medium))
                }
                if options.upcomingLimit, let next = info.upcoming, let limit = next.limit.numeric {
                    let distance = units.format(meters: (next.distance / 10).rounded() * 10, locale: locale)
                    Label("\(limit.value) \(limit.symbol) in \(distance)", systemImage: "arrow.up")
                        .font(.caption.weight(.medium)).accessibilityIdentifier("roadUpcomingLimit")
                }
                OSMAttribution().font(.caption2).foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .frame(maxWidth: 210, alignment: .leading)
            .fixedSize(horizontal: true, vertical: false)
            .novaSurface(radius: 12)
        }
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
                Toggle("Show upcoming limit in Free Drive", isOn: $settings.road.upcomingLimit)
            }
            Section("Current road") {
                Toggle("Show road name or number", isOn: $settings.road.showRoadName)
                Toggle("Show tunnels and bridges", isOn: $settings.road.showStructures)
                Toggle("Show toll roads", isOn: $settings.road.showToll)
            }
            Section("Road data and diagnostics") {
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
