import Foundation
import Observation

struct RoadDrivingInfo: Equatable {
    struct UpcomingLimit: Equatable {
        let limit: RoadSpeedLimit
        let distance: Double
    }

    let origin: RoadOrigin
    let roadName: String?
    let roadRef: String?
    let structure: RoadStructure?
    let limit: RoadSpeedLimit?
    let upcoming: UpcomingLimit?
    let attributes: RoadAttributes
    let toll: RoadTollStatus
    let overspeed: Bool
    let camera: SpeedCameraEncounter?
    let average: AverageSpeedZoneTracker.Reading?
    let enforcementMarkers: [SpeedEnforcementMarker]
    /// Current-road mapped lane layout only. Never a maneuver recommendation and never shown as
    /// the live navigation lane panel.
    let lanes: LaneGuidance?
    let roadObjects: [RoadObject]
    /// Maneuver-associated independent OSM guidance, only when the approach/departure association
    /// and directed graph connectivity were verified.
    var associatedLanes: LaneGuidance? = nil
    /// Contextual straight-through guidance for a verified junction without a canonical maneuver.
    /// This never advances route progress or creates a navigation maneuver.
    var straightThroughLanes: LaneGuidance? = nil
    var straightThroughDistance: Double? = nil

    /// Canonical signs derived only from typed restrictions and direction-verified mapped objects.
    var signs: [RoadSign] {
        var result = attributes.restrictions.map(RoadSign.restriction)
        for object in roadObjects {
            switch object.kind {
            case .stopSign: result.append(.stop)
            case .giveWay: result.append(.giveWay)
            case let .railwayCrossing(protection): result.append(.railwayCrossing(protection))
            case .trafficSignal: break
            }
        }
        return result
    }
}

@MainActor @Observable
final class NavigationRoadIntelligence {
    enum Coverage: Equatable {
        case idle, loading, available, unavailable, stale
    }

    struct ObjectDiagnostics: Equatable, Encodable {
        enum Phase: String, Encodable {
            case disabled, waiting, gpsRejected, loading, loadFailed, roadUnmatched, matched
        }

        var phase: Phase = .waiting
        var httpStatus: Int?
        var nodes = 0
        var signals = 0
        var stops = 0
        var giveWay = 0
        var crossings = 0
        var matched = 0
        var matchedSignals = 0
        var matchedStops = 0
        var matchedGiveWay = 0
        var matchedCrossings = 0
        var passed = 0
        let queryVersion = OverpassClient.queryVersion

        mutating func record(_ graph: RoadGraph) {
            nodes = graph.indexedNodeCount
            signals = 0
            stops = 0
            giveWay = 0
            crossings = 0
            for node in graph.nodes.values {
                if node.tags?["highway"] == "traffic_signals" { signals += 1 }
                if node.tags?["highway"] == "stop" { stops += 1 }
                if node.tags?["highway"] == "give_way" { giveWay += 1 }
                if node.tags?["railway"] == "level_crossing" { crossings += 1 }
            }
        }
    }

    enum Alert {
        case overspeed
        case camera(SpeedCameraEncounter.Kind)
        case averageSpeedEntered
        case averageSpeedCompleted
    }

    struct LaneDiagnostics: Equatable {
        var source = "none"
        var sourceKind = LaneGuidance.SourceKind.unknown
        var laneCount = 0
        var recommendedCount = 0
        var restrictedCount = 0
        var maneuverID: UUID?
        var approachWayID: Int64?
        var departureWayID: Int64?
        var windowMeters: Double?
        var rejectionReason: String?
        var currentRoadLayout = false
        var nativeReturned = false
        var requested = false
        var straightThroughContextID: String?
        var straightThroughDistance: Double?
    }

    struct EnforcementDiagnostics: Equatable {
        var country: String?
        var policy = "unknown"
        var sections = 0
        var fixed = 0
        var redLight = 0
        var average = 0
        var activeAverageID: Int64?
        var activeAveragePartial = false
        var activeAverageConfidence = 0.0
        var lastCameraKind: String?
        var alertStoreCount = 0
        var expiredAlerts = 0
        var duplicateAlerts = 0
    }

    private(set) var cameraCountry: String?
    private(set) var details: RoadDrivingInfo?
    private(set) var objectDiagnostics = ObjectDiagnostics()
    private(set) var laneDiagnostics = LaneDiagnostics()
    private var lastLoadedTopology: RoadGraph?

    var enforcementDiagnostics: EnforcementDiagnostics {
        var result = EnforcementDiagnostics()
        result.country = cameraCountry
        result.policy = JurisdictionPolicy.decision(in: cameraCountry).rawValue
        if let enforcement {
            result.sections = enforcement.sections.count
            for section in enforcement.sections {
                switch section.kind {
                case .fixedSpeed: result.fixed += 1
                case .redLight: result.redLight += 1
                case .averageSpeed: result.average += 1
                case .mobileEnforcement, .combinedSpeedAndRedLight: break
                }
            }
        }
        if let average = details?.average {
            result.activeAverageID = average.relationID
            result.activeAveragePartial = average.isPartial
            result.activeAverageConfidence = average.confidence
        }
        result.lastCameraKind = details?.camera?.kind.rawValue
        result.alertStoreCount = roadAlerts.alerts.count
        result.expiredAlerts = roadAlerts.expiredCount
        result.duplicateAlerts = roadAlerts.duplicateCount
        return result
    }

    var cachedTopology: RoadGraph? {
        guard let lastLoadedTopology,
              Date().timeIntervalSince(lastLoadedTopology.fetchedAt) < OSMRoadDataProvider.tileLifetime,
              Date().timeIntervalSince(lastLoadedTopology.osmBase) < OSMRoadDataProvider.sourceLifetime else { return nil }
        return lastLoadedTopology
    }
    private(set) var coverage: Coverage = .idle
    @ObservationIgnored private let provider: any RoadIntelligenceProvider
    @ObservationIgnored private let regions = RoadRegionIndex()
    @ObservationIgnored private var recentRegion: (GeoPoint, String?)?
    @ObservationIgnored private var enforcement: SpeedCameraProvider?
    @ObservationIgnored private var roadAlerts = RoadAlertStore()
    @ObservationIgnored private var averageSpeed = AverageSpeedZoneTracker()
    @ObservationIgnored private var alertedCameras = [Int64: ContinuousClock.Instant]()
    @ObservationIgnored private var matcher = RoadNetworkMatcher()
    @ObservationIgnored private var alerts = RoadAlertCoordinator()
    @ObservationIgnored private var graph: RoadGraph?
    @ObservationIgnored private var request: Task<Void, Never>?
    @ObservationIgnored private var pendingTile: RoadTile?
    @ObservationIgnored private var prefetchTask: Task<Void, Never>?
    @ObservationIgnored private var prefetchedTiles: [RoadTile: Date] = [:]
    @ObservationIgnored private var tryAfter = Date.distantPast
    @ObservationIgnored private var lastReliableFix: Date?
    @ObservationIgnored private var generation = UUID()
    @ObservationIgnored private var straightLaneCache: [String: LaneGuidance] = [:]

    init(provider: (any RoadIntelligenceProvider)? = nil) {
        self.provider = provider ?? OSMRoadDataProvider()
    }

    func receive(_ fix: NavigationFix, now: Date, options: NavigationSettings.RoadValues, guided: Bool,
                 routePosition: ((Double) -> GeoPoint?)? = nil,
                 laneRequest: ManeuverLaneResolver.Request? = nil) -> Alert? {
        #if DEBUG
        let allowedSource = !fix.simulated || DebugRoadFixture.enabled
        #else
        let allowedSource = !fix.simulated
        #endif
        guard (options.enabled || fix.simulated), allowedSource else {
            recordObjects(phase: .disabled)
            invalidateFix()
            return nil
        }
        guard abs(now.timeIntervalSince(fix.time)) <= 4, (0.01...22).contains(fix.accuracy) else {
            recordObjects(phase: .gpsRejected)
            invalidateFix()
            return nil
        }
        let country = country(at: fix.point)
        if cameraCountry != country {
            averageSpeed.clear()
            alertedCameras.removeAll()
            if let graph { installEnforcement(graph, now: now) }
        }
        cameraCountry = country
        let permitted = JurisdictionPolicy.permitsMappedEnforcement(in: country)
        guard let tile = RoadTile(at: fix.point, includesEnforcement: permitted && options.camerasEnabled) else {
            invalidateFix()
            return nil
        }
        lastReliableFix = fix.time
        #if DEBUG
        if fix.simulated && graph?.tile != tile {
            graph = try? DebugRoadFixture.graph(tile: tile, now: now)
            if let graph {
                objectDiagnostics.record(graph)
                installEnforcement(graph, now: now)
            }
        }
        #endif
        guard let graph, graph.tile == tile, now.timeIntervalSince(graph.fetchedAt) < OSMRoadDataProvider.tileLifetime,
              now.timeIntervalSince(graph.osmBase) < OSMRoadDataProvider.sourceLifetime else {
            invalidateDetails()
            if !fix.simulated { requestTile(tile, now: now) }
            return nil
        }
        coverage = .available
        guard let match = matcher.receive(fix, graph: graph, now: now), let way = graph.ways[match.edge.wayID] else {
            recordObjects(phase: .roadUnmatched)
            invalidateDetails()
            return nil
        }
        let zone = RoadRegionIndex.timeZone(for: country)
        let limit = SpeedLimitResolver.resolve(way, direction: match.direction, at: fix.time, zone: zone)
        let reliableSpeed = fix.speed.flatMap { value -> Double? in
            guard (0...67).contains(value), let error = fix.speedAccuracy, (0...2.5).contains(error) else { return nil }
            return value
        }
        let alert = alerts.update(speed: options.warnOverspeed ? reliableSpeed : nil,
                                  limit: limit, tolerance: options.tolerance, now: now)
        let upcoming = options.upcomingLimit ? upcomingLimit(graph: graph, match: match, way: way,
                                                             current: limit, at: fix.time, zone: zone) : nil
        let attributes = RoadAttributes.parse(way, direction: match.direction)
        let origin = RoadOrigin(wayID: way.id, fetchedAt: graph.fetchedAt, osmBase: graph.osmBase,
                                tile: graph.tile, direction: match.direction)
        let enforcementEvent = cameraEvents(graph: graph, match: match, way: way, options: options,
                                            permitted: permitted, speed: reliableSpeed)
        let enforcementMarkers = permitted && options.showCameraMarkers
            ? (enforcement?.markers(for: match).filter { options.cameraEnabled($0.kind) } ?? [])
            : []
        let locale = Bundle.main.preferredLocalizations.first ?? "en"
        let roadRef = way.tags["ref"]?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
            ?? way.tags["int_ref"]?.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
        let drivingSide = GlobalRegionEngine.drivingSide(forCountryCode: country)
        let layoutLanes: LaneGuidance? = options.showLaneGuidance
            ? OSMLaneParser.parseLayout(
                tags: way.tags,
                direction: match.direction,
                approachBearingDegrees: match.edge.bearing,
                drivingSide: drivingSide
            )
            : nil
        let laneOutput: ManeuverLaneResolver.Output? = options.showLaneGuidance
            ? laneRequest.map { ManeuverLaneResolver.resolve(graph: graph, request: $0) }
            : nil
        var associatedLanes = laneOutput?.guidance
        var straightThrough: (guidance: LaneGuidance, distance: Double)?
        if options.showLaneGuidance, let laneRequest = laneRequest {
            straightThrough = resolveStraightThroughLanes(graph: graph, match: match, way: way,
                                                          request: laneRequest)
            if let next = laneRequest.maneuvers.first(where: { $0.offset >= laneRequest.offset - 5 }),
               let straight = straightThrough {
                let canonicalDistance = next.offset - laneRequest.offset
                if straight.distance < canonicalDistance {
                    associatedLanes = nil
                } else {
                    straightThrough = nil
                }
            } else {
                straightThrough = nil
            }
        }
        var laneInfo = LaneDiagnostics()
        laneInfo.requested = options.showLaneGuidance
        laneInfo.source = associatedLanes?.source ?? straightThrough?.guidance.source ?? layoutLanes?.source ?? "none"
        laneInfo.sourceKind = associatedLanes?.sourceKind ?? straightThrough?.guidance.sourceKind ?? layoutLanes?.sourceKind ?? .unknown
        laneInfo.laneCount = associatedLanes?.lanesInTravelOrder.count ?? straightThrough?.guidance.lanesInTravelOrder.count
            ?? layoutLanes?.lanesInTravelOrder.count ?? 0
        laneInfo.recommendedCount = associatedLanes?.recommendedLaneCount
            ?? straightThrough?.guidance.recommendedLaneCount ?? 0
        laneInfo.restrictedCount = associatedLanes?.lanesInTravelOrder.filter { $0.isRestricted }.count
            ?? straightThrough?.guidance.lanesInTravelOrder.filter { $0.isRestricted }.count ?? 0
        laneInfo.maneuverID = associatedLanes?.maneuverID
        laneInfo.approachWayID = associatedLanes?.approachWayID ?? straightThrough?.guidance.approachWayID
        laneInfo.departureWayID = associatedLanes?.departureWayID ?? straightThrough?.guidance.departureWayID
        laneInfo.windowMeters = laneOutput?.windowMeters
        laneInfo.rejectionReason = laneOutput?.rejectionReason
        laneInfo.currentRoadLayout = layoutLanes != nil && associatedLanes == nil && straightThrough == nil
        laneInfo.nativeReturned = associatedLanes?.sourceKind.isNativeProvider == true
        laneInfo.straightThroughContextID = straightThrough?.guidance.contextID
        laneInfo.straightThroughDistance = straightThrough?.distance
        if associatedLanes != nil || straightThrough != nil {
            laneInfo.rejectionReason = nil
        }
        if !options.showLaneGuidance {
            laneInfo.rejectionReason = "disabled"
        } else if laneRequest == nil {
            laneInfo.rejectionReason = "mappedLayoutOnly"
        }
        laneDiagnostics = laneInfo
        let alignedRoute = routePosition?(0).map { $0.distance(to: match.position) <= 18 } ?? false
        let roadObjects = RoadObjectsEngine.extractAhead(
            in: graph,
            match: match,
            includeSignals: options.showTrafficSignals,
            includeStops: options.showStopSigns,
            includeCrossings: options.showRailwayCrossings,
            routePosition: alignedRoute ? routePosition : nil
        )
        recordObjects(phase: .matched, matched: roadObjects.count, objects: roadObjects)
        details = RoadDrivingInfo(origin: origin, roadName: way.displayName(language: locale), roadRef: roadRef,
                                  structure: way.structure(),
                                  limit: limit, upcoming: upcoming, attributes: attributes, toll: attributes.toll,
                                  overspeed: alerts.overspeed, camera: enforcementEvent.camera,
                                  average: enforcementEvent.average, enforcementMarkers: enforcementMarkers,
                                  lanes: layoutLanes, roadObjects: roadObjects,
                                  associatedLanes: associatedLanes,
                                  straightThroughLanes: straightThrough?.guidance,
                                  straightThroughDistance: straightThrough?.distance)
        if alert { return .overspeed }
        return enforcementEvent.alert
    }

    /// Builds contextual straight-through guidance only when the route visibly continues straight
    /// through the next mapped junction and no canonical turn maneuver claims that junction. The
    /// synthetic context is internal to lane resolution; it is never inserted into route progress
    /// or the maneuver sequence.
    private func resolveStraightThroughLanes(
        graph: RoadGraph,
        match: RoadMatch,
        way: RoadWay,
        request: ManeuverLaneResolver.Request
    ) -> (guidance: LaneGuidance, distance: Double)? {
        let exitNode = match.edge.exit(match.direction)
        guard let nodeIndex = way.nodes.firstIndex(of: exitNode),
              way.positions.indices.contains(nodeIndex) else { return nil }
        let nodePoint = way.positions[nodeIndex]
        let straightLineDistance = match.position.distance(to: nodePoint)
        guard straightLineDistance <= 500 else { return nil }

        // A junction needs at least one drivable edge from another way. A simple way split is not
        // enough to justify a lane panel.
        let hasOtherWay = graph.edges(at: exitNode).contains { edge in
            guard edge.wayID != way.id, let other = graph.ways[edge.wayID] else { return false }
            return other.allowsDriving(.forward) || other.allowsDriving(.backward)
        }
        guard hasOtherWay else { return nil }

        // The route geometry may be slightly longer than the straight-line distance. Search a
        // small local window for the closest route offset to the junction node.
        let approximate = request.offset + straightLineDistance
        var junctionOffset: Double?
        var bestDistance = Double.infinity
        for delta in stride(from: -40.0, through: 40.0, by: 5.0) {
            let candidate = approximate + delta
            guard let point = request.positionAt(candidate) else { continue }
            let distance = point.distance(to: nodePoint)
            if distance < bestDistance {
                bestDistance = distance
                junctionOffset = candidate
            }
        }
        guard let junctionOffset, bestDistance <= 22,
              let before = request.positionAt(junctionOffset - 25),
              let after = request.positionAt(junctionOffset + 28) else { return nil }

        let approach = NavigationMath.bearing(before, nodePoint)
        let departure = NavigationMath.bearing(nodePoint, after)
        guard abs(NavigationMath.delta(approach, departure)) <= 25 else { return nil }

        // A canonical turn at the same junction always wins. A canonical straight maneuver keeps
        // its provider/native lane data and does not need this contextual layer.
        if request.maneuvers.contains(where: {
            abs($0.offset - junctionOffset) <= 30 && $0.kind != .straight
        }) {
            return nil
        }

        let contextID = "osm-straight-\(way.id)-\(exitNode)"
        let distance = max(0, junctionOffset - request.offset)
        if var cached = straightLaneCache[contextID] {
            cached.appliesBeforeMeters = min(500, max(150, (request.speed ?? 0) * 8))
            return (cached, distance)
        }
        let source: RouteManeuver.Source = request.provider == .valhalla ? .valhalla : .osrm
        let step = RouteManeuver(
            instruction: "",
            notice: nil,
            distance: 0,
            geometry: [nodePoint],
            source: source,
            structuredKind: .straight,
            maneuverPoint: nodePoint
        )
        let context = NavigationManeuver(
            routeID: request.routeID,
            legIndex: 0,
            stepIndex: -1,
            step: step,
            location: nodePoint,
            offset: junctionOffset,
            kind: .straight,
            confidence: .providerOnly,
            exitNumber: nil,
            roadName: way.displayName(language: Bundle.main.preferredLocalizations.first ?? "en"),
            roadRef: nil,
            signpost: nil,
            lanes: nil,
            stepStartOffset: nil,
            stepEndOffset: nil
        )
        let contextRequest = ManeuverLaneResolver.Request(
            routeID: request.routeID,
            provider: request.provider,
            offset: request.offset,
            speed: request.speed,
            drivingSide: request.drivingSide,
            maneuvers: [context],
            positionAt: request.positionAt
        )
        guard var guidance = ManeuverLaneResolver.resolve(graph: graph, request: contextRequest).guidance else {
            return nil
        }
        guidance.contextID = contextID
        guidance.maneuverID = nil
        if straightLaneCache.count >= 32 { straightLaneCache.removeAll() }
        straightLaneCache[contextID] = guidance
        return (guidance, distance)
    }

    /// Warm the provider cache for the next independent guidance tiles. This never replaces the
    /// live GPS tile, never touches the current graph and never creates a route-planning request.
    /// Roundabouts and lane-bearing junctions share the same bounded cache-first infrastructure.
    func prefetchTopology(for maneuvers: [NavigationManeuver], includesEnforcement: Bool = false,
                          now: Date = Date()) {
        guard !maneuvers.isEmpty else { return }
        var tiles: [RoadTile] = []
        var seen = Set<RoadTile>()
        for maneuver in maneuvers {
            guard let tile = RoadTile(at: maneuver.location, includesEnforcement: includesEnforcement),
                  seen.insert(tile).inserted else { continue }
            guard tile != graph?.tile else { continue }
            if let last = prefetchedTiles[tile], now.timeIntervalSince(last) < 900 { continue }
            tiles.append(tile)
            if tiles.count >= 2 { break }
        }
        guard !tiles.isEmpty else { return }
        prefetchedTiles = prefetchedTiles.filter { now.timeIntervalSince($0.value) < 3_600 }
        if prefetchedTiles.count > 16 {
            let oldest = prefetchedTiles.min { $0.value < $1.value }?.key
            if let oldest { prefetchedTiles.removeValue(forKey: oldest) }
        }
        prefetchTask?.cancel()
        let provider = provider
        prefetchTask = Task { [weak self] in
            for tile in tiles {
                if Task.isCancelled { return }
                do {
                    _ = try await provider.load(tile)
                    guard let self else { return }
                    self.prefetchedTiles[tile] = Date()
                } catch {
                    // Busy/pacing/stale is expected; the live tile request always wins.
                    return
                }
            }
        }
    }

    func cancelPrefetch() {
        prefetchTask?.cancel()
        prefetchTask = nil
        prefetchedTiles.removeAll()
    }

    func expire(now: Date) {
        roadAlerts.expire(now: now)
        if let lastReliableFix, now.timeIntervalSince(lastReliableFix) > 4 {
            recordObjects(phase: .gpsRejected)
            invalidateFix()
        }
    }

    private func recordObjects(phase: ObjectDiagnostics.Phase, matched: Int = 0,
                               objects: [RoadObject] = [], httpStatus: Int? = nil) {
        let signals = objects.count { if case .trafficSignal = $0.kind { return true }; return false }
        let stops = objects.count { if case .stopSign = $0.kind { return true }; return false }
        let giveWay = objects.count { if case .giveWay = $0.kind { return true }; return false }
        let crossings = objects.count { if case .railwayCrossing = $0.kind { return true }; return false }
        let passed = objects.count { $0.isPassed }
        guard objectDiagnostics.phase != phase || objectDiagnostics.matched != matched
                || objectDiagnostics.httpStatus != httpStatus
                || objectDiagnostics.matchedSignals != signals
                || objectDiagnostics.matchedStops != stops
                || objectDiagnostics.matchedGiveWay != giveWay
                || objectDiagnostics.matchedCrossings != crossings
                || objectDiagnostics.passed != passed else { return }
        objectDiagnostics.phase = phase
        objectDiagnostics.matched = matched
        objectDiagnostics.matchedSignals = signals
        objectDiagnostics.matchedStops = stops
        objectDiagnostics.matchedGiveWay = giveWay
        objectDiagnostics.matchedCrossings = crossings
        objectDiagnostics.passed = passed
        objectDiagnostics.httpStatus = httpStatus
    }

    func invalidateFix() {
        lastReliableFix = nil
        cameraCountry = nil
        matcher = RoadNetworkMatcher()
        straightLaneCache.removeAll()
        invalidateDetails()
    }

    /// Releases only reconstructible caches. The active tile, graph, enforcement data, current
    /// details and any verified average-speed section state are preserved.
    func releaseDisposableCaches() {
        straightLaneCache.removeAll(keepingCapacity: false)
        prefetchedTiles.removeAll(keepingCapacity: false)
        prefetchTask?.cancel()
        prefetchTask = nil
    }

    func stop() {
        invalidateFix()
        generation = UUID()
        request?.cancel()
        request = nil
        prefetchTask?.cancel()
        prefetchTask = nil
        prefetchedTiles.removeAll()
        pendingTile = nil
        graph = nil
        enforcement = nil
        roadAlerts = RoadAlertStore()
        averageSpeed.clear()
        alertedCameras.removeAll()
        recentRegion = nil
        tryAfter = .distantPast
        coverage = .idle
    }

    func cacheBytes() async -> Int { await provider.cachedBytes() }

    func clear() async {
        stop()
        lastLoadedTopology = nil
        tryAfter = .distantFuture
        await provider.clear()
        tryAfter = .distantPast
    }

    private func installEnforcement(_ graph: RoadGraph, now: Date) {
        let index = SpeedCameraProvider(graph: graph)
        enforcement = index
        roadAlerts = RoadAlertStore()
        roadAlerts.ingest(OSMEnforcementAlertAdapter.alerts(from: index), now: now)
    }

    private func invalidateDetails() {
        details = nil
        laneDiagnostics = LaneDiagnostics()
        laneDiagnostics.rejectionReason = "topologyUnavailableOrUnmatched"
        alerts.clear()
        averageSpeed.clear()
    }

    private func country(at point: GeoPoint) -> String? {
        if let recentRegion, recentRegion.0.distance(to: point) < 400 { return recentRegion.1 }
        let code = regions.country(at: point)
        recentRegion = (point, code)
        return code
    }

    func resetZone() { invalidateFix() }

    private func cameraEvents(graph: RoadGraph, match: RoadMatch, way: RoadWay, options: NavigationSettings.RoadValues,
                              permitted: Bool, speed: Double?)
        -> (camera: SpeedCameraEncounter?, average: AverageSpeedZoneTracker.Reading?, alert: Alert?) {
        guard graph.tile.includesEnforcement, permitted, options.camerasEnabled, let enforcement else {
            averageSpeed.clear()
            return (nil, nil, nil)
        }
        let instant = ContinuousClock.now
        let positioned = enforcement.sections(containing: way.id)
            .filter { $0.direction == match.direction && options.cameraEnabled($0.kind) }
            .compactMap { section -> (section: SpeedCameraProvider.Section, offset: Double)? in
                guard let offset = section.offset(for: match) else { return nil }
                return (section, offset)
            }

        // Only a single unambiguous average section may drive the measured HUD. Overlapping
        // sections are left unmeasured rather than merged.
        let activeZones = positioned.filter { entry in
            entry.section.kind == .averageSpeed && entry.offset >= -1 && entry.offset <= entry.section.length + 1
        }
        let active = activeZones.count == 1 ? activeZones.first : nil
        let reading = averageSpeed.update(section: active?.section, offset: active?.offset, time: instant)
        if let reading, reading.completed {
            return (nil, reading, .averageSpeedCompleted)
        }
        if let reading, reading.entered {
            return (nil, reading, .averageSpeedEntered)
        }

        // GPS-derived current-road approach. Apple route geometry is never involved: the section
        // is selected only by the independently matched OSM way, direction and observed offset.
        let approach = positioned.compactMap { entry -> SpeedCameraEncounter? in
            let lead = options.cameraLeadDistance(speedMetersPerSecond: speed, kind: entry.section.kind)
            let remaining = entry.section.kind == .averageSpeed
                ? -entry.offset
                : entry.section.markerOffset - entry.offset
            guard remaining >= 6, remaining <= lead else { return nil }
            if entry.section.kind == .averageSpeed, entry.offset >= 0 { return nil }
            return SpeedCameraEncounter(
                relationID: entry.section.id,
                kind: entry.section.kind,
                point: entry.section.kind == .averageSpeed ? entry.section.entryPoint : entry.section.marker,
                distance: remaining,
                limit: entry.section.limit
            )
        }.min { $0.distance < $1.distance }

        let alert: Alert?
        alertedCameras = alertedCameras.filter { $0.value.duration(to: instant) < .seconds(300) }
        if let approach, alertedCameras[approach.relationID] == nil {
            alertedCameras[approach.relationID] = instant
            alert = .camera(approach.kind)
        } else {
            alert = nil
        }
        return (approach, reading, alert)
    }

    private func requestTile(_ tile: RoadTile, now: Date) {
        if pendingTile == tile, request != nil { return }
        if pendingTile != tile {
            request?.cancel()
            request = nil
            generation = UUID()
            pendingTile = tile
            if tryAfter != .distantFuture { tryAfter = .distantPast }
        }
        guard now >= tryAfter else { return }
        let token = generation
        let provider = provider
        coverage = .loading
        objectDiagnostics = ObjectDiagnostics()
        recordObjects(phase: .loading)
        request = Task { [weak self] in
            do {
                try await Task.sleep(for: .milliseconds(650))
                let tileGraph = try await provider.load(tile)
                guard let self, self.generation == token, !Task.isCancelled else { return }
                self.graph = tileGraph
                self.lastLoadedTopology = tileGraph
                self.straightLaneCache.removeAll()
                self.objectDiagnostics.record(tileGraph)
                self.recordObjects(phase: .roadUnmatched)
                self.installEnforcement(tileGraph, now: Date())
                self.averageSpeed.clear()
                self.coverage = .available
                self.request = nil
            } catch {
                guard let self, self.generation == token, !Task.isCancelled else { return }
                self.request = nil
                let roadError = error as? RoadDataError
                self.coverage = roadError == .stale ? .stale : .unavailable
                if case .http(let status)? = roadError {
                    self.recordObjects(phase: .loadFailed, httpStatus: status)
                } else {
                    self.recordObjects(phase: .loadFailed)
                }
                self.tryAfter = Date().addingTimeInterval(30)
            }
        }
    }

    private func upcomingLimit(graph: RoadGraph, match: RoadMatch, way: RoadWay, current: RoadSpeedLimit?,
                               at date: Date, zone: TimeZone?) -> RoadDrivingInfo.UpcomingLimit? {        guard let current, current.numeric != nil, let corridor = way.tags["ref"] ?? way.tags["name"] else { return nil }
        var cursor = match
        var distance = (1 - cursor.travelFraction) * cursor.edge.start.distance(to: cursor.edge.end)
        for _ in 0..<32 {
            guard (0...250).contains(distance) else { return nil }
            let options = graph.forwardEdges(after: cursor)
            guard options.count == 1, let (next, direction) = options.first,
                  let nextWay = graph.ways[next.wayID], nextWay.tags["junction"] == nil,
                  nextWay.id == way.id || (nextWay.tags["ref"] ?? nextWay.tags["name"]) == corridor else { return nil }
            let entry = RoadMatch(edge: next, direction: direction, fraction: direction == .forward ? 0 : 1, distance: 0)
            guard graph.connected(cursor, entry),
                  let limit = SpeedLimitResolver.resolve(nextWay, direction: direction, at: date, zone: zone) else { return nil }
            if limit != current {
                guard distance >= 15, limit.numeric != nil,
                      !nextWay.tags.keys.contains(where: { $0.hasPrefix("maxspeed") && $0.contains(":conditional") }) else { return nil }
                return RoadDrivingInfo.UpcomingLimit(limit: limit, distance: distance)
            }
            cursor = entry
            distance += next.start.distance(to: next.end)
        }
        return nil
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}

#if DEBUG
enum DebugRoadFixture {
    static let freeDrive = ProcessInfo.processInfo.arguments.contains("--ui-test-free-drive-road")
    static let enabled = freeDrive || ProcessInfo.processInfo.arguments.contains("--ui-test-road-intelligence")

    static func graph(tile: RoadTile, now: Date) throws -> RoadGraph {
        let timestamp = ISO8601DateFormatter().string(from: now)
        if freeDrive {
            let json = """
            {
              "osm3s": {"timestamp_osm_base": "\(timestamp)"},
              "elements": [
                {"type":"way", "id":-1, "nodes":[-1,-2,-3,-4,-5,-6], "tags":{"highway":"residential","name":"Simulation road","maxspeed":"50"},
                 "geometry":[{"lat":49.591,"lon":17.247},{"lat":49.5911,"lon":17.2472},{"lat":49.59147,"lon":17.24794},
                    {"lat":49.59155,"lon":17.24810},{"lat":49.59191,"lon":17.24882},{"lat":49.592,"lon":17.249}]},
                {"type":"way", "id":-8, "nodes":[-6,-7], "tags":{"highway":"residential","name":"Simulation road","maxspeed":"30"},
                 "geometry":[{"lat":49.592,"lon":17.249},{"lat":49.594,"lon":17.249}]},
                {"type":"relation", "id":-2, "tags":{"type":"enforcement","enforcement":"maxspeed","maxspeed":"50"},
                 "members":[{"role":"from","type":"node","ref":-2},{"role":"device","type":"node","ref":-3}]},
                {"type":"relation", "id":-3, "tags":{"type":"enforcement","enforcement":"average_speed","maxspeed":"50"},
                 "members":[{"role":"from","type":"node","ref":-4},{"role":"to","type":"node","ref":-5},
                    {"role":"device","type":"node","ref":-4},{"role":"device","type":"node","ref":-5}]}
              ]
            }
            """
            return try RoadGraph(data: Data(json.utf8), tile: tile, fetchedAt: now)
        }
        let json = """
        {
          "osm3s": {"timestamp_osm_base": "\(timestamp)"},
          "elements": [
            {"type":"way", "id":-1, "nodes":[-1,-2,-3],
             "geometry":[{"lat":49.591,"lon":17.247},{"lat":49.592,"lon":17.249},{"lat":49.594,"lon":17.249}],
             "tags":{"highway":"residential","name":"Simulation road","maxspeed":"30"}}
          ]
        }
        """
        return try RoadGraph(data: Data(json.utf8), tile: tile, fetchedAt: now)
    }
}
#endif
