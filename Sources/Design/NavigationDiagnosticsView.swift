import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct NavigationDiagnosticsView: View {
    @Bindable var log: NavigationEventLog
    var settings: MapSettings? = nil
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
                        document = Report(data: try log.export())
                        exporting = true
                    } catch { exportFailed = true }
                }
                .disabled(log.entries.isEmpty && log.renderDiagnostics.activeOverlayCount == 0)
                Button("Clear recorded events", role: .destructive) { log.clear() }
                    .disabled(log.entries.isEmpty)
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
