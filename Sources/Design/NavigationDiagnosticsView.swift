import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct NavigationDiagnosticsView: View {
    @Bindable var log: NavigationEventLog
    var settings: MapSettings? = nil
    let navigation: NavigationSettings
    let road: NavigationRoadIntelligence
    let search: SearchEngine
    let onSimulation: (RouteMode) -> Void
    @State private var document: Report?
    @State private var exporting = false
    @State private var exportFailed = false

    var body: some View {
        Form {
            #if DEBUG
            Section("Navigation simulation") {
                Button("Simulate driving") { onSimulation(.driving) }
                    .accessibilityIdentifier("openNavigationSimulation")
                Button("Simulate walking") { onSimulation(.walking) }
                    .accessibilityIdentifier("openWalkingSimulation")
                if let settings {
                    @Bindable var settings = settings
                    Toggle("Demo traffic preview", isOn: $settings.debugTrafficPreview)
                        .accessibilityIdentifier("debugTrafficPreviewToggle")
                }
            }
            #endif

            Section("Navigation diagnostics") {
                Toggle("Record guidance diagnostics", isOn: $log.enabled)
                    .accessibilityIdentifier("recordGuidanceDiagnostics")
                Toggle("Show live diagnostics overlay", isOn: $log.showLiveOverlay)
                    .accessibilityIdentifier("showLiveDiagnosticsOverlay")
                Text("The report stays on this device until you export it. It contains technical events and GPS quality categories.")
                    .font(.footnote)
                Button("Export navigation report") {
                    do {
                        document = Report(data: try log.export(roadObjects: road.objectDiagnostics))
                        exporting = true
                    } catch { exportFailed = true }
                }
                .disabled(log.entries.isEmpty && log.renderDiagnostics.activeOverlayCount == 0 &&
                          log.lastRoundabout == nil && road.objectDiagnostics.phase == .waiting)
                Button("Clear recorded events", role: .destructive) { log.clear() }
                    .disabled(log.entries.isEmpty)
            }

            Section("Search provider") {
                if let settings {
                    LabeledContent("Search provider") { Text(settings.searchProvider.title) }
                }
                LabeledContent("Google Places") { Text("Unavailable") }
                LabeledContent("Last search results", value: search.places.count.formatted())
                let providers = Set(search.places.map(\.provider))
                if !providers.isEmpty {
                    LabeledContent("Result providers", value: providers.map(\.displayName).sorted().joined(separator: ", "))
                }
                if settings?.searchProvider == .photonOSM, providers == [.appleMaps] {
                    LabeledContent("Provider fallback", value: PlaceProviderKind.appleMaps.displayName)
                }
                if case .failed = search.state {
                    Text("Search request failed").foregroundStyle(.secondary)
                }
            }

            Section("Road intelligence") {
                let objects = road.objectDiagnostics
                LabeledContent("Use OpenStreetMap road data") {
                    Text(LocalizedStringKey(navigation.road.enabled ? "On" : "Off"))
                }
                LabeledContent("Road object status") { Text(roadObjectStatus) }
                if let status = objects.httpStatus {
                    LabeledContent("Provider HTTP status", value: status.formatted(.number.grouping(.never)))
                }
                LabeledContent("Road data query version", value: objects.queryVersion.formatted())
                LabeledContent("Road graph nodes", value: objects.nodes.formatted())
                LabeledContent("Loaded traffic signals", value: objects.signals.formatted())
                LabeledContent("Loaded stop signs", value: objects.stops.formatted())
                LabeledContent("Loaded railway crossings", value: objects.crossings.formatted())
                LabeledContent("Matched road objects", value: objects.matched.formatted())
                LabeledContent("Road object map annotations", value: log.renderDiagnostics.roadObjectAnnotationCount.formatted())
            }

            if let roundabout = log.lastRoundabout {
                Section("Last roundabout") {
                    LabeledContent("Roundabout exit") {
                        Text(roundabout.exit.map { $0.formatted() } ?? "—")
                    }
                    LabeledContent("Exit evidence") { Text(roundaboutEvidence(roundabout)) }
                }
            }

            if let traffic = log.lastTraffic {
                Section("Route traffic") {
                    LabeledContent("Active provider", value: traffic.provider)
                    LabeledContent("Traffic availability", value: traffic.availability.title)
                    if let coverage = traffic.coverage {
                        LabeledContent("Measured route coverage", value: coverage.formatted(.percent.precision(.fractionLength(0))))
                    }
                    LabeledContent("Received traffic observations", value: traffic.received.formatted())
                    LabeledContent("Matched traffic segments", value: traffic.matched.formatted())
                    if let observedAt = traffic.observedAt {
                        LabeledContent("Traffic observation time") { Text(observedAt, style: .relative) }
                    }
                    if let reason = traffic.reason {
                        LabeledContent("Traffic data reason") { Text(trafficReason(reason)) }
                    }
                    LabeledContent("Apple Native Traffic fallback") {
                        Text(LocalizedStringKey(traffic.showsAppleFallback ? "On" : "Off"))
                    }
                }
            }

            Section("Route rendering diagnostics") {
                let rd = log.renderDiagnostics
                LabeledContent("Render state", value: rd.renderState)
                LabeledContent("Active provider", value: rd.activeProvider)
                LabeledContent("Geometry points", value: "\(rd.geometryPointCount)")
                LabeledContent("Active overlays", value: "\(rd.activeOverlayCount) / \(rd.registeredOverlayCount)")
                LabeledContent("Renderers created", value: "\(rd.renderersCreated)")
                LabeledContent("Missing renderer hits", value: "\(rd.missingRendererHits)")
                LabeledContent("Invalid geometry segments", value: "\(rd.invalidGeometrySegments)")
                LabeledContent("Overlay desync repairs", value: "\(rd.desyncRepairs)")
                LabeledContent("Traffic render state", value: rd.trafficRenderState)
                LabeledContent("Traffic segments", value: "\(rd.trafficSegmentCount)")
                LabeledContent("Traffic source", value: rd.trafficSource)
                if let removal = rd.lastRemovalReason {
                    LabeledContent("Last removal reason", value: removal)
                }
                if let replacement = rd.lastReplacementReason {
                    LabeledContent("Last replacement reason", value: replacement)
                }
            }
        }
        .navigationTitle("Diagnostics")
        .fileExporter(isPresented: $exporting, document: document, contentType: .json, defaultFilename: "NovaMaps-Navigation") { result in
            if case .failure = result { exportFailed = true }
        }
        .alert("Unable to export the navigation report", isPresented: $exportFailed) {
            Button("OK", role: .cancel) {}
        }
    }

    private func trafficReason(_ reason: RouteTrafficSnapshot.Unavailability) -> LocalizedStringKey {
        switch reason {
        case .appleMapOnly: "Apple provides map-layer traffic here"
        case .noAdapter: "No eligible traffic provider"
        case .providerFailure: "Traffic provider request failed"
        case .noMatchingFlow: "No measured traffic matched this route"
        }
    }

    private func roundaboutEvidence(_ roundabout: NavigationEventLog.RoundaboutObservation) -> LocalizedStringKey {
        guard roundabout.exit != nil else {
            return roundabout.routingSource == .appleDirections ? "Provider supplied no exit number" : "Exit topology unconfirmed"
        }
        switch roundabout.source {
        case .providerStructured: return "Structured routing data"
        case .textOnly, .textAndGeometry: return "Routing instruction"
        case .topologyVerified: return "Verified road topology"
        }
    }

    private var roadObjectStatus: LocalizedStringKey {
        switch road.objectDiagnostics.phase {
        case .waiting: "Waiting for a driving location"
        case .gpsRejected: "Driving location is old or imprecise"
        case .loading: "Loading road data"
        case .loadFailed: "Road data unavailable"
        case .roadUnmatched: "Road loaded, driving direction unconfirmed"
        case .matched: "Driving road matched"
        }
    }

    private struct Report: FileDocument {
        static let readableContentTypes: [UTType] = [.json]
        let data: Data
        init(data: Data) { self.data = data }
        init(configuration: ReadConfiguration) throws {
            guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
            self.data = data
        }
        func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
            FileWrapper(regularFileWithContents: data)
        }
    }
}
