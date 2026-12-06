import MapKit
import Observation

@MainActor @Observable
final class RouteFlow {
    enum Screen {
        case plan, steps, library
    }

    let session: RoutePlanningSession
    let along: AlongRouteSearchEngine
    let search: SearchEngine

    private(set) var isOpen = false
    var screen: Screen = .plan
    var showsDraft = false
    private(set) var target: WaypointTarget?
    private(set) var isPickingOnMap = false
    private(set) var candidate: RouteWaypoint?
    private(set) var selectedPlace: UUID?
    private(set) var loadingReference = false
    private(set) var placeUnavailable = false
    private(set) var loadingRecord = false
    private(set) var openedSavedID: UUID?
    private(set) var trafficByRoute: [UUID: RouteTrafficSnapshot] = [:]
    private var trafficDisplayTime = Date()

    var trafficExpiry: Date? {
        trafficByRoute.values.filter {
            ($0.source == .structuredFeed || $0.source == .debugSimulation) && $0.expiresAt > trafficDisplayTime
        }.map(\.expiresAt).min()
    }

    var selectedTrafficSnapshot: RouteTrafficSnapshot? {
        guard let id = session.selected?.id else { return nil }
        return trafficByRoute[id]
    }

    func expireTraffic() { trafficDisplayTime = Date() }

    func trafficAvailability(settings: MapSettings) -> RouteTrafficSnapshot.Availability? {
        guard isOpen, settings.integrateTrafficIntoRoute, session.draft.mode == .driving,
              let selected = session.selected else { return nil }
        return trafficByRoute[selected.id]?.availability(at: max(trafficDisplayTime, Date())) ?? .unavailable
    }

    @ObservationIgnored private var addressTask: Task<Void, Never>?
    @ObservationIgnored private var referenceTask: Task<Void, Never>?
    @ObservationIgnored private var recordTask: Task<Void, Never>?
    @ObservationIgnored private var trafficTask: Task<Void, Never>?
    @ObservationIgnored private var partialID = UUID()

    init(provider: (any RoutingProvider)? = nil,
         searchProvider: (any PlaceSearchProvider & NearbyRouteSearchProvider)? = nil,
         defaults: UserDefaults = .standard) {
        let engine = RoutePlanningEngine(provider: provider ?? CompositeRoutingProvider())
        session = RoutePlanningSession(engine: engine, library: RouteLibrary(defaults: defaults))
        let resolvedSearch: any PlaceSearchProvider & NearbyRouteSearchProvider = searchProvider ?? ApplePlaceSearchProvider()
        along = AlongRouteSearchEngine(provider: resolvedSearch)
        search = SearchEngine(provider: resolvedSearch)
    }

    var scrollSection: String {
        if !isOpen { return "explorer" }
        if isPickingOnMap { return "map-point" }
        if target != nil { return "waypoint-editor" }
        if let selectedPlace { return selectedPlace.uuidString }
        switch screen {
        case .plan: return showsDraft || session.selected == nil ? "route-editor" : "route-preview"
        case .steps: return "steps"
        case .library: return "library"
        }
    }

    var mapContent: RouteMapContent {
        mapContent(settings: nil)
    }

    func trafficState(settings: MapSettings?) -> TrafficRenderState {
        guard isOpen, session.draft.mode == .driving, let route = session.selected else { return .disabled }
        return TrafficRenderState.resolve(integrated: settings?.integrateTrafficIntoRoute ?? true,
                                          appleFallback: settings?.appleNativeTrafficFallback ?? false,
                                          provider: route.providerMetadata.provider, snapshot: trafficByRoute[route.id],
                                          now: max(trafficDisplayTime, Date()))
    }

    var activeTrafficSource: TrafficDataSource {
        guard let id = session.selected?.id else { return .none }
        return trafficByRoute[id]?.source ?? (session.selected?.providerMetadata.provider == .apple ? .appleNativeMapLayer : .none)
    }

    func trafficAttribution(settings: MapSettings) -> String? {
        guard isOpen, settings.integrateTrafficIntoRoute, let selected = session.selected else { return nil }
        let names = trafficByRoute.compactMap { id, snapshot in
            snapshot.attribution(showSegments: id == selected.id,
                                 showIncidents: id == selected.id && settings.showTrafficIncidents,
                                 showDelay: settings.showTrafficDelays)
        }
        let unique = Set(names).sorted()
        return unique.isEmpty ? nil : unique.joined(separator: " · ")
    }

    func pauseTraffic() {
        trafficTask?.cancel()
        trafficTask = nil
    }

    func refreshTraffic(settings: MapSettings) {
        pauseTraffic()
        guard isOpen, settings.integrateTrafficIntoRoute,
              session.draft.mode == .driving, !session.alternatives.isEmpty else {
            trafficByRoute = [:]
            return
        }
        let routes = session.alternatives
        let routeIDs = Set(routes.map(\.id))
        trafficByRoute = trafficByRoute.filter { routeIDs.contains($0.key) }
        let mode = session.draft.mode
        #if DEBUG
        let debugPreview = settings.debugTrafficPreview
        #else
        let debugPreview = false
        #endif
        let provider = DefaultRouteTrafficProvider(allowDebugPreview: debugPreview)
        trafficTask = Task { [weak self] in
            var shouldPoll = debugPreview
            for route in routes {
                if await GlobalTrafficCoordinator.shared.hasStructuredAdapter(for: route) { shouldPoll = true }
            }
            repeat {
                for route in routes {
                    guard !Task.isCancelled else { return }
                    let snapshot = await provider.traffic(for: route, mode: mode)
                    guard !Task.isCancelled, let self else { return }
                    self.trafficByRoute[route.id] = RouteTrafficSnapshot.accepting(snapshot, keeping: self.trafficByRoute[route.id],
                                                                                 routeID: route.id)
                    self.trafficDisplayTime = Date()
                }
                guard shouldPoll else { return }
                do { try await Task.sleep(for: .seconds(90)) } catch { return }
            } while !Task.isCancelled
        }
    }

    func mapContent(settings: MapSettings?) -> RouteMapContent {
        guard isOpen else { return RouteMapContent() }
        var content = RouteMapContent()
        let main = session.displayedAlternative?.id
        let integrateTraffic = settings?.integrateTrafficIntoRoute ?? true
        let showIncidents = settings?.showTrafficIncidents ?? true
        let showDelays = settings?.showTrafficDelays ?? true

        for route in session.displayedAlternatives where route.id != main {
            content.paths.append(.init(id: route.id, geometry: route.legs.map(\.option.geometry), style: .alternative))
        }
        if let route = session.displayedAlternative {
            if route.isTransit {
                for transitLeg in route.transitLegs {
                    let style: RouteMapContent.Path.Style = transitLeg.kind == .walk
                        ? .walking
                        : .transit(hexColor: TransitModePalette.pathColor(for: transitLeg))
                    content.paths.append(.init(id: transitLeg.id, geometry: [transitLeg.geometry], style: style))
                    if transitLeg.isTransitVehicle {
                        content.markers.append(.init(point: transitLeg.boardingStop.point, title: transitLeg.boardingStop.name, kind: .transitStop))
                        content.markers.append(.init(point: transitLeg.alightStop.point, title: transitLeg.alightStop.name, kind: .transitStop))
                    }
                }
            } else {
                let snapshot = trafficByRoute[route.id]
                let traffic = trafficState(settings: settings)
                let style: RouteMapContent.Path.Style
                switch session.draft.mode {
                case .walking: style = .walking
                case .cycling: style = .cycling
                case .driving: style = traffic == .appleCorridorFallback ? .selectedTrafficCorridor : .driving
                case .transit: style = .selected
                }
                let legs = route.legs.map(\.option.geometry)
                content.paths.append(.init(id: route.id, geometry: legs, style: style))
                if traffic == .segmentedActive, let snapshot {
                    let paints = DrivingRoutePaint.make(legs: legs, segments: snapshot.segments)
                    content.drivingPaint[route.id] = paints
                    if style == .driving {
                        content.appendDrivingBands(routeID: route.id, paints: paints)
                    }
                }

                if session.draft.mode == .driving, integrateTraffic, showIncidents, let snapshot, !snapshot.isStale() {
                    for incident in snapshot.incidents {
                        let delayText = showDelays ? snapshot.formattedDelay : nil
                        content.markers.append(.init(point: incident.point, title: incident.title,
                                                     kind: .trafficIncident(severity: incident.severity, delayText: delayText)))
                    }
                }
            }
        } else if !session.partialLegs.isEmpty {
            content.paths.append(.init(id: partialID, geometry: session.partialLegs.map(\.option.geometry), style: .partial))
        }

        // Emit interactive ETA callout bubbles placed on the unique divergent section of each alternative (audit F-022).
        if let selected = session.displayedAlternative {
            let fastestDuration = session.displayedAlternatives.map(\.duration).min() ?? selected.duration
            let routePolylines: [UUID: [GeoPoint]] = Dictionary(
                session.displayedAlternatives.map { ($0.id, $0.legs.flatMap(\.option.geometry)) },
                uniquingKeysWith: { first, _ in first }
            )
            for alt in session.displayedAlternatives {
                let allPoints = routePolylines[alt.id] ?? []
                let others = session.displayedAlternatives.filter { $0.id != alt.id }.compactMap { routePolylines[$0.id] }
                let rankedAnchors = ETABubbleLayout.rankedUniqueAnchors(for: allPoints, against: others)
                guard let anchor = rankedAnchors.first else { continue }
                let durationText = RouteText.duration(alt.duration, locale: .current)
                let isSelected = alt.id == selected.id
                let delayText = showDelays ? trafficByRoute[alt.id]?.formattedDelay : nil
                let subtitle: String?
                if let delayText, isSelected {
                    subtitle = delayText
                } else if isSelected && alt.duration <= fastestDuration + 30 && session.displayedAlternatives.count > 1 {
                    subtitle = String(localized: "Fastest")
                } else if !isSelected {
                    let delta = alt.duration - selected.duration
                    if abs(delta) >= 60 {
                        let diff = RouteText.duration(abs(delta), locale: .current)
                        subtitle = delta > 0 ? "+\(diff)" : "-\(diff)"
                    } else {
                        subtitle = delayText
                    }
                } else {
                    subtitle = nil
                }
                content.markers.append(.init(
                    point: anchor,
                    title: durationText,
                    kind: .routeBubble(routeID: alt.id, duration: durationText, subtitle: subtitle, isSelected: isSelected)
                ))
            }
        }

        let points = session.resolvedWaypoints
        func marker(_ waypoint: RouteWaypoint?, kind: RouteMapMarker.Kind) -> RouteMapMarker? {
            guard let waypoint else { return nil }
            let point = points.first { $0.id == waypoint.id }?.point ?? waypoint.point
            return point.map { RouteMapMarker(point: $0, title: waypoint.title, kind: kind) }
        }
        if let start = marker(session.draft.start, kind: .start) { content.markers.append(start) }
        for (index, stop) in session.draft.stops.enumerated() {
            if let pin = marker(stop, kind: .stop(index + 1)) { content.markers.append(pin) }
        }
        if let end = marker(session.draft.destination, kind: .finish) { content.markers.append(end) }
        if let candidate = marker(candidate, kind: .candidate) { content.markers.append(candidate) }

        for result in along.results {
            content.markers.append(RouteMapMarker(point: result.place.point, title: result.place.title,
                                                   kind: .nearby(result.id)))
        }
        return content
    }

    func open(destination: RouteWaypoint? = nil) {
        close()
        isOpen = true
        screen = .plan
        showsDraft = false
        session.open(destination: destination)
    }

    func close() {
        isOpen = false
        finishEditing()
        session.close()
        along.reset()
        selectedPlace = nil
        recordTask?.cancel()
        recordTask = nil
        trafficTask?.cancel()
        trafficTask = nil
        trafficByRoute = [:]
        loadingRecord = false
        openedSavedID = nil
    }

    func edit(_ target: WaypointTarget) {
        finishEditing()
        self.target = target
    }

    func finishEditing() {
        addressTask?.cancel()
        addressTask = nil
        referenceTask?.cancel()
        referenceTask = nil
        candidate = nil
        isPickingOnMap = false
        loadingReference = false
        placeUnavailable = false
        target = nil
        search.clear()
    }

    func startMapSelection() {
        search.clear()
        candidate = nil
        isPickingOnMap = true
    }

    func pick(_ point: GeoPoint, title: String? = nil) {
        guard isPickingOnMap else { return }
        addressTask?.cancel()
        let waypoint = RouteWaypoint.coordinate(point, title: title)
        candidate = waypoint
        if title == nil {
            addressTask = Task { [weak self] in
                let address = await WaypointPlaceService.address(at: point)
                guard let self, !Task.isCancelled, self.candidate?.id == waypoint.id, let address else { return }
                self.candidate?.title = address
            }
        }
    }

    func choose(_ waypoint: RouteWaypoint) {
        guard let target else { return }
        finishEditing()
        session.setWaypoint(waypoint, target: target)
    }

    func chooseSaved(_ pin: SavedPin) {
        referenceTask?.cancel()
        loadingReference = true
        placeUnavailable = false
        let itinerary: RouteItinerary.Waypoint
        switch pin.reference {
        case let .coordinate(point): itinerary = .init(reference: .coordinate(point), customName: pin.name)
        case let .openPlace(_, _, point): itinerary = .init(reference: .coordinate(point), customName: pin.name)
        case let .apple(id): itinerary = .init(reference: .applePlace(id), customName: pin.name)
        }
        referenceTask = Task { [weak self] in
            let waypoint = await WaypointPlaceService.resolve(itinerary)
            guard let self, !Task.isCancelled else { return }
            self.loadingReference = false
            if waypoint.point != nil { self.choose(waypoint) } else { self.placeUnavailable = true }
        }
    }

    func resolveMapFeature(_ feature: MKMapFeatureAnnotation) {
        if let point = GeoPoint(coordinate: feature.coordinate) {
            pick(point, title: feature.title ?? nil)
        }
    }

    func routeChanged() {
        along.reset()
        selectedPlace = nil
    }

    func selectAlternative(_ id: RouteAlternative.ID) {
        session.select(id)
    }

    func focusPlace(_ id: UUID) {
        guard along.results.contains(where: { $0.id == id }) else { return }
        selectedPlace = id
        screen = .plan
    }

    func clearPlace() {
        selectedPlace = nil
    }

    func openRecord(_ record: RouteRecord) {
        recordTask?.cancel()
        session.close()
        along.reset()
        selectedPlace = nil
        loadingRecord = true
        openedSavedID = session.library.saved.contains(where: { $0.id == record.id }) ? record.id : nil
        screen = .plan
        let itinerary = record.itinerary
        recordTask = Task { [weak self] in
            var points: [RouteWaypoint] = []
            for waypoint in itinerary.waypoints.prefix(RouteDraft.maxStops + 2) {
                guard !Task.isCancelled else { return }
                points.append(await WaypointPlaceService.resolve(waypoint))
            }
            guard let self, !Task.isCancelled else { return }
            self.loadingRecord = false
            guard points.count >= 2 else { return }
            let schedule = itinerary.schedule.date.map { $0 <= Date() } == true ? .now : itinerary.schedule
            let draft = RouteDraft(start: points.first, destination: points.last,
                                   stops: Array(points.dropFirst().dropLast()), mode: itinerary.mode,
                                   preferences: itinerary.preferences, schedule: schedule)
            self.session.library.markOpened(record.id)
            self.session.replaceDraft(draft)
        }
    }

    var suggestedItineraryName: String {
        session.library.saved.first { $0.id == openedSavedID }?.name ?? session.draft.destination?.customName ?? ""
    }

    func saveItinerary(name: String) -> Bool {
        guard let itinerary = RouteItinerary(draft: session.draft),
              let id = session.library.save(itinerary, name: name, replacing: openedSavedID) else { return false }
        openedSavedID = id
        return true
    }

    private static func samplePoint(along points: [GeoPoint], fraction: Double) -> GeoPoint? {
        guard !points.isEmpty else { return nil }
        if points.count == 1 { return points[0] }
        let clamped = min(0.85, max(0.15, fraction))
        var distances: [Double] = [0]
        distances.reserveCapacity(points.count)
        var total = 0.0
        for index in 1..<points.count {
            total += points[index - 1].distance(to: points[index])
            distances.append(total)
        }
        guard total > 1 else { return points[points.count / 2] }
        let target = total * clamped
        for index in 1..<distances.count where distances[index] >= target {
            let prevDist = distances[index - 1]
            let span = max(1e-6, distances[index] - prevDist)
            let t = (target - prevDist) / span
            let a = points[index - 1]
            let b = points[index]
            return GeoPoint(latitude: a.latitude + (b.latitude - a.latitude) * t,
                            longitude: a.longitude + (b.longitude - a.longitude) * t)
        }
        return points[points.count / 2]
    }
}
