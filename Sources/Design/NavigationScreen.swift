import MapKit
import SwiftUI
import UIKit

@MainActor
struct NavigationScreen: View {
    private enum Camera { case following, manual, overview }
    private enum Sheet: String, Identifiable {
        case configuration, waypoints, layers
        var id: String { rawValue }
    }

    let session: NavigationSession
    let mapSettings: MapSettings
    let favorites: [SavedPin]
    let offline: Bool
    let planWalk: (RouteWaypoint) -> Void
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicType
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

    private var uiState: AppUIState {
        guard session.guided else { return .freeDrive }
        switch session.mode {
        case .driving: return .drivingNavigation
        case .walking: return .walkingNavigation
        case .cycling: return .cyclingNavigation
        case .transit: return .transitNavigation
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let sidePanel = proxy.size.width >= 580 && proxy.size.width > proxy.size.height
            let layout = sidePanel ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                if !sidePanel {
                    NovaFittingPanel(maximumHeight: proxy.size.height * 0.34) { topPanel }
                }
                navigationMap
                if sidePanel {
                    ScrollView {
                        VStack(spacing: 8) { topPanel; bottomPanel }
                    }
                    .frame(width: min(proxy.size.width * 0.42, 380))
                } else {
                    NovaFittingPanel(maximumHeight: proxy.size.height * 0.35) { bottomPanel }
                }
            }
        }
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
            .onChange(of: session.settings.road) { session.roadSettingsChanged() }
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

            .sheet(item: $sheet) { requested in
                switch requested {
                case .layers:
                    LayersView(settings: mapSettings, showsTrafficControl: !session.guided, navigation: session.settings)
                case .configuration:
                    NavigationStack {
                        NavigationSettingsView(settings: session.settings, appearance: mapSettings, road: session.road)
                            .toolbar { dismissToolbar }
                    }
                case .waypoints:
                    NavigationStack {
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

    private var navigationMap: some View {
        MapCanvas(engine: map, settings: mapSettings, showLocation: false,
                  planningRoute: false, selectingRoutePoint: false, routeContent: drawingWithRoadMarker, routeCamera: fit,
                  awaitingRoutingFix: false, onRoutingFix: {}, onDrop: { _ in }, onFeature: { _ in },
                  onRouteTap: { _ in }, onRoutePlaceTap: { _ in }, onManualMapMove: {},
                  navigationActive: true, forceTraffic: session.guided, navigationFrame: cameraFrame, onNavigationGesture: gesture)
            .ignoresSafeArea(.container, edges: .horizontal)
            .overlay(alignment: .bottom) {
                HStack(alignment: .bottom, spacing: 8) {
                    speedIndicator
                    Spacer(minLength: 0)
                    mapControls
                }
                .padding(.horizontal, NovaLayout.gutter)
                .padding(.bottom, 28)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var drawingWithRoadMarker: RouteMapContent {
        var content = drawing
        if session.roadOptions.showCameraMarkers, let camera = session.road.details?.camera,
           session.roadOptions.cameraEnabled(camera.kind) {
            content.markers.append(.init(point: camera.point, title: camera.kind.title, kind: .roadCamera))
        }
        return content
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
                                     renderMotion: scenePhase == .active,
                                     mode: session.mode)
    }

    private var topPanel: some View {
        VStack(alignment: .leading, spacing: 5) {
            if session.simulated {
                NovaNotice(title: "SIMULATION", icon: "testtube.2", tone: .critical)
                    .accessibilityIdentifier("navigationSimulationBanner")
            }
            if session.guided {
                if session.mode == .transit, let transit = session.transitProgress {
                    TransitNavigationView(snapshot: transit, locale: locale) { forward in
                        session.stepTransitLeg(forward: forward)
                    }
                } else if uiState == .walkingNavigation || uiState == .cyclingNavigation {
                    activeTravelInstruction
                } else {
                    instructionPanel
                }
            } else if session.state != .freeDrive || session.message != nil {
                NovaNotice(title: session.message?.label ?? stateLabel,
                           icon: session.state == .gpsUnavailable ? "location.slash" : "location",
                           tone: session.state == .gpsUnavailable ? .critical : .information)
            }
            if session.log.showLiveOverlay, let progress = session.progress {
                liveDiagnosticsBar(progress)
            }
        }
        .frame(maxWidth: 620, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    private var activeTravelInstruction: some View {
        let walking = uiState == .walkingNavigation
        let tint = walking ? NovaPalette.accent : Color.teal
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(session.mode.title, systemImage: session.mode.symbol)
                    .font(.subheadline.weight(.semibold)).foregroundStyle(tint)
                Spacer()
                if session.validInstructions, let distance = session.progress?.maneuverDistance {
                    Text(mapSettings.units.navigationDistance(meters: distance, locale: locale))
                        .font(.headline.monospacedDigit())
                }
            }
            HStack(alignment: .firstTextBaseline, spacing: 12) {
                Image(systemName: instructionIcon).font(.title2.bold()).foregroundStyle(tint)
                if session.validInstructions, let current = session.progress?.current {
                    Text(current.presentationInstruction).font(.headline)
                        .accessibilityIdentifier("navigationCurrentManeuver.\(current.kind.rawValue)")
                } else { Text(stateLabel).font(.headline) }
            }
            if let message = session.message { Text(message.label).font(.footnote) }
            if offline { Label("No internet connection", systemImage: "wifi.slash").font(.footnote) }
        }
        .padding(12)
        .novaSurface(radius: NovaLayout.radius)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("navigationInstruction")
    }

    private var instructionPanel: some View {
        let showsDarkHUD = session.validInstructions
        return VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: instructionIcon)
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(showsDarkHUD ? Color.white : instructionTone.color)
                    .frame(width: 48, height: 48)
                    .background(showsDarkHUD ? Color.white.opacity(0.12) : NovaPalette.inset,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    if session.validInstructions, let progress = session.progress, let step = progress.current {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            if let distance = progress.maneuverDistance {
                                Text(mapSettings.units.navigationDistance(meters: distance, locale: locale))
                                    .font(.title.bold().monospacedDigit())
                            }
                            Spacer(minLength: 4)
                            if let exit = step.exitNumber, exit > 0 {
                                Text("Exit \(exit)")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            } else if let exitBadge = step.signpost?.exitNumber, !exitBadge.isEmpty {
                                Text("Exit \(exitBadge)")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                            }
                        }

                        HStack(spacing: 6) {
                            if let ref = step.roadRef, !ref.isEmpty {
                                Text(ref)
                                    .font(.caption.bold())
                                    .foregroundStyle(.black)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(NovaPalette.roadShieldYellow, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                            }
                            Text(step.presentationInstruction)
                                .font(.title3.weight(.semibold))
                                .fixedSize(horizontal: false, vertical: true)
                                .accessibilityIdentifier("navigationCurrentManeuver.\(step.kind.rawValue)")
                        }
                    } else {
                        Text(stateLabel).font(.headline)
                    }
                    if let message = session.message {
                        Text(message.label).font(.footnote).foregroundStyle(showsDarkHUD ? Color.white.opacity(0.75) : Color.secondary)
                    } else if offline {
                        Label("No internet connection", systemImage: "wifi.slash")
                            .font(.footnote).foregroundStyle(showsDarkHUD ? Color.white.opacity(0.75) : Color.secondary)
                    }
                    if session.state == .gpsUnavailable, let time = session.lastFixTime {
                        TimelineView(.periodic(from: .now, by: 2)) { context in
                            let seconds = max(0, Int(context.date.timeIntervalSince(time)))
                            Text("Last reliable fix \(seconds) seconds ago").font(.footnote)
                        }
                    }
                    if let reached = session.waypointReached, session.state != .arrived {
                        Label { Text("Reached \(reached)") } icon: {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(NovaPalette.positive)
                        }
                        .font(.footnote)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)

            if showsDarkHUD, uiState.showsDrivingHUD, let step = session.progress?.current {
                if let destination = step.signpost?.primaryLabel {
                    Label(destination, systemImage: instructionIcon)
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(NovaPalette.signFill)
                }
                if let lanes = session.progress?.activeLanes {
                    ScrollView(.horizontal, showsIndicators: false) { laneStrip(lanes) }
                        .padding(.horizontal, 12).padding(.bottom, 8)
                }
            }

            if showsDarkHUD, let next = session.progress?.following,
               let current = session.progress?.current, next.offset - current.offset <= 500 {
                HStack(spacing: 8) {
                    Image(systemName: next.kind.symbol)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white.opacity(0.9))
                    if let ref = next.roadRef, !ref.isEmpty {
                        Text(ref)
                            .font(.caption2.bold())
                            .foregroundStyle(.black)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(NovaPalette.roadShieldYellow, in: RoundedRectangle(cornerRadius: 4))
                    }
                    Text("Then \(next.presentationInstruction)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.9))
                        .lineLimit(1)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(NovaPalette.guidanceSecondaryFill)
            }
        }
        .foregroundStyle(showsDarkHUD ? Color.white : Color.primary)
        .background(showsDarkHUD ? NovaPalette.guidanceFill : NovaPalette.panel)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 10, y: 4)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("navigationInstruction")
    }

    private func laneStrip(_ guidance: LaneGuidance) -> some View {
        HStack(spacing: 14) {
            ForEach(Array(guidance.lanesInTravelOrder.enumerated()), id: \.offset) { _, lane in
                HStack(spacing: 2) {
                    ForEach(lane.allowed, id: \.self) { direction in
                        Image(systemName: laneIcon(direction))
                            .font(.title3.weight(.bold))
                            .foregroundStyle(lane.recommended ? Color.white : Color.white.opacity(0.5))
                    }
                }
                .padding(4)
                .background(lane.recommended ? Color.white.opacity(0.2) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 5))
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("navigationLaneGuidance")
    }

    private func laneIcon(_ direction: LaneGuidance.Direction) -> String {
        switch direction {
        case .left: "arrow.turn.up.left"
        case .slightLeft, .mergeLeft: "arrow.up.left"
        case .straight: "arrow.up"
        case .slightRight, .mergeRight: "arrow.up.right"
        case .right: "arrow.turn.up.right"
        case .uTurn: "arrow.uturn.down"
        }
    }

    private func liveDiagnosticsBar(_ progress: NavigationProgress) -> some View {
        func number(_ value: Double) -> String {
            value.isFinite ? value.formatted(.number.precision(.fractionLength(0))) : "–"
        }
        return Text(verbatim: "\(session.activeProvider.shortName) · \(progress.offRouteState.rawValue) · \(number(progress.matchConfidence * 100))% · \(number(progress.distanceFromRoute)) m · \(number(progress.offset)) m")
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.black.opacity(0.75), in: Capsule())
    }

    private var instructionIcon: String {
        switch session.state {
        case .gpsUnavailable: return "location.slash"
        case .recalculating: return "arrow.clockwise"
        case .arrived: return "flag.checkered"
        case .stoppedAtWaypoint: return "checkmark"
        default:
            if session.validInstructions, let maneuver = session.progress?.current { return maneuver.kind.symbol }
            return session.mode == .walking ? "figure.walk" : NavigationManeuver.Kind.unknown.symbol
        }
    }

    private var instructionTone: NovaNoticeTone {
        switch session.state {
        case .gpsUnavailable: .critical
        case .arrived, .stoppedAtWaypoint: .success
        case .recalculating, .startMismatch: .warning
        default: .information
        }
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
        VStack(alignment: .leading, spacing: 7) {
            if session.guided, let progress = session.progress, session.state != .arrived && session.state != .paused {
                metrics(progress)
            }
            if session.state == .arrived, let destination = session.destination {
                Text(destination.title).font(.headline)
            }
            stateActions
            if let offer = session.offer { offerView(offer) }

            HStack(spacing: 8) {
                Button("End", role: .destructive) { session.end() }
                    .buttonStyle(.bordered)
                    .tint(NovaPalette.critical)
                    .frame(minHeight: NovaLayout.tap)
                    .accessibilityIdentifier("endNavigation")
                if !session.guided {
                    Text("Free Drive").font(.subheadline.weight(.semibold))
                        .accessibilityIdentifier("freeDriveTitle")
                }
                Spacer(minLength: 0)
                if session.guided && !session.simulated && session.state != .arrived {
                    NovaIconButton(title: session.voicePaused ? "Resume voice" : "Pause voice",
                                   icon: session.voicePaused ? "speaker.slash" : "speaker.wave.2",
                                   action: session.pauseVoice)
                }
                #if DEBUG
                if session.simulated { simulationControls }
                #endif
                options
            }
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 7)
        .frame(maxWidth: session.guided ? 620 : 330)
        .novaSurface(floatingControl: !session.guided, radius: 25)
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }

    private func metrics(_ progress: NavigationProgress) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if dynamicType.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 4) { timeValues(progress) }
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { timeValues(progress) }
                    VStack(alignment: .leading, spacing: 4) { timeValues(progress) }
                }
            }
            if progress.remainingStops > 0 {
                Text("Next stop \(progress.waypoint.title) · \(RouteText.duration(progress.waypointTime, locale: locale))")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if offline || session.needsRefresh || !progress.reliable || session.state == .gpsUnavailable ||
                (session.etaSourceTime.map { Date().timeIntervalSince($0) > 900 } ?? false) {
                Label("Last estimate", systemImage: "clock.badge.exclamationmark")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(.top, 5)
    }

    @ViewBuilder
    private func timeValues(_ progress: NavigationProgress) -> some View {
        metric("Estimated arrival", RouteText.clock(progress.eta, locale: locale))
        metric("Time remaining", RouteText.duration(progress.remainingTime, locale: locale))
        metric("Distance remaining", mapSettings.units.navigationDistance(meters: progress.remainingDistance, locale: locale))
    }

    private func metric(_ label: LocalizedStringKey, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value).font(.headline.monospacedDigit())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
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
                let difference = mapSettings.units.navigationDistance(meters: abs(offer.distanceChange), locale: locale)
                if offer.distanceChange > 0 { Text("\(difference) farther") }
                else { Text("\(difference) shorter") }
            }
            if offer.route.tolls == .present { Text("Contains toll roads").font(.footnote) }
            else if offer.route.tolls == .absent { Text("No tolls reported by Apple").font(.footnote) }
            ViewThatFits(in: .horizontal) {
                HStack { offerActions }
                VStack(alignment: .leading, spacing: 3) { offerActions }
            }
            .buttonStyle(.bordered)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: NovaLayout.radius))
    }

    @ViewBuilder
    private var offerActions: some View {
        Button("Preview") { showOverview() }.novaHitTarget()
        Button("Use route") { session.acceptOffer(); follow() }.novaHitTarget()
        Button("Dismiss", action: session.rejectOffer).novaHitTarget()
    }

    private var options: some View {
        Menu {
            if session.guided && session.state != .arrived && !session.simulated {
                Button("Repeat instruction", systemImage: "arrow.counterclockwise", action: session.repeatInstruction)
                    .disabled(!session.hasLastPrompt)
                if session.state != .paused && session.state != .stoppedAtWaypoint {
                    Button("Pause navigation", systemImage: "pause", action: session.pause)
                }
                if session.guided {
                    if !session.parkingResults.isEmpty {
                        Button("Parking near destination", systemImage: "parkingsign.circle") { sheet = .waypoints }
                    }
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
            Button("Map layers", systemImage: "square.2.layers.3d") { sheet = .layers }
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
        HStack(spacing: 0) {
            if session.mode == .walking, let frame = session.frame, frame.heading.isFinite, abs(frame.heading) > 8 {
                Image(systemName: "location.north.circle")
                    .rotationEffect(.degrees(-frame.heading))
                    .foregroundStyle(.secondary)
                    .novaHitTarget()
                    .accessibilityLabel("Compass heading")
                    .accessibilityValue(Text(verbatim: "\(Int(frame.heading.truncatingRemainder(dividingBy: 360).rounded()) % 360)°"))
            }
            Button(pitch ? "2D" : "3D") { pitch.toggle() }
                .font(.caption.bold())
                .novaHitTarget()
                .accessibilityLabel(LocalizedStringKey(pitch ? "Switch to 2D" : "Switch to 3D"))
                .accessibilityIdentifier("navigationPitch")
            if session.geometry != nil {
                NovaIconButton(title: "Fit route on map", icon: "arrow.up.left.and.arrow.down.right", action: showOverview)
                    .accessibilityIdentifier("navigationOverview")
            }
            if camera != .following {
                NovaIconButton(title: "Return to navigation camera", icon: "location.fill", action: follow)
                    .accessibilityIdentifier("navigationRecentre")
            }
        }
        .buttonStyle(.plain)
        .novaSurface(floatingControl: true, radius: 24)
    }

    @ViewBuilder
    private var speedIndicator: some View {
        if uiState.showsRoadIntelligenceOverlays, session.state != .arrived {
            let speed = session.state == .gpsUnavailable ? nil : session.frame?.speed
            VStack(alignment: .leading, spacing: 5) {
                if let road = session.road.details {
                    RoadContextView(info: road, options: session.roadOptions, units: mapSettings.units, locale: locale,
                                    navigation: session.settings)
                }
                HStack(alignment: .bottom, spacing: 6) {
                    speedReadout(speed)
                    if session.settings.road.showLimit, let limit = session.road.details?.limit, let numeric = limit.numeric {
                        RoadSpeedSign(value: numeric.value, unit: numeric.symbol)
                    }
                }
            }
        }
    }

    private func speedReadout(_ speed: Double?) -> some View {
        let overspeed = session.settings.road.warnOverspeed && session.road.details?.overspeed == true
        return VStack(spacing: 0) {
            if let speed {
                let display = session.settings.speedPresentation(speed, locale: locale)
                Text(display.amount).font(.system(.title, design: .rounded).bold().monospacedDigit())
                Text(display.unit).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                if overspeed {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.semibold)).foregroundStyle(.red)
                }
            } else {
                Text("–").font(.title2.weight(.semibold)).foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 6)
        .frame(minWidth: 58, minHeight: 48)
        .novaSurface(radius: 17)
        .foregroundStyle(overspeed ? Color.red : Color.primary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LocalizedStringKey(overspeed ? "Speed limit exceeded" : speed == nil ? "Speed unavailable" : "Current speed"))
        .accessibilityValue(Text(verbatim: speed.map {
            let display = session.settings.speedPresentation($0, locale: locale)
            return "\(display.amount) \(display.unit)"
        } ?? ""))
        .accessibilityIdentifier("navigationSpeed")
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
              force || abs((drawnOffset ?? 0) - offset) >= (session.mode == .walking ? 8 : 15) else { return }
        drawnOffset = offset
        guard let geometry = session.geometry else { drawing = RouteMapContent(); return }
        var content = RouteMapContent()
        if let offer = session.offer {
            content.paths.append(.init(id: offer.route.id, geometry: offer.route.legs.map(\.option.geometry),
                                       style: .alternative))
        }
        if session.mode == .transit, let route = session.activeRoute, route.isTransit {
            for leg in route.transitLegs {
                let style: RouteMapContent.Path.Style = leg.kind == .walk ? .walking : .transit(hexColor: leg.colorHex)
                content.paths.append(.init(id: leg.id, geometry: [leg.geometry], style: style))
            }
        } else {
            // Keep full active route ID stable so RouteOverlayManager never flickers the main route line.
            let full = geometry.paths(from: 0, through: geometry.length)
            let style: RouteMapContent.Path.Style = session.mode == .walking ? .walking : .selected
            if !full.isEmpty { content.paths.append(.init(id: session.routeID, geometry: full, style: style)) }
            let traveled = geometry.paths(from: 0, through: offset)
            if !traveled.isEmpty { content.paths.append(.init(id: traveledID, geometry: traveled, style: .traveled)) }
        }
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
