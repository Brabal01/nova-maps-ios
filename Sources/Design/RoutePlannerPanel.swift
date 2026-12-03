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
    let cachedTopology: RoadGraph?
    let requestLocation: () -> Void
    let selectOnMap: () -> Void
    let showMap: () -> Void
    let startNavigation: () -> Void
    @Environment(\.timeZone) private var timeZone

    private var session: RoutePlanningSession { flow.session }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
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
                modePicker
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
                    .padding(12)
                    .novaGlassCard(radius: 16)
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
                    NovaHaptics.selection()
                    withAnimation(.snappy(duration: 0.22)) {
                        session.setMode(mode)
                    }
                } label: {
                    Image(systemName: mode.symbol)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(selected ? Color.white : Color.secondary)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background {
                            if selected {
                                Capsule().fill(NovaPalette.accentGradient)
                                    .shadow(color: NovaPalette.accent.opacity(0.28), radius: 5, y: 2)
                            }
                        }
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(mode.title))
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("routeMode.\(mode.rawValue)")
            }
        }
        .padding(4)
        .novaGlassCard(radius: 999)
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
                .frame(minHeight: 38)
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
                    .frame(minHeight: 38)
                    .novaGlassCard(radius: 999, highlighted: hasAvoidPreferences)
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
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    waypoint("Start", target: .start, badgeColor: NovaPalette.accent,
                             icon: "location.fill", showTopRail: false, showBottomRail: true, identifier: "routeStart")

                    ForEach(Array(session.draft.stops.enumerated()), id: \.element.id) { index, stop in
                        Divider().padding(.leading, 44)
                        HStack(spacing: 4) {
                            waypoint("Stop \(index + 1)", target: .stop(stop.id), badgeColor: .orange,
                                     icon: "\(index + 1).circle.fill", showTopRail: true, showBottomRail: true,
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
                                    .foregroundStyle(.secondary)
                                    .frame(width: 40, height: 44)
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

                    Divider().padding(.leading, 44)
                    waypoint("Destination", target: .destination, badgeColor: NovaPalette.critical,
                             icon: "mappin", showTopRail: true, showBottomRail: false, identifier: "routeDestination")
                }

                Button {
                    NovaHaptics.selection()
                    session.swapEndpoints()
                } label: {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(NovaPalette.accent)
                        .frame(width: 38, height: 38)
                        .background(NovaPalette.accent.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(session.draft.start == nil || session.draft.destination == nil)
                .padding(.trailing, 10)
                .accessibilityLabel("Swap start and destination")
                .accessibilityIdentifier("routeSwap")
            }

            Divider().padding(.leading, 14)

            Button {
                NovaHaptics.selection()
                flow.edit(.newStop)
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "plus.circle.fill")
                        .font(.body)
                        .foregroundStyle(NovaPalette.accent)
                    Text("Add stop")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NovaPalette.accent)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(session.draft.stops.count >= RouteDraft.maxStops)
            .accessibilityIdentifier("routeAddStop")
        }
        .novaGlassCard(radius: 20)
    }

    private func waypoint(_ name: LocalizedStringKey, target: WaypointTarget, badgeColor: Color,
                          icon: String, showTopRail: Bool, showBottomRail: Bool,
                          identifier: String) -> some View {
        Button {
            flow.edit(target)
        } label: {
            HStack(spacing: 10) {
                VStack(spacing: 2) {
                    Rectangle()
                        .fill(showTopRail ? Color.secondary.opacity(0.35) : Color.clear)
                        .frame(width: 2, height: 10)
                    Image(systemName: icon)
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 22, height: 22)
                        .background(badgeColor.gradient, in: Circle())
                    Rectangle()
                        .fill(showBottomRail ? Color.secondary.opacity(0.35) : Color.clear)
                        .frame(width: 2, height: 10)
                }
                .frame(width: 24)

                VStack(alignment: .leading, spacing: 2) {
                    Text(name).font(.caption2.weight(.bold)).foregroundStyle(.secondary).textCase(.uppercase)
                    if let point = session.waypoint(for: target) {
                        Text(point.title)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                    } else {
                        Text("Choose a place")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 12)
            .frame(minHeight: 50)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(identifier)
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
            calculateButton("Calculate route")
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
                Text(failure.issue.message).font(.subheadline).foregroundStyle(.secondary)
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
                Text(issue.message).font(.subheadline).foregroundStyle(.secondary)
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

    private func calculateButton(_ title: LocalizedStringKey) -> some View {
        Button(action: calculate) {
            Label(title, systemImage: "point.topleft.down.to.point.bottomright.curvepath")
                .font(.headline.weight(.bold))
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(NovaPalette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(session.draft.start == nil || session.draft.destination == nil)
        .opacity(session.draft.start == nil || session.draft.destination == nil ? 0.45 : 1)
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
