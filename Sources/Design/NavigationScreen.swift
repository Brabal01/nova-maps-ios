import MapKit
import SwiftUI
import UIKit

@MainActor
struct NavigationScreen: View {
    private enum Camera { case following, manual, overview }
    private enum Sheet: String, Identifiable {
        case configuration, waypoints
        var id: String { rawValue }
    }

    let session: NavigationSession
    let mapSettings: MapSettings
    let favorites: [SavedPin]
    let offline: Bool
    let planWalk: (RouteWaypoint) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var map = MapEngine()
    @State private var camera: Camera = .following
    @State private var pitch = false
    @State private var fit: RouteCameraRequest?
    @State private var sheet: Sheet?
    @State private var recentre: Task<Void, Never>?
    @State private var drawing: RouteMapContent = RouteMapContent()
    @State private var drawnOffset: Double?
    @State private var traveledID = UUID()
    #if DEBUG
    @State private var simulator = NavigationSimulation()
    #endif

    var body: some View {
        MapCanvas(engine: map, settings: mapSettings, showLocation: false,
                  planningRoute: false, selectingRoutePoint: false, routeContent: drawing, routeCamera: fit,
                  awaitingRoutingFix: false, onRoutingFix: {}, onDrop: { _ in }, onFeature: { _ in },
                  onRouteTap: { _ in }, onRoutePlaceTap: { _ in }, onManualMapMove: {},
                  navigationActive: true, navigationFrame: cameraFrame, onNavigationGesture: gesture)
            .ignoresSafeArea(.container, edges: .horizontal)
            .overlay(alignment: .bottomTrailing) { mapControls.padding(.trailing, 12).padding(.bottom, 8) }
            .safeAreaInset(edge: .top, spacing: 0) { topPanel }
            .safeAreaInset(edge: .bottom, spacing: 0) { bottomPanel }
            .onAppear {
                pitch = session.mode == .driving && session.settings.value.startsIn3D
                camera = .following
                redraw(force: true)
            }
            .onChange(of: session.routeID) {
                redraw(force: true)
            }
            .onChange(of: session.geometryOffset) { redraw(force: false) }
            .onChange(of: session.offer?.route.id) { redraw(force: true) }
            .onChange(of: session.settings.value) { session.settingsChanged() }
            .onChange(of: scenePhase, initial: true) { _, value in
                session.setForeground(value != .background)
                if value == .active { redraw(force: true) }
            }
            .onDisappear {
                recentre?.cancel()
                #if DEBUG
                simulator.stop()
                #endif
            }
            .sheet(item: $sheet) { sheet in
                NavigationStack {
                    switch sheet {
                    case .configuration:
                        NavigationSettingsView(settings: session.settings, appearance: mapSettings)
                            .toolbar { dismissToolbar }
                    case .waypoints:
                        NavigationStopEditor(session: session, region: map.region, favorites: favorites)
                            .toolbar { dismissToolbar }
                    }
                }
            }
            #if DEBUG
            .task {
                if session.simulated { simulator.start(on: session) }
            }
            #endif
    }

    private var dismissToolbar: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { sheet = nil }
        }
    }

    private var cameraFrame: NavigationCameraFrame? {
        guard scenePhase == .active, let frame = session.frame else { return nil }
        return NavigationCameraFrame(point: frame.position, heading: frame.heading, speed: frame.speed,
                                     maneuverDistance: session.progress?.maneuverDistance, walking: session.mode == .walking,
                                     follows: camera == .following, pitch: pitch,
                                     autoZoom: session.settings.value.automaticZoom,
                                     fresh: ![.gpsUnavailable, .paused, .arrived].contains(session.state),
                                     renderMotion: scenePhase == .active)
    }

    private var topPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            if session.simulated {
                Label("SIMULATION", systemImage: "testtube.2")
                    .font(.subheadline.bold()).foregroundStyle(.white)
                    .padding(8)
                    .frame(maxWidth: .infinity)
                    .background(.red, in: RoundedRectangle(cornerRadius: 9))
                    .accessibilityIdentifier("navigationSimulationBanner")
            }
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: session.guided ? "location.north.circle.fill" : "car.circle.fill")
                    .font(.title2).foregroundStyle(.blue).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    if session.validInstructions, let progress = session.progress, let step = progress.current {
                        if let distance = progress.maneuverDistance {
                            Text(mapSettings.units.format(meters: distance, locale: locale)).font(.title2.bold())
                        }
                        Text(step.instruction).font(.headline)
                        if let next = progress.following {
                            Text("Then \(next.instruction)").font(.subheadline).foregroundStyle(.secondary)
                        }
                    } else {
                        Text(stateLabel).font(.headline)
                    }
                    if let message = session.message {
                        Text(message.label).font(.footnote).foregroundStyle(.secondary)
                    }
                    if session.state == .gpsUnavailable, let time = session.lastFixTime {
                        TimelineView(.periodic(from: .now, by: 2)) { context in
                            let seconds = max(0, Int(context.date.timeIntervalSince(time)))
                            Text("Last reliable fix \(seconds) seconds ago").font(.footnote)
                        }
                    }
                    if let reached = session.waypointReached, session.state != .arrived {
                        Text("Reached \(reached)").font(.footnote)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 17))
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("navigationInstruction")
        }
        .frame(maxWidth: 620)
        .padding(.horizontal, 12)
        .padding(.bottom, 4)
    }

    private var stateLabel: LocalizedStringKey {
        switch session.state {
        case .idle, .ended: return "Navigation"
        case .preparing: return "Finding your location"
        case .startMismatch: return "Start a route from here"
        case .navigating, .simulation:
            if session.needsRefresh { return "Route needs recalculation" }
            return session.progress?.reliable == true ? "Follow the route" : "Checking your position"
        case .recalculating: return "Recalculating route"
        case .gpsUnavailable: return "GPS unavailable"
        case .paused: return "Navigation paused"
        case .stoppedAtWaypoint: return "Stop reached"
        case .arrived: return "Destination reached"
        case .freeDrive: return "Free Drive"
        }
    }

    private var bottomPanel: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let progress = session.progress, session.state != .arrived && session.state != .paused {
                metrics(progress)
            }
            if session.state == .arrived, let destination = session.destination {
                Text(destination.title).font(.headline)
            }
            stateActions
            if !session.parkingResults.isEmpty && session.state == .navigating {
                Button("Parking near destination", systemImage: "parkingsign.circle") { sheet = .waypoints }
                    .frame(minHeight: 44)
            }
            if let offer = session.offer { offerView(offer) }

            HStack {
                Button("End", role: .destructive) { session.end() }
                    .buttonStyle(.bordered)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("endNavigation")
                Spacer()
                #if DEBUG
                if session.simulated { simulationControls }
                #endif
                options
            }
        }
        .frame(maxWidth: 620)
        .padding(.horizontal, 14)
        .padding(.top, 11)
        .padding(.bottom, 5)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: UnevenRoundedRectangle(topLeadingRadius: 23, topTrailingRadius: 23))
    }

    private func metrics(_ progress: NavigationProgress) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            timeline(progress)
            if progress.remainingStops > 0 {
                Text("Next stop \(progress.waypoint.title)").font(.footnote)
                Text(RouteText.duration(progress.waypointTime, locale: locale)).font(.caption).foregroundStyle(.secondary)
            }
            if offline || session.needsRefresh || !progress.reliable || session.state == .gpsUnavailable ||
                (session.etaSourceTime.map { Date().timeIntervalSince($0) > 900 } ?? false) {
                Text("Last estimate").font(.caption).foregroundStyle(.secondary)
            } else {
                Text("Estimated from route progress").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func timeline(_ progress: NavigationProgress) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 18) { timeValues(progress) }
            VStack(alignment: .leading, spacing: 3) { timeValues(progress) }
        }
        .font(.headline)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func timeValues(_ progress: NavigationProgress) -> some View {
        Text(RouteText.date(progress.eta, locale: locale)).accessibilityLabel("Estimated arrival")
            .accessibilityValue(Text(RouteText.date(progress.eta, locale: locale)))
        Text(RouteText.duration(progress.remainingTime, locale: locale))
        Text(mapSettings.units.format(meters: progress.remainingDistance, locale: locale))
    }

    @ViewBuilder
    private var stateActions: some View {
        if session.state == .startMismatch || session.needsRefresh && session.state == .navigating {
            Button("Recalculate from here", systemImage: "arrow.clockwise") { session.replanFromHere() }
                .buttonStyle(.borderedProminent)
                .disabled(session.simulated)
        }
        if session.state == .stoppedAtWaypoint {
            Button("Continue to next stop", action: session.continueFromWaypoint).buttonStyle(.borderedProminent)
        }
        if session.state == .paused {
            Button("Resume navigation", action: session.resume).buttonStyle(.borderedProminent)
        }
        if (session.message == .permission || session.message == .approximate),
           let url = URL(string: UIApplication.openSettingsURLString) {
            Link("Open Settings", destination: url)
        }
        if session.state == .arrived, let destination = session.originalDestination {
            Button("Plan a walk to destination", systemImage: "figure.walk") {
                session.end()
                planWalk(destination)
            }
            .buttonStyle(.borderedProminent)
        }
    }

    private func offerView(_ offer: NavigationOffer) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Save about \(RouteText.duration(offer.secondsSaved, locale: locale))").font(.headline)
            if abs(offer.distanceChange) > 25 {
                let difference = mapSettings.units.format(meters: abs(offer.distanceChange), locale: locale)
                if offer.distanceChange > 0 { Text("\(difference) farther") }
                else { Text("\(difference) shorter") }
            }
            if offer.route.tolls == .present { Text("Contains toll roads").font(.footnote) }
            else if offer.route.tolls == .absent { Text("No tolls reported by Apple").font(.footnote) }
            HStack {
                Button("Preview") { showOverview() }
                Button("Use route") { session.acceptOffer(); follow() }
                Button("Dismiss", action: session.rejectOffer)
            }
            .buttonStyle(.bordered)
        }
        .padding(8)
        .background(.blue.opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
    }

    private var options: some View {
        Menu {
            if session.state != .arrived && !session.simulated {
                Button(LocalizedStringKey(session.voicePaused ? "Resume voice" : "Pause voice"),
                       systemImage: "speaker.wave.2") {
                    session.pauseVoice()
                }
                Button("Repeat instruction", systemImage: "arrow.counterclockwise", action: session.repeatInstruction)
                    .disabled(!session.hasLastPrompt)
                if session.state != .paused && session.state != .stoppedAtWaypoint {
                    Button("Pause navigation", systemImage: "pause", action: session.pause)
                }
                if session.guided {
                    Button("Add stop", systemImage: "plus.circle") { sheet = .waypoints }
                        .disabled(!session.canModify || session.geometry == nil)
                    if session.remainingTargets.count > 1 {
                        Button("Skip next stop", systemImage: "forward.end", action: session.skipWaypoint)
                            .disabled(!session.canModify)
                    }
                    if session.mode == .driving {
                        Button("Check faster routes", systemImage: "point.topleft.down.to.point.bottomright.curvepath",
                               action: session.alternativePreview)
                            .disabled(session.state != .navigating || session.needsRefresh)
                    }
                    if !session.canModify { Text("Stop to change waypoints.") }
                }
            }
            Button("Navigation settings", systemImage: "gearshape") { sheet = .configuration }
        } label: {
            Label("Navigation options", systemImage: "ellipsis.circle")
                .labelStyle(.iconOnly)
                .font(.title2)
                .frame(width: 46, height: 46)
        }
        .accessibilityIdentifier("navigationOptions")
    }

    private var mapControls: some View {
        VStack(spacing: 7) {
            if session.mode == .driving, session.state != .arrived {
                Group {
                    if let speed = session.frame?.speed, session.state != .gpsUnavailable {
                        Text(session.settings.speed(speed, locale: locale)).monospacedDigit()
                    } else {
                        Text("Speed unavailable")
                    }
                }
                .font(.subheadline.bold())
                .padding(8)
                .background(.regularMaterial, in: Capsule())
                .accessibilityIdentifier("navigationSpeed")
            }
            Button(pitch ? "2D" : "3D") { pitch.toggle() }
                .font(.caption.bold())
                .frame(width: 45, height: 45)
                .background(.regularMaterial, in: Circle())
                .accessibilityIdentifier("navigationPitch")
            if session.geometry != nil {
                Button("Fit route on map", systemImage: "arrow.up.left.and.arrow.down.right", action: showOverview)
                    .labelStyle(.iconOnly)
                    .frame(width: 45, height: 45)
                    .background(.regularMaterial, in: Circle())
                    .accessibilityIdentifier("navigationOverview")
            }
            if camera != .following {
                Button("Return to navigation camera", systemImage: "location.fill", action: follow)
                    .labelStyle(.iconOnly)
                    .frame(width: 45, height: 45)
                    .background(.regularMaterial, in: Circle())
                    .accessibilityIdentifier("navigationRecentre")
            }
        }
    }

    #if DEBUG
    private var simulationControls: some View {
        Menu {
            Button(LocalizedStringKey(simulator.paused ? "Resume simulation" : "Pause simulation")) {
                simulator.paused.toggle()
            }
            ForEach(NavigationSimulation.Scenario.allCases, id: \.self) { scenario in
                Button(scenario.title) { simulator.scenario = scenario; simulator.paused = false }
            }
            Menu("Simulation speed") {
                ForEach([0.5, 1, 2, 4], id: \.self) { rate in
                    Button("\(rate.formatted())×") { simulator.playbackRate = rate }
                }
            }
        } label: {
            Label("Simulation controls", systemImage: "playpause")
                .labelStyle(.iconOnly)
                .frame(width: 44, height: 44)
        }
        .accessibilityIdentifier("simulationControls")
    }
    #endif

    private func redraw(force: Bool) {
        let offset = session.geometryOffset
        guard scenePhase == .active,
              force || abs((drawnOffset ?? 0) - offset) >= (session.mode == .walking ? 4 : 9) else { return }
        drawnOffset = offset
        guard let geometry = session.geometry else { drawing = RouteMapContent(); return }
        var content = RouteMapContent()
        if let offer = session.offer {
            content.paths.append(.init(id: offer.route.id, geometry: offer.route.legs.map(\.option.geometry),
                                       style: .alternative))
        }
        let traveled = geometry.paths(from: 0, through: offset)
        let remaining = geometry.paths(from: offset, through: geometry.length)
        if !traveled.isEmpty { content.paths.append(.init(id: traveledID, geometry: traveled, style: .traveled)) }
        if !remaining.isEmpty { content.paths.append(.init(id: session.routeID, geometry: remaining, style: .selected)) }
        let targets = session.remainingTargets
        for (index, point) in targets.enumerated() {
            if let coordinate = point.point {
                let kind: RouteMapMarker.Kind = index == targets.count - 1 ? .finish : .stop(index + 1)
                content.markers.append(RouteMapMarker(point: coordinate, title: point.title, kind: kind))
            }
        }
        drawing = content
    }

    private func showOverview() {
        guard let geometry = session.geometry else { return }
        camera = .overview
        recentre?.cancel()
        let remaining = geometry.paths(from: session.geometryOffset, through: geometry.length).flatMap { $0 }
        let alternative = session.offer?.route.legs.flatMap(\.option.geometry) ?? []
        fit = RouteCameraRequest(points: (session.frame.map { [$0.position] } ?? []) + remaining + alternative)
    }

    private func follow() {
        recentre?.cancel()
        fit = nil
        camera = .following
    }

    private func gesture(_ active: Bool) {
        guard camera != .overview else { return }
        recentre?.cancel()
        camera = .manual
        if !active && session.settings.value.resumeCamera {
            let time = session.settings.value.resumeSeconds
            recentre = Task {
                do { try await Task.sleep(for: .seconds(time)) } catch { return }
                if camera == .manual { follow() }
            }
        }
    }
}

private extension NavigationMessage {
    var label: LocalizedStringKey {
        switch self {
        case .permission: "Allow location access to start guidance."
        case .approximate: "Enable Precise Location for guidance."
        case .stale: "Waiting for a reliable GPS fix."
        case .offline: "Route requests are unavailable offline."
        case .rerouteFailed: "Apple Maps could not recalculate the route."
        case .throttled: "Please wait before requesting another route."
        case .limits: "Stop editing is unavailable or the itinerary is full."
        case .editFailed: "The change failed. The previous itinerary is still open."
        case .expiredOffer: "The faster route offer expired."
        case .deviation: "Position is outside the planned route."
        }
    }
}
