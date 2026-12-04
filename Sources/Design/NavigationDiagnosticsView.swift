import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct NavigationDiagnosticsView: View {
    @Bindable var log: NavigationEventLog
    var settings: MapSettings? = nil
    let navigation: NavigationSettings
    let road: NavigationRoadIntelligence
    let session: NavigationSession
    let search: SearchEngine
    let onSimulation: (RouteMode) -> Void
    @State private var document: Report?
    @State private var exporting = false
    @State private var exportFailed = false

    private var thermalText: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return String(localized: "Nominal")
        case .fair: return String(localized: "Fair")
        case .serious: return String(localized: "Serious")
        case .critical: return String(localized: "Critical")
        @unknown default: return String(localized: "Unknown")
        }
    }

    private var backgroundServiceText: String {
        guard session.guided else { return String(localized: "Not required") }
        guard navigation.value.background else { return String(localized: "Disabled") }
        return session.locationUpdatesActive ? String(localized: "Active") : String(localized: "Waiting")
    }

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

            Section("Runtime") {
                LabeledContent("Execution", value: session.state.rawValue)
                LabeledContent("Guidance", value: session.guided
                               ? String(localized: "Active") : String(localized: "Inactive"))
                LabeledContent("Background preference", value: navigation.value.background
                               ? String(localized: "On") : String(localized: "Off"))
                LabeledContent("Background service", value: backgroundServiceText)
                LabeledContent("Location", value: session.locationStatusText)
                if let age = session.lastFixAgeText {
                    LabeledContent("Last accepted fix", value: age)
                }
                LabeledContent("Routing provider", value: session.activeProvider.shortName)
                LabeledContent("Resource policy", value: session.resourceProfile.title)
                LabeledContent("Thermal state", value: thermalText)
                LabeledContent("Low Power Mode", value: ProcessInfo.processInfo.isLowPowerModeEnabled
                               ? String(localized: "On") : String(localized: "Off"))
                LabeledContent("Memory pressure", value: session.memoryPressureActive
                               ? String(localized: "Observed") : String(localized: "None"))
                LabeledContent("Recovery read", value: session.store.lastReadOutcome.rawValue)
                LabeledContent("Live Activities", value: String(localized: "Deferred to V11"))
                Text("Capabilities are reported as available, active or deferred. A preference being on does not by itself prove that iOS keeps the process alive.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section("Navigation diagnostics") {
                Toggle("Record guidance diagnostics", isOn: $log.enabled)
                    .accessibilityIdentifier("recordGuidanceDiagnostics")
                Toggle("Show live diagnostics overlay", isOn: $log.showLiveOverlay)
                    .accessibilityIdentifier("showLiveDiagnosticsOverlay")
                Text("The report stays on this device until you export it. It contains technical events and GPS quality categories.")
                    .font(.footnote)
                Button("Export navigation report") {
                    do {
                        document = Report(data: try log.export(roadObjects: road.objectDiagnostics,
                                                               searchDiagnostics: search.diagnostics))
                        exporting = true
                    } catch { exportFailed = true }
                }
                .disabled(log.entries.isEmpty && log.renderDiagnostics.activeOverlayCount == 0 &&
                          log.lastRoundabout == nil && road.objectDiagnostics.phase == .waiting)
                Button("Clear recorded events", role: .destructive) { log.clear() }
                    .disabled(log.entries.isEmpty)
            }

            Section("Search diagnostics") {
                let sd = search.diagnostics
                if let settings {
                    LabeledContent("Search provider") { Text(settings.searchProvider.title) }
                }
                let google = GooglePlacesStatusStore.shared
                LabeledContent("Google Places", value: googleStatusLabel(google.state))
                if let outcome = google.lastOutcome {
                    LabeledContent("Google outcome", value: outcome)
                }
                LabeledContent("Google records / converted",
                               value: "\(google.resultCount.formatted()) / \(google.convertedCount.formatted())")
                if let fallback = google.fallbackProvider {
                    LabeledContent("Google fallback", value: fallback)
                }
                LabeledContent("Google requests", value: google.diagnostics.searchRequests.formatted())
                LabeledContent("Google successes", value: google.diagnostics.searchSuccesses.formatted())
                LabeledContent("Google empty responses", value: google.diagnostics.searchEmpty.formatted())
                LabeledContent("Google restricted", value: google.diagnostics.searchRestricted.formatted())
                LabeledContent("Google transport failures", value: google.diagnostics.transportFailures.formatted())
                if google.diagnostics.photoRequests > 0 {
                    LabeledContent("Google photos",
                                   value: "\(google.diagnostics.photoSuccesses)/\(google.diagnostics.photoRequests) ok, \(google.photoCount) loaded")
                }
                if let reason = google.diagnostics.detailsUnavailableReason {
                    LabeledContent("Google detail limit", value: reason)
                }
                if let intent = sd.intent {
                    LabeledContent("Search intent", value: intent.rawValue)
                }
                if let entry = sd.entryPoint {
                    LabeledContent("Search entry point", value: entry.displayName)
                }
                if let action = sd.action {
                    LabeledContent("Search action", value: action.rawValue)
                }
                if let category = sd.committedCategory {
                    LabeledContent("Committed category", value: category)
                }
                LabeledContent("Request generation", value: sd.generation.formatted())
                LabeledContent("Autocomplete cancellations", value: sd.autocompleteCancelled.formatted())
                LabeledContent("Request state", value: sd.requestState)
                LabeledContent("Raw search results", value: sd.rawResultCount.formatted())
                LabeledContent("Last search results", value: sd.uniqueResultCount.formatted())
                LabeledContent("Category-eligible results", value: sd.categoryFilteredCount.formatted())
                LabeledContent("Local relevant results", value: sd.locallyRelevantCount.formatted())
                LabeledContent("Rejected distant results", value: sd.rejectedDistantCount.formatted())
                LabeledContent("Viewport camera targets", value: sd.cameraTargetCount.formatted())
                LabeledContent("Visible map markers", value: sd.visibleMarkerCount.formatted())
                LabeledContent("Filtered outliers", value: sd.filteredOutlierCount.formatted())
                LabeledContent("Camera strategy", value: sd.cameraStrategy.rawValue)
                LabeledContent("Zoom change reason", value: sd.zoomReason)
                if !sd.returnedProviders.isEmpty {
                    LabeledContent("Result providers", value: sd.returnedProviders.joined(separator: ", "))
                }
                if let fallback = sd.activeFallback {
                    LabeledContent("Provider fallback", value: fallback)
                }
                if let ms = sd.processingDurationMs {
                    LabeledContent("Processing time", value: "\(ms) ms")
                }
                LabeledContent("Search cache entries", value: sd.cacheEntryCount.formatted())
                if case .failed = search.state {
                    Text("Search request failed").foregroundStyle(.secondary)
                }
            }

            Section("Runtime stability") {
                let health = log.runtimeHealth
                LabeledContent("App version", value: "\(health.version) (\(health.build))")
                LabeledContent("Current screen", value: health.currentScreen)
                LabeledContent("Active subsystem", value: health.activeSubsystem)
                LabeledContent("Active overlays", value: log.renderDiagnostics.activeOverlayCount.formatted())
                LabeledContent("Map annotations", value: health.mapAnnotationCount.formatted())
                LabeledContent("Recorded transitions", value: health.recentTransitions.count.formatted())
                LabeledContent("Camera authority", value: health.cameraAuthority)
                LabeledContent("Camera reason", value: health.cameraReason)
                if let requested = health.cameraRequestedSpanMeters {
                    LabeledContent("Requested span", value: spanText(requested))
                }
                if let rendered = health.cameraRenderedSpanMeters {
                    LabeledContent("Rendered span", value: spanText(rendered))
                }
                if let lastError = health.lastErrorCode {
                    LabeledContent("Last error", value: lastError)
                }
            }

            Section("Crash breadcrumbs") {
                let previous = CrashBreadcrumbs.previousSession()
                LabeledContent("Previous launch", value: previous.first.map {
                    Date(timeIntervalSince1970: $0.at).formatted(date: .abbreviated, time: .shortened)
                } ?? "—")
                LabeledContent("Last recorded stage", value: previous.last?.stage ?? "—")
                if CrashBreadcrumbs.previousSessionEndedUnexpectedly() {
                    Label("Previous launch ended unexpectedly", systemImage: "exclamationmark.triangle")
                        .foregroundStyle(.orange)
                }
                if !previous.isEmpty {
                    Text(verbatim: previous.suffix(10).map(\.stage).joined(separator: " → "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Stage trail")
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
                LabeledContent("Loaded give-way signs", value: objects.giveWay.formatted())
                LabeledContent("Loaded railway crossings", value: objects.crossings.formatted())
                LabeledContent("Matched road objects", value: objects.matched.formatted())
                LabeledContent("Matched signals / stops / give-way / crossings",
                               value: "\(objects.matchedSignals) / \(objects.matchedStops) / \(objects.matchedGiveWay) / \(objects.matchedCrossings)")
                LabeledContent("Recently passed objects", value: objects.passed.formatted())
                LabeledContent("Road object map annotations", value: log.renderDiagnostics.roadObjectAnnotationCount.formatted())
                if let attributes = road.details?.attributes {
                    LabeledContent("Current road class", value: attributes.roadClass ?? "—")
                    LabeledContent("Surface", value: attributes.surface?.rawValue ?? "unknown")
                    LabeledContent("Access", value: attributes.access.rawValue)
                    LabeledContent("Toll attribute", value: attributes.toll.rawValue)
                    LabeledContent("Advisory limit") {
                        if let numeric = attributes.advisoryLimit?.numeric {
                            Text(verbatim: "\(numeric.value) \(numeric.symbol)")
                        } else {
                            Text(verbatim: "—")
                        }
                    }
                    LabeledContent("Layer / lanes",
                                   value: "\(attributes.layer.map { String($0) } ?? "—") / \(attributes.lanes.map { String($0) } ?? "—")")
                    LabeledContent("Verified restrictions", value: attributes.restrictions.count.formatted())
                    if let restriction = attributes.mostImportantRestriction {
                        LabeledContent("Primary restriction") {
                            Text(verbatim: "\(restriction.title) (\(restriction.raw))")
                        }
                    }
                }
            }

            Section("Lane guidance") {
                let lane = road.laneDiagnostics
                LabeledContent("Lane data requested") {
                    Text(LocalizedStringKey(lane.requested ? "Yes" : "No"))
                }
                LabeledContent("Active lane source", value: lane.source)
                LabeledContent("Evidence source kind", value: lane.sourceKind.displayName)
                LabeledContent("Independent OSM guidance") {
                    Text(verbatim: lane.sourceKind == .openStreetMap && lane.laneCount > 0
                         ? "Returned" : "Not returned")
                }
                LabeledContent("Valhalla native lanes", value: "Requested; deployment-dependent")
                LabeledContent("OSRM native lanes", value: "Per provider response")
                LabeledContent("Lanes / recommended / restricted",
                               value: "\(lane.laneCount) / \(lane.recommendedCount) / \(lane.restrictedCount)")
                if let window = lane.windowMeters {
                    LabeledContent("Lane display window",
                                   value: NavigationValueFormatter.distance(window, units: .system,
                                                                           locale: .current))
                }
                if let approach = lane.approachWayID {
                    LabeledContent("Approach way", value: String(approach))
                }
                if let departure = lane.departureWayID {
                    LabeledContent("Departure way", value: String(departure))
                }
                LabeledContent("Current-road layout") {
                    Text(LocalizedStringKey(lane.currentRoadLayout ? "Mapped layout only" : "No"))
                }
                if let context = lane.straightThroughContextID {
                    LabeledContent("Straight-through context", value: context)
                }
                if let distance = lane.straightThroughDistance {
                    LabeledContent("Straight-through distance",
                                   value: NavigationValueFormatter.distance(distance, units: .system,
                                                                           locale: .current))
                }
                LabeledContent("Unavailable reason", value: lane.rejectionReason ?? "—")
                LabeledContent("Apple route association", value: "Not permitted by data policy")
                LabeledContent("Independent OSM association", value: "Valhalla / OSRM only")
            }

            Section("Enforcement and cameras") {
                let enforcement = road.enforcementDiagnostics
                LabeledContent("Camera country", value: enforcement.country ?? "—")
                LabeledContent("Regional policy", value: enforcement.policy)
                LabeledContent("Verified sections", value: enforcement.sections.formatted())
                LabeledContent("Fixed / red-light / average",
                               value: "\(enforcement.fixed) / \(enforcement.redLight) / \(enforcement.average)")
                LabeledContent("Last camera approach", value: enforcement.lastCameraKind ?? "—")
                LabeledContent("Canonical alert store", value: enforcement.alertStoreCount.formatted())
                LabeledContent("Expired / duplicate alerts",
                               value: "\(enforcement.expiredAlerts) / \(enforcement.duplicateAlerts)")
                if let id = enforcement.activeAverageID {
                    LabeledContent("Active average section", value: String(id))
                    LabeledContent("Average measurement") {
                        Text(LocalizedStringKey(enforcement.activeAveragePartial ? "Partial measurement" : "Verified entry"))
                    }
                    LabeledContent("Measurement confidence",
                                   value: enforcement.activeAverageConfidence.formatted(.percent.precision(.fractionLength(0))))
                } else {
                    LabeledContent("Active average section", value: "—")
                }
            }

            Section("Road alert providers") {
                LabeledContent("OpenStreetMap enforcement") {
                    Text(verbatim: road.coverage == .available ? "Loaded for this tile" : "Not loaded")
                }
                LabeledContent("Waze") {
                    Text(verbatim: "Unavailable — no authorised keyless source")
                }
                LabeledContent("Reported mobile enforcement") {
                    Text(verbatim: "Unavailable — no authorised live source")
                }
                LabeledContent("Czech live incidents") {
                    Text(verbatim: "Unavailable — operator feed required")
                }
            }

            if let roundabout = log.lastRoundabout {
                Section("Last roundabout") {
                    LabeledContent("Roundabout exit") {
                        Text(roundabout.exit.map { $0.formatted() } ?? "-")
                    }
                    LabeledContent("Exit evidence") { Text(roundaboutEvidence(roundabout)) }
                    LabeledContent("Routing source", value: roundabout.routingSource.rawValue)
                    if let topology = roundabout.topologyAvailable {
                        LabeledContent("Topology",
                                       value: topology ? String(localized: "Available") : String(localized: "Unavailable"))
                    }
                    if let age = roundabout.topologyAgeSeconds {
                        LabeledContent("Topology age", value: "\(age) s")
                    }
                    if let candidates = roundabout.candidateExitCount {
                        LabeledContent("Usable exits found", value: candidates.formatted())
                    }
                    if let reason = roundabout.reason {
                        LabeledContent("Resolution", value: reason)
                    }
                }
            }

            let summary = log.roundaboutSummary
            if summary.detected > 0 {
                Section("Roundabout summary") {
                    LabeledContent("Detected", value: summary.detected.formatted())
                    LabeledContent("Verified exit", value: summary.verified.formatted())
                    LabeledContent("Provider ordinal", value: summary.providerOrdinal.formatted())
                    LabeledContent("Text ordinal", value: summary.textOrdinal.formatted())
                    LabeledContent("Topology ordinal", value: summary.topologyOrdinal.formatted())
                    LabeledContent("Unresolved", value: summary.unresolved.formatted())
                    LabeledContent("Last reason", value: summary.lastReason)
                }
            }

            if log.rerouteSummary.attempts > 0 || log.rerouteSummary.staleResponses > 0 {
                Section("Rerouting") {
                    let reroute = log.rerouteSummary
                    LabeledContent("Attempts", value: reroute.attempts.formatted())
                    LabeledContent("Installed", value: reroute.successes.formatted())
                    LabeledContent("Failures", value: reroute.failures.formatted())
                    LabeledContent("Cancelled", value: reroute.cancellations.formatted())
                    LabeledContent("Stale responses", value: reroute.staleResponses.formatted())
                    LabeledContent("Last reason", value: reroute.lastReason)
                    LabeledContent("Last outcome", value: reroute.lastOutcome)
                    if let latency = reroute.lastLatencySeconds {
                        LabeledContent("Last latency", value: latencyText(latency))
                    }
                    if let average = reroute.averageLatencySeconds {
                        LabeledContent("Average latency", value: latencyText(average))
                    }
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

    private func spanText(_ meters: Double) -> String {
        guard meters.isFinite, meters >= 0 else { return "—" }
        if meters >= 1_000 {
            return (meters / 1_000).formatted(.number.precision(.fractionLength(0...1))) + " km"
        }
        return meters.formatted(.number.precision(.fractionLength(0))) + " m"
    }

    private func latencyText(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "—" }
        return seconds < 10
            ? seconds.formatted(.number.precision(.fractionLength(1))) + " s"
            : seconds.formatted(.number.precision(.fractionLength(0))) + " s"
    }

    private func googleStatusLabel(_ state: GooglePlacesStatusStore.State) -> String {
        switch state {
        case .idle: return "Not used"
        case .selected: return "Selected"
        case .connecting: return "Connecting"
        case .active: return "Active"
        case .empty: return "No results"
        case .unsupported: return "Response unsupported"
        case .unavailable: return "Temporarily unavailable"
        case .restricted: return "Restricted"
        case .fallback: return "Apple + Photon fallback"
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
            switch roundabout.routingSource {
            case .appleDirections: return "Provider supplied no exit number"
            case .valhalla, .osrm: return "Independent topology unconfirmed"
            case .transitous, .fixture: return "No reliable exit evidence"
            }
        }
        switch roundabout.source {
        case .providerStructured: return "Structured routing data"
        case .textOnly, .textAndGeometry: return "Routing instruction"
        case .topologyVerified: return "Verified road topology"
        }
    }

    private var roadObjectStatus: LocalizedStringKey {
        switch road.objectDiagnostics.phase {
        case .disabled: "Road Intelligence is disabled"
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
