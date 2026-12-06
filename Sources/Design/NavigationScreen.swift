import MapKit
import SwiftUI
import UIKit
import Combine

@MainActor
struct NavigationScreen: View {
    private enum Sheet: Identifiable {
        case configuration, waypoints, layers, parkedCar, tripSummary, serviceAreas
        case mapPlace(NavigationPlaceCandidate)

        var id: String {
            switch self {
            case .configuration: "configuration"
            case .waypoints: "waypoints"
            case .layers: "layers"
            case .parkedCar: "parkedCar"
            case .tripSummary: "tripSummary"
            case .serviceAreas: "serviceAreas"
            case let .mapPlace(candidate): "mapPlace-\(candidate.id.uuidString)"
            }
        }
    }

    let session: NavigationSession
    let mapSettings: MapSettings
    let favorites: [SavedPin]
    let radar: RadarLayerStore
    let offline: Bool
    let planWalk: (RouteWaypoint) -> Void
    let planDrive: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.layoutDirection) private var layoutDirection
    @State private var map = MapEngine()
    @State private var camera: MapCameraState = .following
    @State private var recenterNonce: UUID? = nil
    @State private var liveMapHeading: Double = 0
    @State private var liveMapSpanMeters: Double?
    @State private var maneuverPreview = ManeuverPreviewController()
    @State private var previewIndex = ManeuverPreviewIndex()
    @State private var previewCameraGeneration = 0
    @State private var previewScalePolicy: ManeuverPreviewScalePolicy = .defaultFraming
    @State private var maneuverSwipeDirection = 1
    @State private var pitch = false
    @State private var fit: RouteCameraRequest?
    @State private var sheet: Sheet?
    @State private var showLayersOverlay = false
    @State private var drawerExpanded = false
    @State private var freeDrawerPosition: CGFloat?
    @State private var drawerDragging = false
    @State private var drawerHeight: CGFloat = 240
    @State private var recentre: Task<Void, Never>?
    @State private var drawing: RouteMapContent = RouteMapContent()
    @State private var drawnOffset: Double?
    @State private var cachedRouteID: UUID?
    @State private var cachedFullPaths: [[GeoPoint]] = []
    @State private var traveledID = UUID()
    @State private var activeTraffic: RouteTrafficSnapshot?
    @State private var trafficDisplayTime = Date()
    @State private var trafficRefreshTask: Task<Void, Never>?
    @State private var topHudHeight: CGFloat = 110
    @State private var bottomBarHeight: CGFloat = 96
    @State private var mapFeatureTask: Task<Void, Never>?
    @State private var parkedCar = ParkedCarStore()
    @State private var tripHistory = TripHistoryStore()
    @State private var radarSelection: RadarEnforcementMarker?
    @State private var lastRadarUpdatePoint: GeoPoint?
    @State private var lastRadarOptions: NavigationSettings.RoadValues?
    #if DEBUG
    @State private var simulator = NavigationSimulation()
    #endif

    /// Current road name ONLY from verified current-road matching (OSM RoadGraph / road ref).
    /// Never falls back to the upcoming maneuver's instruction or next-road name (V6.2 Milestone 7.1).
    private var currentRoadTitle: String? {
        guard session.roadOptions.showRoadName else { return nil }
        if let name = session.road.details?.roadName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty {
            return name
        }
        if let ref = session.road.details?.roadRef?.trimmingCharacters(in: .whitespacesAndNewlines), !ref.isEmpty {
            return ref
        }
        return nil
    }

    private func configureRadar(force: Bool = false) {
        let currentOptions = session.roadOptions
        let optionsChanged = force || lastRadarOptions != currentOptions
        if optionsChanged {
            lastRadarOptions = currentOptions
            radar.configure(options: currentOptions, hasConsent: currentOptions.allowsRadarMapData)
        }
        guard let point = session.frame?.position else { return }
        if !optionsChanged, let previous = lastRadarUpdatePoint, previous.distance(to: point) < 250 {
            return
        }
        guard let viewport = RadarViewport(center: point, radiusMeters: 1_800) else { return }
        lastRadarUpdatePoint = point
        radar.update(viewport)
    }

    var body: some View {
        GeometryReader { geometry in
            let bottomInset = max(0, bottomBarHeight - geometry.safeAreaInsets.bottom)
            let topInset = max(0, topHudHeight - geometry.safeAreaInsets.top)

            ZStack(alignment: .bottom) {
                MapCanvas(engine: map, settings: mapSettings, showLocation: false,
                          planningRoute: false, selectingRoutePoint: false,
                          routeContent: drawingWithRoadMarker, routeCamera: fit,
                          awaitingRoutingFix: false, onRoutingFix: {}, onDrop: selectDroppedPin,
                          onFeature: selectMapFeature,
                          onRouteTap: { _ in }, onRoutePlaceTap: { _ in },
                          onRadarMarker: { radarSelection = $0 },
                          onManualMapMove: {},
                          navigationActive: true, forceTraffic: session.guided,
                          navigationFrame: cameraFrame, onNavigationGesture: gesture,
                          onRecenterCompleted: {
                              if camera == .recentering { camera = .following }
                          },
                          onNavigationHeadingChange: { heading in
                              if abs(liveMapHeading - heading) >= 0.5 { liveMapHeading = heading }
                          },
                          onNavigationViewportChange: { span in
                              liveMapSpanMeters = span
                          },
                          topOverlayInset: topInset, bottomOverlayInset: bottomInset,
                          activeProvider: session.activeProvider,
                          routeTrafficState: navigationTrafficState,
                          routeTrafficSource: navigationTrafficSource,
                          onRenderDiagnostics: { session.log.recordRenderDiagnostics($0) })
                    .ignoresSafeArea()

                // Soft top ambient aurora veil
                VStack(spacing: 0) {
                    NovaAuroraTopVeil(height: min(185, geometry.size.height * 0.22))
                    Spacer(minLength: 0)
                }
                .allowsHitTesting(false)

                // Dynamic safe-area Top HUD + upper-right speed/limit & upper-left road alerts
                VStack(spacing: 8) {
                    topPanel
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { h in
                            if abs(topHudHeight - h) > 2 { topHudHeight = h }
                        }

                    if !drawerExpanded, session.mode == .driving, session.state != .arrived {
                        upperDrivingInstrumentsRow
                            .padding(.horizontal, 14)
                    }

                    Spacer(minLength: 0)
                }

                // Bottom-sliding Map Layers sheet inside navigation
                if showLayersOverlay {
                    Color.black.opacity(0.30)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                showLayersOverlay = false
                            }
                        }
                        .transition(.opacity)
                        .zIndex(4)

                    VStack(spacing: 0) {
                        Spacer(minLength: 0)
                        FloatingLayersPanel(settings: mapSettings, showsTrafficControl: true,
                                            navigation: session.settings,
                                            radar: radar,
                                            isPitched: pitch,
                                            onTogglePitch: {
                                                NovaHaptics.selection(enabled: mapSettings.haptics)
                                                pitch.toggle()
                                            },
                                            onRefreshRadar: { radar.refresh() }) {
                            withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                                showLayersOverlay = false
                            }
                        }
                        .ignoresSafeArea(.container, edges: .bottom)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .zIndex(5)
                }

                // Bottom-anchored floating controls + street pill + expandable telemetry sheet
                VStack(spacing: 10) {
                    if !drawerExpanded {
                        HStack(alignment: .bottom, spacing: 10) {
                            Spacer(minLength: 8)
                            if presentationMode != .minimal, let roadName = currentRoadTitle {
                                currentStreetPill(roadName)
                                    .transition(.scale(scale: 0.92).combined(with: .opacity))
                            }
                            Spacer(minLength: 8)
                            floatingMapButtons
                        }
                        .padding(.horizontal, 14)
                    }

                    bottomPanel(availableHeight: geometry.size.height)
                }
            }
        }
        .onAppear {
            pitch = session.mode == .driving && session.settings.value.startsIn3D
            camera = .following
            previewIndex.reset()
            startTrafficLoop()
            redraw(force: true)
        }
        .onChange(of: session.routeID) {
            if maneuverPreview.isPreviewing {
                exitManeuverPreview(reason: .routeRecalculated)
            }
            previewIndex.reset()
            activeTraffic = nil
            startTrafficLoop()
            redraw(force: true)
        }
        .onChange(of: session.frame) {
            evaluateManeuverPreviewAutoReturn(readingNewFix: true)
        }
        .onChange(of: session.state) {
            if session.state == .arrived, maneuverPreview.isPreviewing {
                exitManeuverPreview(reason: .routeRecalculated)
            }
            if session.state == .arrived, let summary = session.currentTripSummary {
                tripHistory.record(summary)
            }
            if session.state == .recalculating, maneuverPreview.isPreviewing {
                exitManeuverPreview(reason: .routeRecalculated)
            }
        }
        .task(id: previewInactivityDeadline) {
            guard let deadline = previewInactivityDeadline else { return }
            do { try await ContinuousClock().sleep(until: deadline) } catch { return }
            guard !Task.isCancelled, previewInactivityDeadline == deadline else { return }
            evaluateManeuverPreviewAutoReturn()
        }
        .onChange(of: mapSettings.integrateTrafficIntoRoute) {
            startTrafficLoop()
            redraw(force: true)
        }
        .onChange(of: mapSettings.appleNativeTrafficFallback) {
            recordActiveTraffic()
            redraw(force: true)
        }
        .onChange(of: mapSettings.showTrafficIncidents) { redraw(force: true) }
        .onChange(of: mapSettings.showTrafficDelays) { redraw(force: true) }
        .task(id: activeTraffic?.expiresAt) {
            guard let snapshot = activeTraffic, snapshot.source == .structuredFeed || snapshot.source == .debugSimulation else { return }
            let remaining = snapshot.expiresAt.timeIntervalSinceNow
            guard remaining.isFinite else { return }
            let clamped = min(86_400, max(0, remaining))
            do { try await Task.sleep(for: .seconds(clamped)) } catch { return }
            guard !Task.isCancelled else { return }
            trafficDisplayTime = Date()
            recordActiveTraffic()
            redraw(force: true)
        }
        .onChange(of: session.geometryOffset) { redraw(force: false) }
        .onChange(of: session.offer?.route.id) { redraw(force: true) }
        .onChange(of: session.settings.value) { session.settingsChanged() }
        .onChange(of: session.settings.road) {
            session.roadSettingsChanged()
            configureRadar(force: true)
        }
        .onChange(of: scenePhase, initial: true) { _, value in
            session.setForeground(value != .background)
            if value == .active {
                startTrafficLoop()
                redraw(force: true)
            } else {
                // Optional visual/network refresh must not compete with essential guidance while the
                // map is not visible.
                trafficRefreshTask?.cancel()
                trafficRefreshTask = nil
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didReceiveMemoryWarningNotification)) { _ in
            previewIndex.reset()
            redraw(force: true)
        }
        .onDisappear {
            recentre?.cancel()
            trafficRefreshTask?.cancel()
            trafficRefreshTask = nil
            mapFeatureTask?.cancel()
            mapFeatureTask = nil
            previewIndex.reset()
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
                    NavigationSettingsView(settings: session.settings, appearance: mapSettings,
                                           road: session.road, radar: radar)
                        .toolbar { dismissToolbar }
                }
            case .waypoints:
                NavigationStack {
                    NavigationStopEditor(session: session, region: map.region, favorites: favorites)
                        .toolbar { dismissToolbar }
                }
            case let .mapPlace(candidate):
                NavigationPlaceActionSheet(candidate: candidate, session: session,
                                           units: mapSettings.units, locale: locale)
            case .parkedCar:
                ParkedCarView(store: parkedCar,
                              currentPoint: { session.frame?.position },
                              onWalk: { waypoint in
                                  sheet = nil
                                  session.end()
                                  planWalk(waypoint)
                              })
            case .tripSummary:
                TripSummaryView(summary: session.currentTripSummary, store: tripHistory,
                                units: mapSettings.units, locale: locale)
            case .serviceAreas:
                ServiceAreaListView(session: session, units: mapSettings.units, locale: locale)
            }
        }
        .sheet(item: $radarSelection) { marker in
            NavigationStack {
                RadarCameraDetailView(marker: marker)
            }
            .presentationDetents([.medium, .large])
            .presentationBackground(NovaPalette.cardSolid)
        }
        .task {
            configureRadar(force: true)
        }
        .onChange(of: session.frame?.position) { _, _ in
            configureRadar(force: false)
        }
        #if DEBUG
        .task {
            if session.simulated { simulator.start(on: session) }
        }
        #endif
    }

    private var drawingWithRoadMarker: RouteMapContent {
        var content = drawing
        if session.roadOptions.showCameraMarkers, let markers = session.road.details?.enforcementMarkers {
            for marker in markers {
                content.markers.append(.init(
                    point: marker.point,
                    title: marker.title,
                    kind: .enforcement(id: marker.id, kind: marker.kind, role: marker.role, passed: marker.passed)
                ))
            }
        }
        if radar.isEnabled && radar.hasConsent {
            content = RadarMapComposer.appending(radar.visibleMarkers, to: content)
        }
        // V6.2 Milestone 10: Road objects (traffic signals, railway crossings, STOP signs) are shown
        // strictly during active driving navigation and Free Drive (never during route planning).
        if session.mode == .driving, let roadObjects = session.road.details?.roadObjects {
            for obj in roadObjects {
                content.markers.append(.init(point: obj.point, title: obj.kind.title,
                                             kind: .roadObject(obj.kind, passed: obj.isPassed)))
            }
        }
        if session.roadOptions.showRoadName,
           session.validInstructions,
           let current = session.progress?.current,
           let dist = session.progress?.maneuverDistance,
           dist >= 30 && dist <= 900,
           let targetRoad = current.primaryRoadLabel, !targetRoad.isEmpty,
           targetRoad != currentRoadTitle {
            content.markers.append(
                RouteMapMarker(
                    point: current.location,
                    title: targetRoad,
                    kind: .maneuverStreetLabel(name: targetRoad, roadRef: current.secondaryRoadRef)
                )
            )
        }
        if let previewStep = activePreviewStep {
            content.markers.append(
                RouteMapMarker(
                    point: previewStep.location,
                    title: previewStep.presentationInstruction,
                    kind: .maneuverPreview(kind: previewStep.kind, exitNumber: previewStep.exitNumber)
                )
            )
        }
        if let parked = parkedCar.location {
            content.markers.append(
                RouteMapMarker(point: parked.point, title: parked.title, kind: .parkedCar)
            )
        }
        return content
    }

    private var upcomingManeuvers: [NavigationManeuver] {
        guard session.guided, let geometry = session.geometry, let progress = session.progress else {
            previewIndex.reset()
            return []
        }
        previewIndex.update(
            routeID: session.routeID,
            geometry: geometry,
            legIndex: progress.legIndex,
            currentOffset: progress.offset,
            currentManeuverID: progress.current?.id,
            topologyStamp: session.road.cachedTopology?.fetchedAt.timeIntervalSince1970 ?? 0,
            roadEnabled: session.settings.road.enabled,
            present: session.presentedManeuver
        )
        return previewIndex.maneuvers
    }

    private var activePreviewStep: NavigationManeuver? {
        guard let id = maneuverPreview.previewedManeuverID else { return nil }
        _ = upcomingManeuvers
        return previewIndex.maneuver(for: id)
    }

    private var previewCameraTarget: ManeuverPreviewCameraTarget? {
        guard let id = maneuverPreview.previewedManeuverID else { return nil }
        _ = upcomingManeuvers
        return previewIndex.target(for: id)
    }

    private var dismissToolbar: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { sheet = nil }
        }
    }

    private var activeOrientationMode: MapOrientationMode {
        mapSettings.orientation(for: session.mode, freeDrive: !session.guided)
    }

    private var presentationMode: NavigationSettings.NavigationPresentationMode {
        session.settings.value.resolvedPresentationMode
    }

    private var cameraFrame: NavigationCameraFrame? {
        guard scenePhase == .active, let frame = session.frame else { return nil }
        let speed = frame.speed
        let isStationary = (speed ?? 0) < 0.65
        let gpsLost = session.state == .gpsUnavailable
        let followingDistance = session.progress.flatMap { progress -> Double? in
            guard let current = progress.current, let following = progress.following else { return nil }
            return max(0, following.offset - current.offset)
        }
        return NavigationCameraFrame(
            point: frame.position,
            heading: frame.heading,
            speed: speed,
            maneuverDistance: session.progress?.maneuverDistance,
            walking: session.mode == .walking
                || (session.mode == .transit && session.transitProgress?.activeLeg.kind == .walk),
            follows: camera == .following || camera == .recentering,
            pitch: pitch,
            autoZoom: session.settings.value.automaticZoom,
            fresh: ![.gpsUnavailable, .paused, .arrived].contains(session.state),
            renderMotion: scenePhase == .active,
            mode: session.mode,
            topOverlayInset: topHudHeight,
            bottomOverlayInset: bottomBarHeight,
            upcomingManeuverKind: session.progress?.current?.kind,
            followingManeuverKind: session.progress?.following?.kind,
            followingManeuverDistance: followingDistance,
            isStationary: isStationary,
            gpsSignalLost: gpsLost,
            cameraState: camera,
            recenterNonce: recenterNonce,
            orientationMode: activeOrientationMode,
            deviceHeading: frame.compass,
            maneuverPreview: previewCameraTarget,
            maneuverPreviewScale: previewScalePolicy,
            maneuverPreviewGeneration: previewCameraGeneration
        )
    }

    // MARK: - Compact Adaptive Top Maneuver HUD

    private var topPanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            NovaBrandHeader(compact: true) {
                if session.simulated {
                    HStack(spacing: 6) {
                        NovaNotice(title: "SIMULATION", icon: "testtube.2", tone: .critical)
                            .accessibilityIdentifier("navigationSimulationBanner")
                        #if DEBUG
                        simulationControls
                        #endif
                    }
                }
            }

            if session.guided {
                if session.mode == .transit, let transit = session.transitProgress {
                    TransitNavigationView(
                        snapshot: transit,
                        locale: locale,
                        onStep: { forward in session.stepTransitLeg(forward: forward) },
                        onRouteDetails: { setDrawerExpanded(!drawerExpanded) },
                        onSwitchMode: { mode in
                            guard mode != .transit else { return }
                            setDrawerExpanded(true)
                        },
                        onMoreOptions: { setDrawerExpanded(!drawerExpanded) }
                    )
                } else {
                    instructionPanel
                    if activePreviewStep != nil {
                        HStack(spacing: 8) {
                            if camera == .maneuverPreviewManual {
                                Button {
                                    NovaHaptics.selection(enabled: mapSettings.haptics)
                                    recenterPreview()
                                } label: {
                                    previewCapsule("Recenter preview", icon: "scope")
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("previewRecenter")
                            }
                            Button {
                                NovaHaptics.selection(enabled: mapSettings.haptics)
                                exitManeuverPreview()
                            } label: {
                                previewCapsule("Resume guidance", icon: "location.north.fill")
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("backToNavigationButton")
                        }
                        .transition(.move(edge: .top).combined(with: .opacity))
                    }
                }
            } else if session.state != .freeDrive || session.message != nil {
                NovaNotice(title: session.message?.label ?? stateLabel,
                           icon: session.state == .gpsUnavailable ? "location.slash" : "location",
                           tone: session.state == .gpsUnavailable ? .critical : .information)
            }

            if presentationMode == .advanced, session.mode == .driving,
               session.state != .arrived {
                MotorwayAssistantView(session: session, units: mapSettings.units, locale: locale) { category in
                    sheet = .waypoints
                    session.corridorSearch(category,
                                           scope: session.supportsAheadSearch ? .ahead : .nearby)
                } onServiceAreas: {
                    sheet = .serviceAreas
                }
            }

            if session.log.showLiveOverlay, let progress = session.progress {
                liveDiagnosticsBar(progress)
            }
            if session.guided, session.mode == .driving, mapSettings.integrateTrafficIntoRoute {
                TrafficCoverageLabel(availability: activeTraffic?.availability(at: max(trafficDisplayTime, Date())) ?? .unavailable)
            }
            if mapSettings.integrateTrafficIntoRoute,
               let attribution = activeTraffic?.attribution(showSegments: true,
                                                            showIncidents: mapSettings.showTrafficIncidents,
                                                            showDelay: mapSettings.showTrafficDelays) {
                TrafficAttributionLabel(attribution: attribution)
            }
        }
        .frame(maxWidth: 620, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .frame(maxWidth: .infinity)
    }

    private var activeNavigationLanes: LaneGuidance? {
        guard session.mode == .driving, session.roadOptions.showLaneGuidance else { return nil }
        // Only maneuver-associated lanes are allowed in the live HUD. A current-road layout is not
        // proof of which lane the upcoming turn requires, so `road.details?.lanes` is deliberately
        // not used here.
        return session.progress?.activeLanes
    }

    private func signpost(for step: NavigationManeuver) -> RouteSignpost? {
        guard session.mode == .driving, session.roadOptions.showHighwaySignboards,
              let sign = step.signpost, sign.hasDisplayableContent else { return nil }
        switch step.kind {
        case .exit, .rampStraight, .rampOn, .merge, .fork:
            return sign
        default:
            return step.step.isHighway == true ? sign : nil
        }
    }

    private var instructionPanel: some View {
        let showsGuidance = session.validInstructions
        let showsRichContext = presentationMode != .minimal
        let previewStep = showsGuidance ? activePreviewStep : nil
        let displayedStep = previewStep ?? (showsGuidance ? session.progress?.current : nil)
        let isPreviewing = previewStep != nil
        let maneuvers = upcomingManeuvers
        let activeIdx = maneuverPreview.activeIndex(in: maneuvers)
        let displayedDistance: Double? = if let previewStep, let progress = session.progress {
            ManeuverPreviewController.alongRouteDistance(to: previewStep, from: progress.offset)
        } else {
            session.progress?.maneuverDistance
        }
        let displayedLanes: LaneGuidance? = if !showsRichContext {
            nil
        } else if let previewStep {
            session.mode == .driving && session.roadOptions.showLaneGuidance ? previewStep.lanes : nil
        } else {
            activeNavigationLanes
        }
        let signboard = showsRichContext ? displayedStep.flatMap { signpost(for: $0) } : nil
        let signboardHasExit = signboard?.displayExitNumber != nil
        let signboardHasReference = signboard.map {
            !$0.roadReferences.isEmpty || !$0.roadNumbers.isEmpty
        } ?? false

        return VStack(spacing: 7) {
            // 1. Primary Blue-Violet Gradient Maneuver Card (Refs 03, 08, 09)
            VStack(spacing: 0) {
                if isPreviewing {
                    HStack(spacing: 8) {
                        Label(camera == .maneuverPreviewManual ? "Exploring preview" : "Maneuver preview",
                              systemImage: camera == .maneuverPreviewManual ? "hand.draw" : "eye.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.cyanEdge)
                        Text("\(activeIdx + 1) / \(max(1, maneuvers.count))")
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(Color.white.opacity(0.84))
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.top, 9)
                    .padding(.bottom, 2)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("maneuverPreviewBanner")
                    #if DEBUG
                    .accessibilityValue("\(camera == .maneuverPreviewManual ? "manual" : "auto");span=\(Int(liveMapSpanMeters ?? 0))")
                    #endif
                }

                ZStack {
                    HStack(alignment: .center, spacing: 12) {
                        Group {
                            if let details = displayedStep?.roundabout {
                                RoundaboutIconView(
                                    details: details,
                                    foregroundColor: .white,
                                    size: 42
                                )
                            } else if session.mode == .walking && (displayedStep == nil || displayedStep?.kind == .straight) {
                                Image(systemName: "figure.walk")
                                    .font(.system(size: 36, weight: .bold))
                                    .foregroundStyle(.white)
                                    .accessibilityHidden(true)
                            } else {
                                Image(systemName: displayedStep?.kind.symbol ?? instructionIcon)
                                    .font(.system(size: 36, weight: .bold))
                                    .foregroundStyle(.white)
                                    .accessibilityHidden(true)
                            }
                        }
                        .frame(width: 48, height: 48)

                        VStack(alignment: .leading, spacing: 2) {
                            if let step = displayedStep {
                                HStack(spacing: 6) {
                                    if !signboardHasReference, let ref = step.roadRef, !ref.isEmpty {
                                        RoadShieldBadge(
                                            display: ref,
                                            kind: step.roadReferences.first {
                                                RoadLabel.areEquivalent($0.display, ref)
                                            }?.kind ?? .unknown
                                        )
                                    }
                                    if !signboardHasExit, step.kind != .roundabout, let exit = step.exitNumber, exit > 0 {
                                        exitBadge("Exit \(exit)")
                                    } else if !signboardHasExit, step.kind != .roundabout,
                                              let exitNumber = step.signpost?.exitNumber, !exitNumber.isEmpty {
                                        exitBadge("Exit \(exitNumber)")
                                    }
                                }

                                Text(step.presentationInstruction)
                                    .font(.system(size: 19, weight: .bold))
                                    .foregroundStyle(.white)
                                    .lineLimit(dynamicType.isAccessibilitySize ? nil : 2)
                                    .minimumScaleFactor(0.84)
                                    .accessibilityIdentifier("navigationCurrentManeuver.\(step.kind.rawValue)")

                                if showsRichContext, let towards = step.signpost?.primaryLabel, !towards.isEmpty {
                                    Text(towards)
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(Color.white.opacity(0.86))
                                        .lineLimit(1)
                                }
                            } else {
                                Text(stateLabel)
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.white)
                            }

                            if !isPreviewing {
                                if let message = session.message {
                                    Text(message.label).font(.caption).foregroundStyle(Color.white.opacity(0.86))
                                } else if offline {
                                    Label("No internet connection", systemImage: "wifi.slash")
                                        .font(.caption)
                                        .foregroundStyle(Color.white.opacity(0.86))
                                }
                                if session.state == .gpsUnavailable, let time = session.lastFixTime {
                                    TimelineView(.periodic(from: .now, by: 2)) { context in
                                        let seconds = max(0, Int(context.date.timeIntervalSince(time)))
                                        Text("Last reliable fix \(seconds) seconds ago")
                                            .font(.caption)
                                            .foregroundStyle(Color.white.opacity(0.88))
                                    }
                                }
                                if let reached = session.waypointReached, session.state != .arrived {
                                    Label { Text("Reached \(reached)") } icon: {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(NovaPalette.mintAccent)
                                    }
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        if let distance = displayedDistance, displayedStep != nil {
                            Rectangle()
                                .fill(Color.white.opacity(0.30))
                                .frame(width: 1, height: 42)
                                .accessibilityHidden(true)

                            Text(mapSettings.units.navigationDistance(meters: distance, locale: locale))
                                .font(.system(size: 26, weight: .heavy, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                        }
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 13)
                    .frame(minHeight: 78)
                    .id(displayedStep?.id)
                    .transition(maneuverTransition)
                }
                .modifier(ManeuverSwipe(
                    enabled: showsGuidance && maneuvers.count > 1,
                    onInteraction: { maneuverPreview.setInteracting($0) },
                    onStep: { direction in
                        guard maneuverPreview.state.isInteracting else { return }
                        stepPreview(direction)
                    }
                ))
                .clipped()
                .accessibilityElement(children: .combine)
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: stepPreview(1)
                    case .decrement: stepPreview(-1)
                    @unknown default: break
                    }
                }
                .accessibilityIdentifier("navigationInstruction")
            }
            .background(NovaPalette.primaryFillGradient(for: colorScheme),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(
                        isPreviewing
                            ? NovaPalette.cyanEdge
                            : (colorScheme == .dark ? NovaPalette.cyanEdge.opacity(0.68) : Color.white.opacity(0.24)),
                        lineWidth: isPreviewing ? 2 : (colorScheme == .dark ? 1.5 : 0.75)
                    )
                    .allowsHitTesting(false)
            )
            .shadow(color: Color(red: 0.024, green: 0.282, blue: 0.965).opacity(colorScheme == .dark ? 0.42 : 0.28),
                    radius: 14, y: 4)

            // 2. Lane Guidance Strip (verified driving lanes ONLY, Refs 03 & 08)
            if let lanes = displayedLanes {
                VStack(alignment: .leading, spacing: 3) {
                    if lanes.contextID != nil {
                        HStack(spacing: 6) {
                            Text("Lanes ahead")
                            if let distance = session.progress?.straightThroughDistance {
                                Text(mapSettings.units.navigationDistance(meters: distance, locale: locale))
                                    .monospacedDigit()
                            }
                        }
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(NovaPalette.textSecondary)
                        .padding(.horizontal, 8)
                    }
                    LaneGuidanceStripView(guidance: lanes, onDarkBackground: true)
                }
                .padding(.horizontal, 8)
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            if let signboard, let displayedStep {
                HighwaySignboardView(
                    signpost: signboard,
                    maneuverKind: displayedStep.kind,
                    countryCode: GlobalRegionEngine.countryCode(at: displayedStep.location),
                    onDarkBackground: colorScheme == .dark
                )
                .transition(.move(edge: .top).combined(with: .opacity))
            }

            // 3. Separate "Then" / "Poté" Next-Step Pill (Refs 03, 08, 09)
            if showsGuidance, !isPreviewing, presentationMode != .minimal,
               let next = session.progress?.following,
               let current = session.progress?.current, next.offset - current.offset <= 1_500 {
                let nextDist = max(0, next.offset - current.offset)
                HStack(spacing: 8) {
                    Text("Then")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.textSecondary)
                    if let details = next.roundabout {
                        RoundaboutIconView(details: details, foregroundColor: NovaPalette.textPrimary, size: 20)
                    } else {
                        Image(systemName: next.kind.symbol)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                    }
                    if let ref = next.roadRef, !ref.isEmpty {
                        RoadShieldBadge(
                            display: ref,
                            kind: next.roadReferences.first {
                                RoadLabel.areEquivalent($0.display, ref)
                            }?.kind ?? .unknown
                        )
                    }
                    Text(next.presentationInstruction)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .lineLimit(dynamicType.isAccessibilitySize ? nil : 1)
                    Spacer(minLength: 4)
                    if nextDist >= 20 {
                        Text(mapSettings.units.navigationDistance(meters: nextDist, locale: locale))
                            .font(.subheadline.weight(.semibold).monospacedDigit())
                            .foregroundStyle(NovaPalette.textSecondary)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(
                    colorScheme == .dark ? NovaPalette.panel.opacity(0.92) : Color.white.opacity(0.96),
                    in: Capsule()
                )
                .overlay(
                    Capsule().strokeBorder(
                        colorScheme == .dark ? NovaPalette.cyanEdge.opacity(0.32) : NovaPalette.cardBorder,
                        lineWidth: 1
                    )
                )
                .shadow(color: .black.opacity(colorScheme == .dark ? 0.32 : 0.08), radius: 8, y: 2)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
    }

    private var maneuverTransition: AnyTransition {
        if reduceMotion { return .opacity }
        let comesFromTrailing = (maneuverSwipeDirection > 0) == (layoutDirection == .leftToRight)
        return .asymmetric(insertion: .move(edge: comesFromTrailing ? .trailing : .leading),
                           removal: .move(edge: comesFromTrailing ? .leading : .trailing))
    }

    private func exitBadge(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(NovaPalette.accent)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(NovaPalette.inset, in: Capsule())
    }

    private func liveDiagnosticsBar(_ progress: NavigationProgress) -> some View {
        let conf = Int((progress.matchConfidence * 100).rounded())
        let dist = progress.distanceFromRoute.isFinite ? "\(Int(progress.distanceFromRoute.rounded()))m" : "â€“"
        let preview = previewIndex.metrics
        let previewText = "pv \(preview.rebuilds)r/\(preview.targetHits)h/\(preview.targetMisses)m/\(String(format: "%.1f", preview.lastRebuildMilliseconds))ms"
        return Text("\(session.activeProvider.shortName) Â· \(progress.offRouteState.rawValue) Â· conf \(conf)% Â· d=\(dist) Â· off=\(Int(progress.offset))m Â· \(previewText)")
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.black.opacity(0.75), in: Capsule())
            .accessibilityIdentifier("navigationLiveDiagnostics")
    }

    // MARK: - Current Street Pill

    private func currentStreetPill(_ name: String) -> some View {
        Text(verbatim: name)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .background(NovaPalette.streetPillFill, in: Capsule())
            .overlay(Capsule().strokeBorder(NovaPalette.accent, lineWidth: 1.5))
            .shadow(color: .black.opacity(0.16), radius: 8, y: 3)
            .accessibilityIdentifier("roadCurrentName")
    }

    // MARK: - Right-Side Floating Circular Controls (Refs 03, 04, 08, 09)

    private var compassRelevant: Bool {
        let normalized = NavigationMath.angle(liveMapHeading)
        return min(normalized, 360 - normalized) > 6 || activeOrientationMode != .northUp
    }

    private var floatingMapButtons: some View {
        VStack(spacing: 8) {
            if compassRelevant {
                CompassControlButton(
                    mapHeading: liveMapHeading,
                    orientation: activeOrientationMode,
                    size: 48
                ) {
                    NovaHaptics.selection(enabled: mapSettings.haptics)
                    handleNavigationCompassTap()
                }
            }

            Button {
                NovaHaptics.selection(enabled: mapSettings.haptics)
                withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                    showLayersOverlay.toggle()
                }
            } label: {
                Image(systemName: "square.3.layers.3d")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .novaGlassCircle(size: 48)
            }
            .buttonStyle(NovaPressButtonStyle())
            .accessibilityLabel("Map layers")
            .accessibilityIdentifier("mapLayersButton")

            Button {
                NovaHaptics.selection(enabled: mapSettings.haptics)
                follow()
            } label: {
                Image(systemName: "location.fill")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(colorScheme == .dark ? NovaPalette.cyanEdge : NovaPalette.accent)
                    .novaGlassCircle(size: 48)
            }
            .buttonStyle(NovaPressButtonStyle())
            .accessibilityLabel(LocalizedStringKey(maneuverPreview.isPreviewing
                ? "Resume guidance" : "Return to navigation camera"))
            .accessibilityIdentifier("navigationRecentre")

            Button {
                setDrawerExpanded(!drawerExpanded)
            } label: {
                Image(systemName: "ellipsis")
                    .font(.body.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .novaGlassCircle(size: 48)
            }
            .buttonStyle(NovaPressButtonStyle())
            .accessibilityLabel("Navigation options")
            .accessibilityIdentifier("navigationOptions")
        }
    }

    // MARK: - Upper-Right Speed Limit & Current Speed + Upper-Left Road Alerts (Refs 03 & 08)

    private var upperDrivingInstrumentsRow: some View {
        let speed = session.state == .gpsUnavailable ? nil : session.frame?.speed
        return HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                if let road = session.road.details {
                    RoadAlertCard(info: road, options: session.roadOptions, units: mapSettings.units,
                                  locale: locale, speed: speed, navigation: session.settings)
                }
                if let road = session.road.details {
                    RoadContextView(info: road, options: session.roadOptions, units: mapSettings.units,
                                    locale: locale, navigation: session.settings, includeRoadName: false)
                }
            }
            .frame(maxWidth: 230, alignment: .leading)

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 8) {
                if session.settings.road.showLimit, let limit = session.road.details?.limit, let numeric = limit.numeric {
                    RoadSpeedSign(value: numeric.value, unit: numeric.symbol)
                }
                speedReadout(speed)
            }
        }
    }

    private func speedReadout(_ speed: Double?) -> some View {
        let overspeed = session.settings.road.warnOverspeed && session.road.details?.overspeed == true
        let normalSpeedColor: Color = colorScheme == .dark ? NovaPalette.mintBright : NovaPalette.textPrimary
        return VStack(spacing: -2) {
            if let speed {
                let display = session.settings.speedPresentation(speed, locale: locale)
                Text(display.amount)
                    .font(.system(size: 21, weight: .heavy, design: .rounded).monospacedDigit())
                Text(display.unit)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(overspeed ? Color.white.opacity(0.92) : NovaPalette.textSecondary)
            } else {
                Text("–").font(.title3.weight(.bold)).foregroundStyle(NovaPalette.textSecondary)
            }
        }
        .foregroundStyle(overspeed ? Color.white : normalSpeedColor)
        .frame(width: 56, height: 56)
        .background {
            if overspeed {
                Circle()
                    .fill(NovaPalette.destructiveGradient)
                    .shadow(color: NovaPalette.critical.opacity(0.45), radius: 8, y: 3)
            } else {
                Circle()
                    .fill(colorScheme == .dark ? NovaPalette.panel.opacity(0.94) : Color.white.opacity(0.96))
                    .overlay(
                        Circle().strokeBorder(
                            colorScheme == .dark ? NovaPalette.cyanEdge.opacity(0.55) : NovaPalette.cardBorder,
                            lineWidth: 1.25
                        )
                    )
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.40 : 0.14), radius: 8, y: 3)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(LocalizedStringKey(overspeed ? "Speed limit exceeded" : speed == nil ? "Speed unavailable" : "Current speed"))
        .accessibilityValue(Text(verbatim: speed.map {
            let display = session.settings.speedPresentation($0, locale: locale)
            return "\(display.amount) \(display.unit)"
        } ?? ""))
        .accessibilityIdentifier("navigationSpeed")
    }

    // MARK: - Compact 1-Row Telemetry Bar + Expandable Drawer

    private func bottomPanel(availableHeight: CGFloat) -> some View {
        InteractivePanel(
            detents: [0, min(drawerHeight, max(0, availableHeight * 0.45))],
            selection: drawerExpanded ? 1 : 0, freePosition: $freeDrawerPosition,
            allowsDrag: true, scrollID: AnyHashable("navigationDrawer"),
            onSelection: { setDrawerExpanded($0 == 1) },
            onDragCommit: { preset, position in
                commitDrawerDrag(expanded: preset == 1, position: position)
            },
            onDraggingChanged: { drawerDragging = $0 },
            onSettledHeight: { if abs(bottomBarHeight - $0) > 2 { bottomBarHeight = $0 } }
        ) {
          VStack(spacing: 0) {
            Capsule()
                .fill(.secondary.opacity(0.38))
                .frame(width: 36, height: 4)
                .padding(.top, 8)
                .padding(.bottom, 6)

            VStack(alignment: .leading, spacing: 10) {
                if let offer = session.offer { offerView(offer) }
                stateActions

                // Primary Telemetry Bar (Refs 03, 04, 08, 09)
                if session.guided, session.mode == .transit, let transit = session.transitProgress, session.state != .arrived {
                    TransitBottomSheetView(
                        snapshot: transit,
                        locale: locale,
                        expanded: drawerExpanded,
                        onStep: { forward in session.stepTransitLeg(forward: forward) }
                    )
                } else {
                    HStack(spacing: 10) {
                        if session.guided, let progress = session.progress, session.state != .arrived && session.state != .paused {
                            compactMetrics(progress)
                        } else if session.state == .arrived, let destination = session.destination {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Destination reached").font(.caption.weight(.bold)).foregroundStyle(NovaPalette.positive)
                                Text(destination.title).font(.headline.weight(.bold)).foregroundStyle(NovaPalette.textPrimary).lineLimit(1)
                            }
                            Spacer(minLength: 4)
                        } else if !session.guided {
                            FreeDriveBottomBar(currentRoadTitle: currentRoadTitle) {
                                session.end()
                                planDrive()
                            }
                        } else {
                            Text(stateLabel).font(.headline.weight(.bold)).foregroundStyle(NovaPalette.textPrimary)
                            Spacer(minLength: 4)
                        }

                        if session.guided && session.state != .arrived {
                            // Voice mute/unmute button (Refs 03, 08, 09)
                            Button {
                                NovaHaptics.selection(enabled: mapSettings.haptics)
                                session.pauseVoice()
                            } label: {
                                Image(systemName: session.voicePaused ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(session.voicePaused ? NovaPalette.critical : NovaPalette.textPrimary)
                                    .frame(width: 44, height: 44)
                                    .background(NovaPalette.cardElevated, in: Circle())
                                    .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                            }
                            .buttonStyle(NovaPressButtonStyle())
                            .accessibilityLabel(LocalizedStringKey(session.voicePaused ? "Resume voice" : "Pause voice"))
                            .accessibilityIdentifier("navigationVoiceToggle")

                            // Route Overview button (Refs 03, 08, 09)
                            if session.geometry != nil {
                                Button {
                                    NovaHaptics.selection(enabled: mapSettings.haptics)
                                    if camera == .routeOverview {
                                        follow()
                                    } else {
                                        showOverview()
                                    }
                                } label: {
                                    Image(systemName: "scope")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(camera == .routeOverview ? NovaPalette.accent : NovaPalette.textPrimary)
                                        .frame(width: 44, height: 44)
                                        .background(NovaPalette.cardElevated, in: Circle())
                                        .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                                }
                                .buttonStyle(NovaPressButtonStyle())
                                .accessibilityLabel(LocalizedStringKey(camera == .routeOverview ? "Resume guidance" : "Fit route on map"))
                                .accessibilityIdentifier("navigationOverview")
                            }
                        }
                    }
                }

            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
          }
        } detail: {
            VStack(alignment: .leading, spacing: 10) {
                Divider()
                drawerActions
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 12)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                if !drawerDragging, height > 0, abs(drawerHeight - height) > 1 {
                    drawerHeight = height
                }
            }
        }
        .frame(maxWidth: 620)
        .novaGlassSheet(topCornersOnly: true, radius: 28)
        .ignoresSafeArea(.container, edges: .bottom)
        .frame(maxWidth: .infinity)
    }

    private func setDrawerExpanded(_ expanded: Bool) {
        guard drawerExpanded != expanded || freeDrawerPosition != nil else { return }
        NovaHaptics.selection(enabled: mapSettings.haptics)
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.28)) {
            freeDrawerPosition = nil
            drawerExpanded = expanded
        }
    }

    private func commitDrawerDrag(expanded: Bool, position: CGFloat?) {
        var transaction = Transaction(animation: nil)
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            freeDrawerPosition = position
            drawerExpanded = expanded
        }
    }

    private func compactMetrics(_ progress: NavigationProgress) -> some View {
        let modeIcon: String = {
            switch session.mode {
            case .driving: "car.fill"
            case .walking: "figure.walk"
            case .cycling: "bicycle"
            case .transit: "tram.fill"
            }
        }()
        let modeBadgeText: LocalizedStringKey = {
            switch session.mode {
            case .walking: "Walk"
            case .cycling: "Cycle"
            case .driving, .transit: "ETA"
            }
        }()

        return HStack(spacing: 10) {
            // Left mode icon badge (Refs 03, 08, 09)
            Image(systemName: modeIcon)
                .font(.title3.weight(.bold))
                .foregroundStyle(colorScheme == .dark ? NovaPalette.cyanEdge : NovaPalette.accent)
                .frame(width: 44, height: 44)
                .background(
                    (colorScheme == .dark ? NovaPalette.cyanEdge : NovaPalette.accent).opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 13, style: .continuous)
                        .strokeBorder(colorScheme == .dark ? NovaPalette.cyanEdge.opacity(0.40) : Color.clear, lineWidth: 1)
                )
                .accessibilityHidden(true)

            // Remaining duration + badge + remaining distance
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(RouteText.duration(progress.remainingTime, locale: locale))
                        .font(.system(size: 19, weight: .heavy, design: .rounded).monospacedDigit())
                        .foregroundStyle(NovaPalette.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)

                    Text(modeBadgeText)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(colorScheme == .dark ? NovaPalette.mintOnFill : NovaPalette.mintAccent)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(colorScheme == .dark ? NovaPalette.mintBright : NovaPalette.mintSurface, in: Capsule())
                }

                HStack(spacing: 6) {
                    Text(mapSettings.units.navigationDistance(meters: progress.remainingDistance, locale: locale))
                        .font(.subheadline.weight(.medium).monospacedDigit())
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(1)
                    if mapSettings.integrateTrafficIntoRoute, mapSettings.showTrafficDelays,
                       let delayText = activeTraffic?.formattedDelay {
                        Text(delayText)
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(NovaPalette.warning, in: Capsule())
                    }
                }

                if offline || session.needsRefresh || !progress.reliable || session.state == .gpsUnavailable ||
                    (session.etaSourceTime.map { Date().timeIntervalSince($0) > 900 } ?? false) {
                    Label("Last estimate", systemImage: "clock.badge.exclamationmark")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(NovaPalette.warning)
                }
            }

            Rectangle()
                .fill(NovaPalette.cardBorder)
                .frame(width: 1, height: 34)
                .accessibilityHidden(true)

            // Arrival label + tabular ETA clock (Refs 03, 08, 09)
            VStack(alignment: .leading, spacing: 1) {
                Text("Arrival")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(NovaPalette.textSecondary)
                Text(RouteText.clock(progress.eta, locale: locale))
                    .font(.system(size: 19, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(NovaPalette.textPrimary)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)

            Spacer(minLength: 2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func metricColumn(value: String, label: LocalizedStringKey, highlight: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(value)
                .font(.system(.headline, design: .rounded).weight(.bold).monospacedDigit())
                .foregroundStyle(highlight ? NovaPalette.startFill : Color.primary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private var drawerActions: some View {
        VStack(spacing: 10) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                if session.guided && session.state != .arrived && !session.simulated {
                    drawerTile("Stops & itinerary", icon: "list.number", tint: NovaPalette.accent,
                               disabled: session.geometry == nil) {
                        sheet = .waypoints
                    }
                    drawerTile("Repeat instruction", icon: "arrow.counterclockwise", tint: .indigo,
                               disabled: !session.hasLastPrompt) {
                        session.repeatInstruction()
                    }
                    if session.state != .paused && session.state != .stoppedAtWaypoint {
                        drawerTile("Pause navigation", icon: "pause.fill", tint: .orange) {
                            session.pause()
                        }
                    }
                    if session.mode == .driving {
                        drawerTile("Check faster routes", icon: "point.topleft.down.to.point.bottomright.curvepath",
                                   tint: .teal, disabled: session.state != .navigating || session.needsRefresh) {
                            session.alternativePreview()
                        }
                        if let destinationPoint = session.destination?.point,
                           let wazeURL = WazeHandoff.navigationURL(for: destinationPoint) {
                            drawerTile("Open in Waze", icon: "car.fill", tint: .cyan) {
                                openURL(wazeURL)
                            }
                            .accessibilityIdentifier("navigationOpenInWaze")
                        }
                    }
                    if session.remainingTargets.count > 1 {
                        drawerTile("Skip next stop", icon: "forward.end.fill", tint: .purple,
                                   disabled: !session.canModify) {
                            session.skipWaypoint()
                        }
                    }
                }

                drawerTile("Map layers", icon: "square.3.layers.3d", tint: .blue) {
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.24)) {
                        setDrawerExpanded(false)
                        showLayersOverlay = true
                    }
                }
                drawerTile(pitch ? "Switch to 2D" : "Switch to 3D", icon: "cube.fill", tint: NovaPalette.accent) {
                    pitch.toggle()
                    if maneuverPreview.isPreviewing {
                        previewScalePolicy = .preserveManual
                        previewCameraGeneration &+= 1
                        camera = .maneuverPreview
                    }
                }
                .accessibilityIdentifier("navigationPitch")
                drawerTile("Parked car", icon: "car.fill", tint: .indigo) {
                    sheet = .parkedCar
                }
                if session.currentTripSummary != nil || !tripHistory.records.isEmpty {
                    drawerTile("Trip summary", icon: "chart.bar.doc.horizontal", tint: .teal) {
                        sheet = .tripSummary
                    }
                }

                drawerTile("Navigation settings", icon: "gearshape.fill", tint: .secondary) {
                    sheet = .configuration
                }
            }

            if session.guided && session.mode == .driving && session.remainingTargets.count > 1 {
                Text("Waze receives only the final destination. Nova Maps navigation stays active.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if session.guided && !session.canModify && !session.simulated {
                Text("Stop to change waypoints.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            // Prominent red End Navigation button protected inside the expanded drawer
            Button(role: .destructive) {
                NovaHaptics.impact(.medium, enabled: mapSettings.haptics)
                session.end()
            } label: {
                Label("End navigation", systemImage: "xmark.circle.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background(NovaPalette.destructiveGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .shadow(color: NovaPalette.critical.opacity(0.28), radius: 8, y: 3)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("endNavigation")
        }
    }

    private func drawerTile(_ title: LocalizedStringKey, icon: String, tint: Color,
                            disabled: Bool = false, action: @escaping () -> Void) -> some View {
        Button {
            NovaHaptics.selection(enabled: mapSettings.haptics)
            action()
        } label: {
            HStack(spacing: 9) {
                Image(systemName: icon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 30, height: 30)
                    .background(tint.gradient, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
            .novaGlassCard(radius: 14)
            .opacity(disabled ? 0.45 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(disabled)
    }

    @ViewBuilder
    private var stateActions: some View {
        if session.routeEditPending {
            HStack(spacing: 10) {
                ProgressView()
                Text("Updating itinerary")
                    .font(.subheadline)
                Spacer()
                Button("Cancel", role: .cancel) { session.cancelPendingRouteRequest() }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("navigationCancelChange")
            }
            .accessibilityIdentifier("navigationRouteEditPending")
        } else if session.state == .recalculating {
            Button("Cancel change", systemImage: "xmark.circle") {
                session.cancelPendingRouteRequest()
            }
            .buttonStyle(.bordered)
            .font(.caption.weight(.bold))
            .accessibilityIdentifier("navigationCancelChange")
        }
        if session.state == .startMismatch || session.needsRefresh && session.state == .navigating {
            Button("Recalculate from here", systemImage: "arrow.clockwise") { session.replanFromHere() }
                .buttonStyle(.borderedProminent)
                .disabled(session.simulated)
        }
        if let arrived = session.arrivedTarget {
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(session.stayedAtWaypoint
                         ? LocalizedStringKey("Staying at \(arrived.title)")
                         : LocalizedStringKey("Arrived at \(arrived.title)"))
                        .font(.subheadline.weight(.bold))
                } icon: {
                    Image(systemName: session.stayedAtWaypoint ? "pause.circle.fill" : "checkmark.circle.fill")
                        .foregroundStyle(session.stayedAtWaypoint ? NovaPalette.warning : NovaPalette.positive)
                }
                if let visit = arrived.plannedVisitSeconds, visit > 0 {
                    Text("Planned visit \(RouteText.duration(visit, locale: locale))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let next = session.targetAfterArrival {
                    Text("Next: \(next.title)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let duration = session.nextLegDuration {
                    Text("Next leg \(RouteText.duration(duration, locale: locale))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                VStack(spacing: 8) {
                    Button {
                        if session.stayedAtWaypoint { session.continueAfterStay() }
                        else { session.continueFromWaypoint() }
                    } label: {
                        Label("Continue navigation", systemImage: "location.fill")
                    }
                    .buttonStyle(NovaPrimaryActionStyle())
                    HStack(spacing: 8) {
                        if !session.stayedAtWaypoint {
                            Button("Stay at stop") { session.stayAtWaypoint() }
                                .buttonStyle(.bordered)
                        }
                        Button("Edit remaining stops") { sheet = .waypoints }
                            .buttonStyle(.bordered)
                        Button("End navigation", role: .destructive) { session.end() }
                            .buttonStyle(.bordered)
                    }
                    .controlSize(.large)
                }
                .font(.caption.weight(.bold))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .novaGlassCard(radius: 16, highlighted: true)
        }
        if session.state == .paused && !session.stayedAtWaypoint {
            Button("Resume navigation", action: session.resume)
                .buttonStyle(.borderedProminent)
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
        if session.state == .arrived, session.currentTripSummary != nil {
            Button("View trip summary", systemImage: "chart.bar.doc.horizontal") {
                sheet = .tripSummary
            }
            .buttonStyle(.bordered)
        }
    }

    private func offerView(_ offer: NavigationOffer) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "bolt.fill").foregroundStyle(NovaPalette.positive)
                Text("Save about \(RouteText.duration(offer.secondsSaved, locale: locale))")
                    .font(.subheadline.weight(.bold))
            }
            if abs(offer.distanceChange) > 25 {
                let difference = mapSettings.units.navigationDistance(meters: abs(offer.distanceChange), locale: locale)
                if offer.distanceChange > 0 {
                    Text("\(difference) farther").font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("\(difference) shorter").font(.caption).foregroundStyle(.secondary)
                }
            }
            if let arrival = offer.route.arrival {
                HStack(spacing: 10) {
                    Text("New final arrival \(RouteText.clock(arrival, locale: locale))")
                    if let current = session.progress?.eta {
                        let delta = arrival.timeIntervalSince(current)
                        if abs(delta) >= 60 {
                            Text(delta < 0
                                 ? "\(RouteText.duration(abs(delta), locale: locale)) earlier"
                                 : "\(RouteText.duration(abs(delta), locale: locale)) later")
                                .foregroundStyle(delta < 0 ? NovaPalette.positive : .orange)
                        }
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            HStack(spacing: 8) {
                Button("Preview") { showOverview() }.buttonStyle(.bordered)
                Button("Use route") { session.acceptOffer(); follow() }.buttonStyle(.borderedProminent)
                Button("Dismiss", action: session.rejectOffer).buttonStyle(.bordered)
            }
            .font(.caption.weight(.bold))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 16, highlighted: true)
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
                    Button("\(rate.formatted())Ă—") { simulator.playbackRate = rate }
                }
            }
        } label: {
            Label("Simulation controls", systemImage: "playpause.fill")
                .labelStyle(.iconOnly)
                .font(.caption.weight(.bold))
                .foregroundStyle(.primary)
                .novaGlassCircle(size: 36)
        }
        .accessibilityIdentifier("simulationControls")
    }
    #endif

    private var navigationTrafficState: TrafficRenderState {
        TrafficRenderState.resolve(
            integrated: session.guided && session.mode == .driving && mapSettings.integrateTrafficIntoRoute,
            appleFallback: mapSettings.appleNativeTrafficFallback,
            provider: session.activeProvider, snapshot: activeTraffic, now: max(trafficDisplayTime, Date())
        )
    }

    private var navigationTrafficSource: TrafficDataSource {
        activeTraffic?.source ?? (session.activeProvider == .apple ? .appleNativeMapLayer : .none)
    }

    private func startTrafficLoop() {
        trafficRefreshTask?.cancel()
        trafficRefreshTask = nil
        guard session.allowsOptionalTrafficRefresh else { return }
        guard session.guided, session.mode == .driving, mapSettings.integrateTrafficIntoRoute,
              let route = session.activeRoute else {
            activeTraffic = nil
            return
        }
        trafficRefreshTask = Task {
            await fetchActiveTraffic()
            // Audit F-016: Do not run a periodic 90s polling loop when no structured traffic adapter
            // is enabled or covers the current route.
            let hasStructured = await GlobalTrafficCoordinator.shared.hasStructuredAdapter(for: route)
            guard hasStructured else { return }
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(90)) } catch { return }
                guard !Task.isCancelled else { return }
                await fetchActiveTraffic()
            }
        }
    }

    private func fetchActiveTraffic() async {
        guard scenePhase == .active, session.allowsOptionalTrafficRefresh else { return }
        guard session.guided, session.mode == .driving, let route = session.activeRoute else {
            if activeTraffic != nil {
                activeTraffic = nil
                redraw(force: true)
            }
            return
        }
        #if DEBUG
        let debugPreview = mapSettings.debugTrafficPreview
        #else
        let debugPreview = false
        #endif
        let provider = DefaultRouteTrafficProvider(allowDebugPreview: debugPreview)
        let snapshot = await provider.traffic(for: route, mode: session.mode)
        guard !Task.isCancelled, session.routeID == route.id, mapSettings.integrateTrafficIntoRoute else { return }
        // Audit F-016: Ignore timestamp-only changes so identical traffic data never forces a map redraw.
        let accepted = RouteTrafficSnapshot.accepting(snapshot, keeping: activeTraffic, routeID: route.id)
        let visuallyUnchanged = accepted?.hasEquivalentVisualContent(to: activeTraffic) ?? (activeTraffic == nil)
        activeTraffic = accepted
        trafficDisplayTime = Date()
        recordActiveTraffic()
        if !visuallyUnchanged {
            redraw(force: true)
        }
    }

    private func recordActiveTraffic() {
        session.log.recordTraffic(activeTraffic, showsAppleFallback: navigationTrafficState == .appleCorridorFallback)
    }

    private func redraw(force: Bool) {
        let offset = session.geometryOffset
        guard scenePhase == .active,
              force || abs((drawnOffset ?? 0) - offset) >= (session.mode == .walking ? 8 : 15) else { return }
        drawnOffset = offset
        guard let geometry = session.geometry else {
            if session.state != .recalculating && session.state != .gpsUnavailable {
                drawing = RouteMapContent()
            }
            return
        }
        var content = RouteMapContent()
        if let offer = session.offer {
            content.paths.append(.init(id: offer.route.id, geometry: offer.route.legs.map(\.option.geometry),
                                       style: .alternative))
        }
        if session.mode == .transit, let route = session.activeRoute, route.isTransit {
            for leg in route.transitLegs {
                let style: RouteMapContent.Path.Style = leg.kind == .walk
                    ? .walking : .transit(hexColor: TransitModePalette.pathColor(for: leg))
                content.paths.append(.init(id: leg.id, geometry: [leg.geometry], style: style))
            }
        } else {
            // Cache the static full route polyline per routeID so GPS ticks only slice the traveled segment.
            if cachedRouteID != session.routeID || cachedFullPaths.isEmpty {
                cachedRouteID = session.routeID
                if session.mode == .driving, let route = session.activeRoute {
                    cachedFullPaths = route.legs.map(\.option.geometry)
                } else {
                    cachedFullPaths = geometry.paths(from: 0, through: geometry.length)
                }
            }
            let style: RouteMapContent.Path.Style
            switch session.mode {
            case .walking: style = .walking
            case .cycling: style = .cycling
            case .driving: style = navigationTrafficState == .appleCorridorFallback ? .selectedTrafficCorridor : .driving
            case .transit: style = .selected
            }
            if !cachedFullPaths.isEmpty {
                content.paths.append(.init(id: session.routeID, geometry: cachedFullPaths, style: style))
            }
            if style == .driving {
                let segments = navigationTrafficState == .segmentedActive ? activeTraffic?.segments ?? [] : []
                let paints = DrivingRoutePaint.make(
                    legs: cachedFullPaths, segments: segments, traveledMeters: geometry.paintOffset(at: offset)
                )
                content.drivingPaint[session.routeID] = paints
                content.appendDrivingBands(routeID: session.routeID, paints: paints)
            } else {
                let traveled = geometry.paths(from: 0, through: offset)
                if !traveled.isEmpty { content.paths.append(.init(id: traveledID, geometry: traveled, style: .traveled)) }
            }
            if session.mode == .driving, mapSettings.integrateTrafficIntoRoute, mapSettings.showTrafficIncidents,
               let traffic = activeTraffic, !traffic.isStale() {
                for incident in traffic.incidents {
                    let delayText = mapSettings.showTrafficDelays ? traffic.formattedDelay : nil
                    content.markers.append(.init(point: incident.point, title: incident.title,
                                                 kind: .trafficIncident(severity: incident.severity, delayText: delayText)))
                }
            }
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

    private func handleNavigationCompassTap() {
        let normalized = NavigationMath.angle(liveMapHeading)
        let rotatedAway = min(normalized, 360 - normalized) > 6
        if camera == .freeExploration && rotatedAway && activeOrientationMode == .northUp {
            recenterNonce = UUID()
            camera = .recentering
            return
        }
        _ = mapSettings.toggleOrientation(for: session.mode, freeDrive: !session.guided)
        if camera == .maneuverPreview {
            // Automatic preview follows the requested orientation. Manual ownership is left
            // untouched so the compass never acts as an unrelated recenter.
            previewScalePolicy = .preserveManual
            previewCameraGeneration &+= 1
            camera = .maneuverPreview
        } else if camera == .following {
            // Smoothly animate orientation change without disrupting following mode.
            recenterNonce = UUID()
            camera = .recentering
        }
    }

    private func showOverview() {
        guard let geometry = session.geometry else { return }
        camera = .routeOverview
        recentre?.cancel()
        let remaining = geometry.paths(from: session.geometryOffset, through: geometry.length).flatMap { $0 }
        let alternative = session.offer?.route.legs.flatMap(\.option.geometry) ?? []
        fit = RouteCameraRequest(points: (session.frame.map { [$0.position] } ?? []) + remaining + alternative)
    }

    private func previewCapsule(_ title: LocalizedStringKey, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.subheadline.weight(.bold))
            .foregroundStyle(NovaPalette.actionForeground)
            .padding(.horizontal, 14)
            .frame(minHeight: 38)
            .background(NovaPalette.actionFill, in: Capsule())
            .shadow(color: NovaPalette.accent.opacity(0.28), radius: 8, y: 3)
    }

    private func stepPreview(_ direction: Int) {
        guard session.validInstructions, session.mode != .transit else { return }
        let maneuvers = upcomingManeuvers
        guard maneuvers.count > 1 else { return }
        let previous = maneuverPreview.previewedManeuverID
        let wasManual = camera == .maneuverPreviewManual
        guard direction > 0 || previous != nil else { return }
        maneuverSwipeDirection = direction
        withAnimation(reduceMotion ? nil : .snappy(duration: 0.26)) {
            let next = direction > 0
                ? maneuverPreview.stepForward(maneuvers: maneuvers, routeID: session.routeID)
                : maneuverPreview.stepBackward(maneuvers: maneuvers, routeID: session.routeID)
            if let next, next.id != previous {
                NovaHaptics.selection(enabled: mapSettings.haptics)
                recentre?.cancel()
                fit = nil
                // A new selection is the only ordinary action that ends manual ownership. The
                // controller preserves the user-selected zoom factor and reframes the junction.
                previewScalePolicy = wasManual ? .preserveManual : .defaultFraming
                previewCameraGeneration &+= 1
                camera = .maneuverPreview
                previewIndex.prepare(around: next.id)
            } else if next == nil && previous != nil {
                exitManeuverPreview()
            }
        }
    }

    private func recenterPreview() {
        guard maneuverPreview.isPreviewing else { return }
        // Explicit recenter restores the automatic preview framing but keeps the maneuver selected.
        previewScalePolicy = .defaultFraming
        previewCameraGeneration &+= 1
        camera = .maneuverPreview
    }

    private var previewSpeed: Double? {
        guard session.state == .navigating || session.state == .simulation else { return nil }
        return session.frame?.speed
    }

    private var previewInactivityDeadline: ContinuousClock.Instant? {
        ManeuverPreviewAutoReturnPolicy.inactivityDeadline(state: maneuverPreview.state,
                                                            mode: session.mode, speed: previewSpeed)
    }

    private func exitManeuverPreview(reason: ManeuverPreviewAutoReturnReason = .manualReturn) {
        session.log.note(state: session.state, progress: nil, event: "maneuverPreview.\(reason.rawValue)")
        previewScalePolicy = .defaultFraming
        maneuverPreview.exit()
        follow()
    }

    private func evaluateManeuverPreviewAutoReturn(readingNewFix: Bool = false) {
        guard maneuverPreview.isPreviewing else { return }
        if let reason = maneuverPreview.validate(routeID: session.routeID, maneuvers: upcomingManeuvers) {
            exitManeuverPreview(reason: reason)
            return
        }
        let progress = session.progress
        let accuracy = session.frame?.horizontalAccuracy ?? -1
        var approaching = false
        if readingNewFix {
            let usable = progress?.reliable == true && session.frame?.isEstimated == false &&
                session.frame?.deviation == nil && previewSpeed != nil &&
                (progress?.routeMatchState == .onRoute || progress?.routeMatchState == .withinPedestrianCorridor)
            approaching = maneuverPreview.observeApproach(
                maneuverID: usable ? progress?.current?.id : nil,
                distance: progress?.maneuverDistance, accuracy: accuracy
            )
        }
        if let reason = ManeuverPreviewAutoReturnPolicy.shouldAutoReturn(
            state: maneuverPreview.state,
            mode: session.mode,
            speed: previewSpeed,
            realManeuverDistance: progress?.maneuverDistance,
            realManeuverKind: progress?.current?.kind,
            gpsAccuracy: accuracy,
            isApproaching: approaching
        ) {
            exitManeuverPreview(reason: reason)
        }
    }

    private func follow() {
        guard camera != .recentering else { return }
        recentre?.cancel()
        fit = nil
        maneuverPreview.exit()
        previewScalePolicy = .defaultFraming
        if camera == .following { return }
        recenterNonce = UUID()
        camera = .recentering
    }

    private var mapPlaceCandidate: NavigationPlaceCandidate? {
        if case let .mapPlace(candidate) = sheet { return candidate }
        return nil
    }

    private func selectMapFeature(_ feature: MKMapFeatureAnnotation) {
        guard let point = GeoPoint(coordinate: feature.coordinate) else { return }
        let placeholder = NavigationPlaceCandidate(
            waypoint: RouteWaypoint.coordinate(point,
                                                title: feature.title ?? String(localized: "Selected place")),
            subtitle: nil,
            category: feature.pointOfInterestCategory
        )
        sheet = .mapPlace(placeholder)
        mapFeatureTask?.cancel()
        mapFeatureTask = Task { @MainActor in
            let request = MKMapItemRequest(mapFeatureAnnotation: feature)
            do {
                let item = try await withTaskCancellationHandler {
                    try await request.mapItem
                } onCancel: {
                    Task { @MainActor in request.cancel() }
                }
                guard !Task.isCancelled, let current = mapPlaceCandidate,
                      current.id == placeholder.id else { return }
                var waypoint = current.waypoint
                waypoint.title = item.name ?? waypoint.title
                waypoint.reference = item.identifier.map { .applePlace($0.rawValue) }
                    ?? waypoint.reference
                waypoint.isParking = item.pointOfInterestCategory == .parking
                sheet = .mapPlace(NavigationPlaceCandidate(
                    id: current.id,
                    waypoint: waypoint,
                    subtitle: item.placemark.title,
                    category: item.pointOfInterestCategory,
                    isResolved: true
                ))
            } catch {
                // The placeholder remains usable even when richer MapKit metadata is unavailable.
            }
        }
    }

    private func selectDroppedPin(_ point: GeoPoint) {
        let waypoint = RouteWaypoint.coordinate(point,
                                                title: String(localized: "Dropped pin"))
        sheet = .mapPlace(NavigationPlaceCandidate(
            waypoint: waypoint,
            subtitle: point.copyText,
            category: nil,
            isResolved: true
        ))
    }

    private func gesture(_ active: Bool) {
        guard camera != .routeOverview else { return }
        recentre?.cancel()
        if maneuverPreview.isPreviewing {
            maneuverPreview.setInteracting(active)
            if active {
                // First gesture takes manual ownership. The selected maneuver and preview marker
                // stay untouched; GPS and metadata updates can no longer write the camera.
                camera = .maneuverPreviewManual
            }
            // Gesture completion deliberately keeps `.maneuverPreviewManual`. Only an explicit
            // recenter, a new selection, return to navigation, safety return or route replacement
            // may hand the camera back.
            return
        }
        camera = .freeExploration
        if !active && session.settings.value.resumeCamera {
            let time = session.settings.value.resumeSeconds
            recentre = Task {
                do { try await Task.sleep(for: .seconds(time)) } catch { return }
                if camera == .freeExploration { follow() }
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
        case .rerouteFailed: "Could not recalculate the route."
        case .throttled: "Please wait before requesting another route."
        case .limits: "Stop editing is unavailable or the itinerary is full."
        case .editFailed: "The change failed. The previous itinerary is still open."
        case .expiredOffer: "The faster route offer expired."
        case .deviation: "Position is outside the planned route."
        case .unresolvedStop: "A recovered stop needs verification. Choose or replace it before continuing."
        case .constraintConflict: "The change would violate a hard stop constraint. The previous route is still active."
        }
    }
}
