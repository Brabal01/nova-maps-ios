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

    let flow: RouteFlow
    let map: MapEngine
    let favorites: [SavedPin]
    let units: DistanceUnits
    let requestLocation: () -> Void
    let selectOnMap: () -> Void
    let showMap: () -> Void
    let startNavigation: () -> Void
    @Environment(\.timeZone) private var timeZone

    private var session: RoutePlanningSession { flow.session }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if flow.loadingRecord {
                ProgressView("Opening itinerary")
            } else if flow.target != nil {
                RouteWaypointEditor(flow: flow, favorites: favorites, map: map,
                                    requestLocation: requestLocation, selectOnMap: selectOnMap)
            } else if flow.screen == .library {
                RouteLibraryView(flow: flow)
            } else if flow.screen == .steps, let route = session.selected {
                RouteManeuversView(route: route, waypoints: session.resolvedWaypoints, units: units,
                                   focus: { session.showManeuver($0); showMap() })
            } else if let place = flow.along.results.first(where: { $0.id == flow.selectedPlace }) {
                RouteNearbyDetail(place: place, units: units, canAdd: session.draft.stops.count < RouteDraft.maxStops) {
                    flow.clearPlace()
                    session.addAlongRoute(RouteWaypoint(place: place.place), onLeg: place.proximity.legIndex)
                }
            } else if session.selected != nil && !flow.showsDraft {
                modePicker
                RoutePreviewContents(flow: flow, units: units, showMap: showMap, startNavigation: startNavigation)
            } else {
                if session.selected != nil {
                    Button("Route preview", systemImage: "map") { flow.showsDraft = false }.novaHitTarget()
                }
                modePicker
                waypoints
                preferenceBar
                if scheduleChoice != .now, let date = session.draft.schedule.date {
                    VStack(alignment: .leading, spacing: 6) {
                        DatePicker(scheduleChoice.title, selection: Binding(
                            get: { session.draft.schedule.date ?? date },
                            set: { session.setSchedule(scheduleChoice == .arrive ? .arrive($0) : .depart($0)) }
                        ), displayedComponents: [.date, .hourAndMinute])
                        Text("Times use \(timeZone.identifier).").font(.caption).foregroundStyle(.secondary)
                    }
                    .padding(10)
                    .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: NovaLayout.radius))
                }
                calculationStatus
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var modePicker: some View {
        HStack(spacing: 4) {
            ForEach(RouteMode.supported, id: \.self) { mode in
                let selected = session.draft.mode == mode
                Button {
                    session.setMode(mode)
                } label: {
                    Image(systemName: mode.symbol)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(selected ? .primary : .secondary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(selected ? NovaPalette.card : Color.clear, in: Capsule())
                        .shadow(color: selected ? .black.opacity(0.08) : .clear, radius: 3, y: 1)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(mode.title))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("routeMode.\(mode.rawValue)")
            }
        }
        .padding(4)
        .background(NovaPalette.inset, in: Capsule())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("routeTravelMode")
    }

    private var preferenceBar: some View {
        HStack(spacing: 8) {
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
                HStack(spacing: 4) {
                    Text(scheduleChoice.title)
                    Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.primary)
                .padding(.horizontal, 12)
                .frame(minHeight: 36)
                .background(NovaPalette.inset, in: Capsule())
            }

            if session.draft.mode.supportsDrivingPreferences {
                Menu {
                    Toggle("Avoid highways", isOn: preference(\.avoidHighways))
                    Toggle("Avoid tolls", isOn: preference(\.avoidTolls))
                    Toggle("Avoid ferries", isOn: preference(\.avoidFerries))
                } label: {
                    HStack(spacing: 4) {
                        Text(avoidSummary)
                        Image(systemName: "chevron.down").font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(hasAvoidPreferences ? NovaPalette.accent : .primary)
                    .padding(.horizontal, 12)
                    .frame(minHeight: 36)
                    .background(NovaPalette.inset, in: Capsule())
                }
            }
            Spacer(minLength: 0)
        }
    }

    private var hasAvoidPreferences: Bool {
        session.draft.preferences.avoidHighways || session.draft.preferences.avoidTolls || session.draft.preferences.avoidFerries
    }

    private var avoidSummary: LocalizedStringKey {
        hasAvoidPreferences ? "Avoid (active)" : "Avoid"
    }

    private var waypoints: some View {
        VStack(alignment: .leading, spacing: 4) {
            waypoint("Start", target: .start, icon: "location.circle", identifier: "routeStart")
            Divider().padding(.leading, 32)
            ForEach(Array(session.draft.stops.enumerated()), id: \.element.id) { index, stop in
                HStack(spacing: 4) {
                    waypoint("Stop \(index + 1)", target: .stop(stop.id), icon: "\((index + 1)).circle",
                             identifier: "routeStop\(index + 1)")
                    Menu {
                        if index > 0 {
                            Button("Move earlier", systemImage: "arrow.up") {
                                session.moveStop(from: index, to: index - 1)
                            }
                        }
                        if index < session.draft.stops.count - 1 {
                            Button("Move later", systemImage: "arrow.down") {
                                session.moveStop(from: index, to: index + 1)
                            }
                        }
                        Button("Remove stop", systemImage: "trash", role: .destructive) {
                            session.removeStop(stop.id)
                        }
                    } label: {
                        Image(systemName: "line.3.horizontal")
                            .frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Manage stop")
                    .draggable(stop.id.uuidString)
                }
                .dropDestination(for: String.self) { items, _ in
                    guard let text = items.first, let id = UUID(uuidString: text),
                          let source = session.draft.stops.firstIndex(where: { $0.id == id }),
                          let destination = session.draft.stops.firstIndex(where: { $0.id == stop.id }),
                          source != destination else { return false }
                    session.moveStop(from: source, to: destination)
                    return true
                }
            }
            waypoint("Destination", target: .destination, icon: "flag.checkered", identifier: "routeDestination")

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { waypointActions }
                VStack(alignment: .leading, spacing: 0) { waypointActions }
            }
            .padding(.horizontal, 12)
        }
        .padding(.vertical, 4)
        .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: 19))
    }

    @ViewBuilder
    private var waypointActions: some View {
        Button("Add stop", systemImage: "plus.circle") { flow.edit(.newStop) }
            .disabled(session.draft.stops.count >= RouteDraft.maxStops)
            .frame(minHeight: 44)
            .accessibilityIdentifier("routeAddStop")
        Button("Swap start and destination", systemImage: "arrow.up.arrow.down") {
            session.swapEndpoints()
        }
        .disabled(session.draft.start == nil || session.draft.destination == nil)
        .frame(minHeight: 44)
        .accessibilityIdentifier("routeSwap")
    }

    private func waypoint(_ name: LocalizedStringKey, target: WaypointTarget,
                          icon: String, identifier: String) -> some View {
        Button {
            flow.edit(target)
        } label: {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text(name).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    if let point = session.waypoint(for: target) {
                        Text(point.title).font(.subheadline.weight(.medium))
                    } else {
                        Text("Choose a place").font(.subheadline.weight(.medium))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } icon: {
                Image(systemName: icon).frame(width: 21)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
    }

    private var schedule: some View {
        VStack(alignment: .leading, spacing: 7) {
            Picker("Route time", selection: Binding(get: { scheduleChoice }, set: { choice in selectSchedule(choice) })) {
                ForEach(ScheduleChoice.allCases, id: \.self) { choice in
                    Text(choice.title).tag(choice)
                }
            }
            .pickerStyle(.menu)
            .frame(minHeight: 44)

            if let date = session.draft.schedule.date {
                DatePicker(scheduleChoice.title, selection: Binding(
                    get: { session.draft.schedule.date ?? date },
                    set: { session.setSchedule(scheduleChoice == .arrive ? .arrive($0) : .depart($0)) }
                ), displayedComponents: [.date, .hourAndMinute])
                Text("Times use \(timeZone.identifier).").font(.footnote).foregroundStyle(.secondary)
            }
        }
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

    private var preferences: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle("Avoid highways", isOn: preference(\.avoidHighways))
            Toggle("Avoid tolls", isOn: preference(\.avoidTolls))
            Text("Apple can still return routes with tolls or highways.")
                .font(.footnote).foregroundStyle(.secondary)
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
            calculateButton("Calculate route")
        case .waitingForLocation:
            Label("Current location is unavailable. Try again or choose another point.", systemImage: "location.slash")
                .font(.subheadline)
            calculateButton("Try again")
        case .loading:
            ProgressView("Calculating with Apple Maps")
            Button("Cancel calculation", role: .cancel) { session.cancel() }
                .frame(minHeight: 44)
        case let .partial(failure), let .legFailed(failure):
            let start = session.resolvedWaypoints.indices.contains(failure.legIndex)
                ? session.resolvedWaypoints[failure.legIndex].title : ""
            let end = session.resolvedWaypoints.indices.contains(failure.legIndex + 1)
                ? session.resolvedWaypoints[failure.legIndex + 1].title : ""
            Text("Could not calculate \(start) → \(end)").font(.headline)
            Text(failure.issue.message)
            if !failure.completedLegs.isEmpty {
                Text("The map shows only the completed sections.").font(.footnote)
                Button("Fit route on map", systemImage: "arrow.up.left.and.arrow.down.right") {
                    session.showOverview()
                    showMap()
                }
            }
            calculateButton("Try again")
        case let .failed(issue):
            Text(issue.message).font(.subheadline).foregroundStyle(.secondary)
            calculateButton("Try again")
        case .cancelled:
            Text("Calculation cancelled").font(.footnote).foregroundStyle(.secondary)
            calculateButton("Calculate route")
        case .ready:
            Button("Recalculate", systemImage: "arrow.clockwise") { calculate() }
                .frame(minHeight: 44)
        }
    }

    private func calculateButton(_ title: LocalizedStringKey) -> some View {
        Button(title, systemImage: "point.topleft.down.to.point.bottomright.curvepath", action: calculate)
            .buttonStyle(.borderedProminent)
            .disabled(session.draft.start == nil || session.draft.destination == nil)
            .accessibilityIdentifier("calculateRoute")
    }

    private func calculate() {
        if session.usesCurrentPosition { requestLocation() }
        flow.showsDraft = false
        session.start()
    }
}

private extension RoutingIssue {
    var message: LocalizedStringKey {
        switch self {
        case .offline: "Connect to the internet to calculate a route."
        case .noRoute: "Apple Maps found no route for this mode and these points."
        case .throttled: "Apple Maps is limiting requests. Wait a moment and try again."
        case .unavailable: "Apple Maps could not calculate this route. Try again."
        case .identicalPoints: "Choose two different points for this section."
        case .invalidSchedule: "Choose a future departure or arrival time."
        case .pointUnavailable: "A waypoint is unavailable. Edit the point or try again."
        case .unsupportedMode: "This mode is unavailable on this version of iOS."
        }
    }
}
