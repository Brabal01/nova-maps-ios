import SwiftUI

@MainActor
struct RoutePlannerPanel: View {
    private enum ScheduleChoice: String, CaseIterable, Sendable {
        case now, depart, arrive

        var title: LocalizedStringKey {
            switch self {
            case .now: "Leave now"
            case .depart: "Depart at"
            case .arrive: "Arrive by"
            }
        }
    }

    private enum TransitSheet: String, Identifiable {
        case schedule, filters
        var id: String { rawValue }
    }

    let flow: RouteFlow
    let map: MapEngine
    let favorites: [SavedPin]
    let units: DistanceUnits
    let cachedTopology: RoadGraph?
    var hideInlineModePicker: Bool = false
    let requestLocation: () -> Void
    let selectOnMap: () -> Void
    let showMap: () -> Void
    let startNavigation: () -> Void
    @Environment(\.timeZone) private var timeZone
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editingWaypoint: RouteWaypoint?
    @State private var provider = RoutingSettingsStore.preferredProvider()
    @State private var transitSheet: TransitSheet?

    private var session: RoutePlanningSession { flow.session }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let recoverable = session.recoverableDraft,
               session.selected == nil, flow.target == nil,
               session.draft.destination == nil {
                draftRecoveryBanner(recoverable)
            }
            if flow.loadingRecord {
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Opening itinerary").font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .novaGlassCard(radius: 16)
            } else if flow.target != nil {
                RouteWaypointEditor(flow: flow, favorites: favorites, map: map,
                                    requestLocation: requestLocation, selectOnMap: selectOnMap)
            } else if flow.screen == .library {
                RouteLibraryView(flow: flow)
            } else if flow.screen == .steps, let route = session.selected {
                RouteManeuversView(route: route, waypoints: session.resolvedWaypoints, units: units,
                                   cachedTopology: cachedTopology, focus: { session.showManeuver($0); showMap() })
            } else if let place = flow.along.results.first(where: { $0.id == flow.selectedPlace }) {
                RouteNearbyDetail(place: place, units: units, canAdd: session.draft.stops.count < RouteDraft.maxStops) {
                    flow.clearPlace()
                    session.addAlongRoute(RouteWaypoint(place: place.place), onLeg: place.proximity.legIndex)
                }
            } else if session.selected != nil && !flow.showsDraft {
                if !hideInlineModePicker { modePicker }
                if session.draft.mode == .transit { transitControls }
                RoutePreviewContents(flow: flow, units: units, showMap: showMap, startNavigation: startNavigation)
            } else {
                if session.selected != nil {
                    Button {
                        withAnimation(.snappy(duration: 0.24)) { flow.showsDraft = false }
                    } label: {
                        Label("Route preview", systemImage: "map.fill")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.accent)
                            .padding(.horizontal, 14)
                            .frame(minHeight: 38)
                            .background(NovaPalette.accent.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                if !hideInlineModePicker { modePicker }
                HStack {
                    Text("Directions")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                    Spacer()
                    Button {
                        NovaHaptics.selection()
                        flow.screen = .library
                    } label: {
                        Label("Route library", systemImage: "bookmark.fill")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.accent)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(NovaPalette.inset, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("openRouteLibrary")
                }
                waypoints
                if session.draft.mode == .transit {
                    transitControls
                } else {
                    preferenceBar
                    if scheduleChoice != .now, let date = session.draft.schedule.date {
                        VStack(alignment: .leading, spacing: 6) {
                            DatePicker(scheduleChoice.title, selection: Binding(
                                get: { session.draft.schedule.date ?? date },
                                set: { session.setSchedule(scheduleChoice == .arrive ? .arrive($0) : .depart($0)) }
                            ), displayedComponents: [.date, .hourAndMinute])
                            Text("Times use \(timeZone.identifier).").font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .novaGlassCard(radius: 16)
                    }
                }
                calculationStatus
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { provider = RoutingSettingsStore.preferredProvider() }
        .sheet(item: $transitSheet) { sheet in
            NavigationStack {
                switch sheet {
                case .schedule:
                    TransitScheduleEditor(schedule: session.draft.schedule, onApply: session.setSchedule)
                case .filters:
                    TransitRoutePreferencesView(preferences: transitPreferences)
                }
            }
            .presentationBackground(NovaPalette.panel)
        }
    }

    private func draftRecoveryBanner(_ snapshot: RouteDraftSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            NovaNotice(title: "Unfinished trip draft", icon: "square.and.pencil")
            if let title = snapshot.destination?.title {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
            }
            Text("\(snapshot.ordered.count) positions · separate from saved trips")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 8) {
                Button("Restore draft") { session.restoreRecoverableDraft() }
                    .buttonStyle(.borderedProminent)
                Button("Discard") { session.discardRecoverableDraft() }
                    .buttonStyle(.bordered)
            }
            .font(.caption.weight(.bold))
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard(radius: 16)
    }

    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach(RouteMode.supported, id: \.self) { mode in
                let selected = session.draft.mode == mode
                Button {
                    NovaHaptics.selection()
                    withAnimation(reduceMotion ? nil : .snappy(duration: 0.22)) {
                        session.setMode(mode)
                    }
                } label: {
                    ViewThatFits(in: .horizontal) {
                        VStack(spacing: 4) {
                            Image(systemName: mode.symbol).accessibilityHidden(true)
                            Text(mode.title).font(.caption.weight(.semibold))
                                .fixedSize(horizontal: true, vertical: false)
                        }
                        Image(systemName: mode.symbol)
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(selected ? Color.white : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: NovaLayout.tap)
                    .padding(.vertical, 3)
                    .background(selected ? NovaPalette.actionFill : .clear,
                                in: RoundedRectangle(cornerRadius: 12))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(mode.title))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("routeMode.\(mode.rawValue)")
            }
        }
        .padding(4)
        .novaGlassCard(radius: NovaLayout.radius)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("routeTravelMode")
    }

    private var preferenceBar: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 5)) : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Menu {
                ForEach(ScheduleChoice.allCases, id: \.self) { choice in
                    Button {
                        selectSchedule(choice)
                    } label: {
                        HStack {
                            Text(choice.title)
                            if scheduleChoice == choice { Image(systemName: "checkmark") }
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(scheduleChoice == .now ? Color.secondary : NovaPalette.accent)
                    Text(scheduleChoice.title)
                    Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .padding(.horizontal, 13)
                .frame(minHeight: NovaLayout.tap)
                .novaGlassCard(radius: 999)
            }

            if session.draft.mode.supportsDrivingPreferences {
                Menu {
                    Toggle("Avoid highways", isOn: preference(\.avoidHighways))
                    Toggle("Avoid tolls", isOn: preference(\.avoidTolls))
                    Toggle("Avoid ferries", isOn: preference(\.avoidFerries))
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "slider.horizontal.3")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(hasAvoidPreferences ? NovaPalette.accent : Color.secondary)
                        Text(avoidSummary)
                        Image(systemName: "chevron.down").font(.caption2.weight(.bold))
                    }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(hasAvoidPreferences ? NovaPalette.accent : Color.primary)
                    .padding(.horizontal, 13)
                    .frame(minHeight: NovaLayout.tap)
                    .novaGlassCard(radius: 999, highlighted: hasAvoidPreferences)
                }
            }
            if session.draft.mode != .transit {
                Menu {
                    ForEach(RoutingProviderKind.selectableForNavigation, id: \.self) { kind in
                        Button {
                            RoutingSettingsStore.setPreferredProvider(kind)
                            provider = kind
                            if session.selected != nil { session.start() }
                        } label: {
                            if provider == kind {
                                Label(kind.title, systemImage: "checkmark")
                            } else {
                                Text(kind.title)
                            }
                        }
                    }
                } label: {
                    Label(provider == .automatic ? String(localized: "Automatic") : provider.shortName,
                          systemImage: "network")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 12)
                        .frame(minHeight: NovaLayout.tap)
                        .novaGlassCard(radius: NovaLayout.radius)
                }
                .accessibilityLabel("Routing provider")
                .accessibilityValue(Text(provider.title))
                .accessibilityIdentifier("plannerRoutingProvider")
            }
        }
    }

    private var transitPreferences: Binding<TransitRoutePreferences> {
        Binding(get: { session.draft.preferences.transit }, set: { value in
            var preferences = session.draft.preferences
            preferences.transit = value
            session.setPreferences(preferences)
        })
    }

    private var transitControls: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Button {
                transitSheet = .schedule
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "clock.fill").foregroundStyle(NovaPalette.accent)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(scheduleChoice.title).font(.subheadline.weight(.semibold))
                        if let date = session.draft.schedule.date {
                            Text(date, format: .dateTime.weekday(.short).day().month(.abbreviated).hour().minute())
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.down").font(.caption.weight(.semibold))
                }
                .padding(.horizontal, 12)
                .frame(minHeight: NovaLayout.tap)
                .novaGlassCard(radius: 14, highlighted: scheduleChoice != .now)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plannerTransitSchedule")

            let filtered = session.draft.preferences.transit.isFiltered
            Button {
                transitSheet = .filters
            } label: {
                Label(filtered ? "Transit filters active" : "Transit filters",
                      systemImage: "line.3.horizontal.decrease")
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .frame(minHeight: NovaLayout.tap)
                    .novaGlassCard(radius: 14, highlighted: filtered)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("plannerTransitFilters")
        }
    }

    private var hasAvoidPreferences: Bool {
        session.draft.preferences.avoidHighways || session.draft.preferences.avoidTolls || session.draft.preferences.avoidFerries
    }

    private var avoidSummary: LocalizedStringKey {
        hasAvoidPreferences ? "Avoid (active)" : "Avoid"
    }

    private var waypoints: some View {
        let ordered = session.draft.ordered
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Text("Itinerary")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .textCase(.uppercase)
                Spacer()
                if !session.draft.stops.isEmpty {
                    Text("\(ordered.count)/\(RouteDraft.maximumPositions)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Menu {
                    Button("Reverse itinerary", systemImage: "arrow.up.arrow.down") {
                        session.reverseItinerary()
                    }
                    .disabled(ordered.count < 2)
                    Button("Undo", systemImage: "arrow.uturn.backward") {
                        session.undo()
                    }
                    .disabled(!session.canUndo)
                    Divider()
                    Toggle("Keep origin fixed", isOn: Binding(
                        get: { session.draft.fixOrigin },
                        set: { session.setFixedEndpoints(origin: $0, destination: session.draft.fixDestination) }
                    ))
                    Toggle("Keep destination fixed", isOn: Binding(
                        get: { session.draft.fixDestination },
                        set: { session.setFixedEndpoints(origin: session.draft.fixOrigin, destination: $0) }
                    ))
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.accent)
                        .novaHitTarget()
                }
                .accessibilityLabel("Itinerary actions")
                .accessibilityIdentifier("routeItineraryActions")
            }
            .padding(.horizontal, 12)
            .padding(.top, 10)
            .padding(.bottom, 4)

            if session.draft.start == nil { endpointPlaceholder(isStart: true) }
            ForEach(Array(ordered.enumerated()), id: \.element.id) { index, waypoint in
                if index > 0 {
                    Divider().padding(.leading, 44)
                }
                waypointRow(waypoint, index: index, count: ordered.count)
                    .dropDestination(for: String.self) { items, _ in
                        guard let text = items.first, let id = UUID(uuidString: text), id != waypoint.id else {
                            return false
                        }
                        return session.moveWaypoint(id: id, to: index)
                    }
            }
            if session.draft.destination == nil { endpointPlaceholder(isStart: false) }

            if session.draft.mode.supportsIntermediateStops {
                Divider().padding(.leading, 14)
                Button {
                    NovaHaptics.selection()
                    flow.edit(.newStop)
                } label: {
                    Label("Add stop", systemImage: "plus.circle")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.accent)
                        .padding(.horizontal, 14)
                        .frame(maxWidth: .infinity, minHeight: NovaLayout.tap, alignment: .leading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(session.draft.stops.count >= RouteDraft.maxStops)
                .accessibilityIdentifier("routeAddStop")
            }

            if session.canOptimize || optimizationIsActive {
                Divider().padding(.leading, 14)
                RouteOptimizationControl(session: session)
                    .padding(12)
            }
        }
        .novaGlassCard(radius: 20)
        .sheet(item: $editingWaypoint) { waypoint in
            RouteWaypointDetailsView(session: session, waypoint: waypoint)
        }
    }

    private func endpointPlaceholder(isStart: Bool) -> some View {
        Button {
            flow.edit(isStart ? .start : .destination)
        } label: {
            Label(isStart ? "Choose start" : "Choose destination",
                  systemImage: isStart ? "location" : "mappin.circle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NovaPalette.accent)
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(isStart ? "routeChooseStart" : "routeChooseDestination")
    }

    private var optimizationIsActive: Bool {
        if case .idle = session.optimizationState { return false }
        return true
    }

    private func waypointRow(_ waypoint: RouteWaypoint, index: Int, count: Int) -> some View {
        let isOrigin = waypoint.id == session.draft.start?.id
        let isDestination = waypoint.id == session.draft.destination?.id
        let name = isOrigin
            ? LocalizedStringKey("Start")
            : (isDestination ? LocalizedStringKey("Destination") : LocalizedStringKey("Stop \(index)"))
        let icon = isOrigin ? "location.fill" : (isDestination ? "mappin" : "\(index).circle.fill")
        let color = isOrigin ? NovaPalette.accent : (isDestination ? NovaPalette.critical : .orange)
        let stop = session.itinerarySchedule?.stops.first { $0.waypointID == waypoint.id }
        return HStack(spacing: 4) {
            Button {
                flow.edit(target(for: waypoint, index: index, count: count))
            } label: {
                HStack(spacing: 10) {
                    VStack(spacing: 2) {
                        Rectangle()
                            .fill(index > 0 ? Color.secondary.opacity(0.35) : Color.clear)
                            .frame(width: 2, height: 10)
                        Image(systemName: icon)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(.white)
                            .frame(width: 22, height: 22)
                            .background(color.gradient, in: Circle())
                        Rectangle()
                            .fill(index < count - 1 ? Color.secondary.opacity(0.35) : Color.clear)
                            .frame(width: 2, height: 10)
                    }
                    .frame(width: 24)

                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 5) {
                            Text(name)
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                            if waypoint.isLocked {
                                Image(systemName: "lock.fill")
                                    .font(.caption2)
                                    .foregroundStyle(NovaPalette.accent)
                                    .accessibilityLabel("Locked position")
                            }
                        }
                        Text(waypoint.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                        HStack(spacing: 8) {
                            if waypoint.plannedVisit > 0 {
                                Label(durationLabel(waypoint.plannedVisit), systemImage: "clock")
                            }
                            if let window = waypoint.timeWindow {
                                Label(window.summary, systemImage: "calendar")
                            }
                            if let conflict = stop?.conflicts.first {
                                Label(conflict.isHard
                                      ? LocalizedStringKey("Conflict")
                                      : LocalizedStringKey("Warning"),
                                      systemImage: conflict.isHard
                                      ? "exclamationmark.triangle.fill" : "exclamationmark.circle")
                                    .foregroundStyle(conflict.isHard ? NovaPalette.critical : .orange)
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if let stop {
                        Text(stop.arrival.formatted(date: .omitted, time: .shortened))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 54)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier(isOrigin ? "routeOriginWaypoint" : isDestination ? "routeDestinationWaypoint" : "routePosition\(index)")

            Menu {
                if index > 0 {
                    Button("Set as origin", systemImage: "location.fill") {
                        _ = session.setAsOrigin(waypoint.id)
                    }
                }
                if index < count - 1 {
                    Button("Set as destination", systemImage: "mappin") {
                        _ = session.setAsDestination(waypoint.id)
                    }
                }
                if index > 0 {
                    Button("Move earlier", systemImage: "arrow.up") {
                        _ = session.moveWaypoint(id: waypoint.id, to: index - 1)
                    }
                }
                if index < count - 1 {
                    Button("Move later", systemImage: "arrow.down") {
                        _ = session.moveWaypoint(id: waypoint.id, to: index + 1)
                    }
                }
                Button(waypoint.isLocked
                       ? LocalizedStringKey("Unlock position")
                       : LocalizedStringKey("Lock position"),
                       systemImage: waypoint.isLocked ? "lock.open" : "lock") {
                    session.toggleLock(waypoint.id)
                }
                Button("Edit details", systemImage: "slider.horizontal.3") {
                    editingWaypoint = waypoint
                }
                if !isOrigin && !isDestination {
                    Button("Remove stop", systemImage: "trash", role: .destructive) {
                        session.removeStop(waypoint.id)
                    }
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 44)
            }
            .accessibilityLabel("Manage position")

            Image(systemName: "line.3.horizontal")
                .font(.caption.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: 34, height: 44)
                .contentShape(Rectangle())
                .draggable(waypoint.id.uuidString)
                .accessibilityLabel("Drag to reorder")
        }
    }

    private func target(for waypoint: RouteWaypoint, index: Int, count: Int) -> WaypointTarget {
        if waypoint.id == session.draft.start?.id { return .start }
        if waypoint.id == session.draft.destination?.id { return .destination }
        return .stop(waypoint.id)
    }

    private func durationLabel(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        if minutes >= 60 {
            let hours = minutes / 60
            let rem = minutes % 60
            return rem == 0 ? "\(hours) h" : "\(hours) h \(rem) min"
        }
        return "\(minutes) min"
    }

    private var scheduleChoice: ScheduleChoice {
        switch session.draft.schedule {
        case .now: .now
        case .depart: .depart
        case .arrive: .arrive
        }
    }

    private func selectSchedule(_ choice: ScheduleChoice) {
        let date = session.draft.schedule.date ?? Date().addingTimeInterval(1_800)
        switch choice {
        case .now: session.setSchedule(.now)
        case .depart: session.setSchedule(.depart(date))
        case .arrive: session.setSchedule(.arrive(date))
        }
    }

    private func preference(_ path: WritableKeyPath<RoutePreferences, Bool>) -> Binding<Bool> {
        Binding(get: { session.draft.preferences[keyPath: path] }, set: { value in
            var preferences = session.draft.preferences
            preferences[keyPath: path] = value
            session.setPreferences(preferences)
        })
    }

    @ViewBuilder
    private var calculationStatus: some View {
        switch session.state {
        case .editing:
            calculateButton(session.draft.mode == .transit ? "Find connections" : "Calculate route")
        case .waitingForLocation:
            VStack(alignment: .leading, spacing: 10) {
                NovaNotice(title: "Current location is unavailable. Try again or choose another point.",
                           icon: "location.slash", tone: .warning)
                calculateButton("Try again")
            }
        case .loading:
            HStack(spacing: 12) {
                ProgressView()
                Text("Calculating route")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Button("Cancel", role: .cancel) { session.cancel() }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .padding(14)
            .novaGlassCard(radius: 16)
        case let .partial(failure), let .legFailed(failure):
            let start = session.resolvedWaypoints.indices.contains(failure.legIndex)
                ? session.resolvedWaypoints[failure.legIndex].title : ""
            let end = session.resolvedWaypoints.indices.contains(failure.legIndex + 1)
                ? session.resolvedWaypoints[failure.legIndex + 1].title : ""
            VStack(alignment: .leading, spacing: 8) {
                Text("Could not calculate \(start) → \(end)").font(.headline)
                Text(calculationMessage(failure.issue)).font(.subheadline).foregroundStyle(.secondary)
                if !failure.completedLegs.isEmpty {
                    Text("The map shows only the completed sections.").font(.footnote).foregroundStyle(.secondary)
                    Button("Fit route on map", systemImage: "arrow.up.left.and.arrow.down.right") {
                        session.showOverview()
                        showMap()
                    }
                }
                calculateButton("Try again")
            }
            .padding(14)
            .novaGlassCard(radius: 18)
        case let .failed(issue):
            VStack(alignment: .leading, spacing: 10) {
                Text(calculationMessage(issue)).font(.subheadline).foregroundStyle(.secondary)
                calculateButton("Try again")
            }
            .padding(14)
            .novaGlassCard(radius: 18)
        case .cancelled:
            VStack(alignment: .leading, spacing: 8) {
                Text("Calculation cancelled").font(.footnote).foregroundStyle(.secondary)
                calculateButton("Calculate route")
            }
        case .ready:
            Button("Recalculate", systemImage: "arrow.clockwise") { calculate() }
                .font(.subheadline.weight(.semibold))
                .frame(minHeight: 44)
        }
    }

    private func calculationMessage(_ issue: RoutingIssue) -> LocalizedStringKey {
        if issue == .noRoute, session.draft.mode == .transit, session.draft.preferences.transit.isFiltered {
            return "No journeys match these transit filters. Change a filter or try a different time."
        }
        return issue.message
    }

    private func calculateButton(_ title: LocalizedStringKey) -> some View {
        Button(action: calculate) {
            Label(title, systemImage: "point.topleft.down.to.point.bottomright.curvepath")
        }
        .buttonStyle(NovaPrimaryActionStyle())
        .disabled(session.draft.start == nil || session.draft.destination == nil)
        .accessibilityIdentifier("calculateRoute")
    }

    private func calculate() {
        NovaHaptics.impact(.light)
        if session.usesCurrentPosition { requestLocation() }
        flow.showsDraft = false
        session.start()
    }
}

private extension RoutingIssue {
    var message: LocalizedStringKey {
        switch self {
        case .offline: "Connect to the internet to calculate a route."
        case .noRoute: "No route was found for this travel mode and these points."
        case .throttled: "The route provider is limiting requests. Wait a moment and try again."
        case .unavailable: "The route provider could not calculate this route. Try again."
        case .identicalPoints: "Choose two different points for this section."
        case .invalidSchedule: "Choose a future departure or arrival time."
        case .pointUnavailable: "A waypoint is unavailable. Edit the point or try again."
        case .unsupportedMode: "The selected provider does not support this travel mode. Choose another provider or enable fallback in Settings."
        }
    }
}
