import SwiftUI
import UIKit

@MainActor
struct RoutePreviewContents: View {
    private struct SharePayload: Identifiable {
        let id = UUID()
        let text: String
    }

    let flow: RouteFlow
    let units: DistanceUnits
    let showMap: () -> Void
    let startNavigation: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @State private var sharePayload: SharePayload?
    @State private var confirmLocationSharing = false
    @State private var showSaved = false
    @State private var saving = false
    @State private var routeName = ""

    private var session: RoutePlanningSession { flow.session }

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            if let selected = session.selected {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(RouteText.duration(selected.duration, locale: locale))
                            .font(.title2.bold().monospacedDigit())
                        HStack(spacing: 6) {
                            if let arrival = selected.arrival {
                                Text("\(RouteText.clock(arrival, locale: locale)) ETA")
                            }
                            Text("·")
                            Text(units.navigationDistance(meters: selected.distance, locale: locale))
                        }
                        .font(.subheadline.monospacedDigit())
                        .foregroundStyle(.secondary)
                        if selected.isTransit {
                            transitBadges(selected.transitLegs)
                        } else if let fallback = selected.providerMetadata.fallbackFrom {
                            Text("Fallback: \(selected.providerMetadata.provider.shortName) (after \(fallback.shortName))")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Spacer(minLength: 4)
                    Button(action: startNavigation) {
                        Text("GO")
                            .font(.headline.bold())
                            .padding(.horizontal, 20)
                            .frame(minHeight: 46)
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(.white)
                    .background(NovaPalette.startFill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .accessibilityLabel(Text("Start navigation"))
                    .accessibilityIdentifier("startGuidance")
                }
                .padding(14)
                .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                .shadow(color: .black.opacity(0.05), radius: 6, y: 2)

                Text("Route options").font(.caption.weight(.bold)).foregroundStyle(.secondary).accessibilityAddTraits(.isHeader)
                ForEach(session.alternatives) { route in
                    alternative(route, selected: selected)
                }
                if session.showsLimitedAlternatives {
                    Text("Some alternative sections could not be calculated.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if session.draft.mode == .driving { warnings(selected) }

                ViewThatFits(in: .horizontal) {
                    HStack { previewActions }
                    VStack(alignment: .leading, spacing: 0) { previewActions }
                }

                DisclosureGroup("Route details") { legs(selected) }
                alongRoute
                DisclosureGroup("Save and share itinerary") { transferActions }
            }
        }
        .sheet(item: $sharePayload) { ActivitySheet(text: $0.text) }
        .confirmationDialog("Share your current location?", isPresented: $confirmLocationSharing, titleVisibility: .visible) {
            Button("Share without GPS coordinates") { share(includeCurrent: false) }
            Button("Include GPS coordinates") { share(includeCurrent: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Exact GPS coordinates would appear in the shared itinerary and link.")
        }
        .alert("Save itinerary", isPresented: $saving) {
            TextField("Route name", text: $routeName)
            Button("Cancel", role: .cancel) {}
            Button("Save") {
                showSaved = flow.saveItinerary(name: routeName)
            }
            .disabled(routeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func alternative(_ route: RouteAlternative, selected: RouteAlternative) -> some View {
        let isSelected = route.id == selected.id
        return Button {
            flow.selectAlternative(route.id)
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .firstTextBaseline) {
                    Text(RouteText.duration(route.duration, locale: locale)).font(.title2.bold())
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.blue)
                            .accessibilityHidden(true)
                    }
                }
                if route.isTransit {
                    transitBadges(route.transitLegs)
                } else if route.legs.count == 1, let title = route.legs.first?.option.name, !title.isEmpty {
                    Text(title).font(.subheadline.weight(.semibold))
                }
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 9) { distanceAndArrival(route) }
                    VStack(alignment: .leading, spacing: 2) { distanceAndArrival(route) }
                }
                if !isSelected {
                    let delta = route.duration - selected.duration
                    let difference = RouteText.duration(abs(delta), locale: locale)
                    if abs(delta) < 60 {
                        Text("Within one minute of the selected route").font(.caption)
                    } else if delta > 0 {
                        Text("\(difference) slower").font(.caption)
                    } else {
                        Text("\(difference) faster").font(.caption)
                    }
                }
                if session.draft.mode == .driving {
                    Text(route.tolls.label).font(.caption)
                }
                ForEach(route.notices, id: \.self) { notice in
                    Label(notice, systemImage: "exclamationmark.triangle").font(.caption)
                        .foregroundStyle(.primary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(isSelected ? NovaPalette.accent.opacity(0.10) : NovaPalette.inset,
                        in: RoundedRectangle(cornerRadius: NovaLayout.radius))
            .foregroundStyle(.primary)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("routeAlternative")
    }

    @ViewBuilder
    private func transitBadges(_ legs: [TransitLegDetails]) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(legs) { leg in
                    if leg.isTransitVehicle {
                        let bg = leg.colorHex.flatMap(RouteOverlayManager.color(fromHex:)).map(Color.init(uiColor:)) ?? NovaPalette.accent
                        let fg = leg.textColorHex.flatMap(RouteOverlayManager.color(fromHex:)).map(Color.init(uiColor:)) ?? Color.white
                        HStack(spacing: 4) {
                            Image(systemName: leg.kind.symbol).font(.caption2)
                            Text(leg.shortName ?? leg.kind.title).font(.caption.bold())
                        }
                        .foregroundStyle(fg)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(bg, in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                    } else if leg.distance >= 30 {
                        Image(systemName: "figure.walk")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func distanceAndArrival(_ route: RouteAlternative) -> some View {
        Text(units.navigationDistance(meters: route.distance, locale: locale))
            .font(.subheadline.monospacedDigit()).foregroundStyle(.secondary)
        if let arrival = route.arrival {
            let time = Calendar.current.isDateInToday(arrival)
                ? RouteText.clock(arrival, locale: locale) : RouteText.date(arrival, locale: locale)
            Label("Estimated arrival \(time)", systemImage: "clock")
                .font(.subheadline).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private func warnings(_ route: RouteAlternative) -> some View {
        if session.draft.preferences.avoidHighways && route.highways == .present {
            NovaNotice(title: "This route still uses highways.", icon: "exclamationmark.triangle", tone: .warning)
        }
        if session.draft.preferences.avoidTolls && route.tolls == .present {
            NovaNotice(title: "This route still has tolls.", icon: "exclamationmark.triangle", tone: .warning)
        }
    }

    @ViewBuilder
    private var previewActions: some View {
        Button("Fit route on map", systemImage: "arrow.up.left.and.arrow.down.right") {
            session.showOverview()
            showMap()
        }
        .frame(minHeight: 44)
        Button("Preview steps", systemImage: "list.number") { flow.screen = .steps }
            .frame(minHeight: 44)
            .accessibilityIdentifier("previewRouteSteps")
        Button("Edit route", systemImage: "slider.horizontal.3") { flow.showsDraft = true }
            .frame(minHeight: 44)
            .accessibilityIdentifier("editRouteDraft")
    }

    private func legs(_ route: RouteAlternative) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let departure = route.departure {
                Text("Estimated departure \(RouteText.date(departure, locale: locale))").font(.subheadline)
            }
            if route.legs.count > 1 {
                DisclosureGroup("Trip sections") {
                    ForEach(route.legs) { leg in
                        VStack(alignment: .leading, spacing: 3) {
                            Text(RouteText.legTitle(leg.index, in: session.resolvedWaypoints)).font(.subheadline.bold())
                            Text("\(RouteText.duration(leg.option.duration, locale: locale)) · \(units.navigationDistance(meters: leg.option.distance, locale: locale))")
                            Text("Estimated arrival \(RouteText.date(leg.arrival, locale: locale))")
                        }
                        .font(.footnote)
                        .padding(.vertical, 6)
                    }
                }
            }
            Text("Times are estimates based on Apple’s travel durations.").font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var alongRoute: some View {
        VStack(alignment: .leading, spacing: 8) {
            Menu {
                ForEach([PlaceCategory.fuel, .restaurants, .parking]) { category in
                    Button {
                        if let route = session.selected {
                            flow.clearPlace()
                            flow.along.find(category, along: route)
                        }
                    } label: {
                        Label(category.title, systemImage: category.symbol)
                    }
                }
            } label: {
                Label("Find along route", systemImage: "magnifyingglass").frame(minHeight: 44)
            }

            if flow.along.status == .loading { ProgressView("Searching along the route") }
            if flow.along.status == .unavailable { Text("Search along the route is unavailable.") }
            if flow.along.status == .partial { Text("Some search areas were unavailable.") }
            if flow.along.status != .idle && flow.along.status != .loading {
                Text("Search covers sampled areas. Distance is measured from the route line.")
                    .font(.footnote).foregroundStyle(.secondary)
                if flow.along.results.isEmpty && flow.along.status == .found {
                    Text("No matching places in the sampled areas.")
                }
            }
            ForEach(flow.along.results) { result in
                Button {
                    flow.focusPlace(result.id)
                } label: {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(result.place.title).font(.subheadline.bold())
                        Text("\(units.navigationDistance(meters: result.proximity.distance, locale: locale)) from route")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var transferActions: some View {
        VStack(alignment: .leading, spacing: 4) {
            Button("Save itinerary", systemImage: "bookmark") {
                routeName = flow.suggestedItineraryName
                saving = true
            }
            .frame(minHeight: 44)
            .disabled(RouteItinerary(draft: session.draft) == nil)
            if RouteItinerary(draft: session.draft) == nil {
                Text("Choose a map pin for any place without a saved reference to save this itinerary.")
                    .font(.footnote).foregroundStyle(.secondary)
            } else if showSaved {
                Text("Itinerary saved").font(.footnote).foregroundStyle(.secondary)
            }
            Button("Share itinerary", systemImage: "square.and.arrow.up") {
                if session.usesCurrentPosition { confirmLocationSharing = true }
                else { share(includeCurrent: false) }
            }
            .frame(minHeight: 44)

            if session.draft.mode != .cycling, let link = appleLink(includeCurrent: false) ?? appleLink(includeCurrent: true) {
                Button("Open in Apple Maps", systemImage: "map") { openURL(link.url) }
                    .frame(minHeight: 44)
                if link.includesStops {
                    Text("Apple Maps recalculates the itinerary.").font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text("Apple Maps recalculates a route between the start and destination.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func appleLink(includeCurrent: Bool) -> AppleMapsHandoff.Link? {
        let modern: Bool
        if #available(iOS 18.4, *) { modern = true } else { modern = false }
        let hasIntermediateLocation = session.resolvedWaypoints.dropFirst().contains { $0.reference == .currentLocation }
        if hasIntermediateLocation && !includeCurrent { return nil }
        return AppleMapsHandoff.link(waypoints: session.resolvedWaypoints, mode: session.draft.mode,
                                     preferences: session.draft.preferences, modern: modern,
                                     includeCurrentLocation: includeCurrent)
    }

    private func share(includeCurrent: Bool) {
        sharePayload = SharePayload(text: RouteSharing.itinerary(
            waypoints: session.resolvedWaypoints, modeName: session.draft.mode.title,
            link: appleLink(includeCurrent: includeCurrent), includeCurrentLocation: includeCurrent
        ))
    }
}

struct RouteManeuversView: View {
    let route: RouteAlternative
    let waypoints: [RouteWaypoint]
    let units: DistanceUnits
    let focus: (RouteManeuver) -> Void
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(route.legs) { leg in
                Text(RouteText.legTitle(leg.index, in: waypoints)).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(leg.option.notices, id: \.self) { notice in
                    Label(notice, systemImage: "exclamationmark.triangle").font(.footnote)
                }
                if !leg.option.steps.contains(where: \.hasInstruction) {
                    Text("Apple Maps provided no maneuvers for this section.").font(.footnote)
                }
                ForEach(leg.option.steps.filter(\.hasInstruction)) { step in
                    if step.geometry.isEmpty {
                        stepLabel(step)
                    } else {
                        Button { focus(step) } label: {
                            stepLabel(step)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func stepLabel(_ step: RouteManeuver) -> some View {
        HStack(alignment: .top, spacing: 10) {
            VStack(alignment: .leading, spacing: 3) {
                Text(step.presentationInstruction).font(.subheadline.bold())
                Text(units.navigationDistance(meters: step.distance, locale: locale)).font(.caption)
                if let notice = step.notice, !notice.isEmpty {
                    Text(notice).font(.caption)
                }
                if let lanes = step.lanes {
                    LaneGuidanceView(guidance: lanes)
                }
            }
            Spacer(minLength: 0)
            if !step.geometry.isEmpty {
                Image(systemName: "scope").accessibilityHidden(true)
            }
        }
        .frame(minHeight: 44)
        .padding(8)
        .background(.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10))
        .accessibilityElement(children: .combine)
    }
}

private struct LaneGuidanceView: View {
    let guidance: LaneGuidance

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack { lanes }
            VStack(alignment: .leading) { lanes }
        }
        .accessibilityElement(children: .combine)
    }

    private var lanes: some View {
        ForEach(Array(guidance.lanesInTravelOrder.enumerated()), id: \.offset) { _, lane in
            HStack(spacing: 3) {
                ForEach(lane.allowed, id: \.self) { direction in
                    Image(systemName: icon(direction))
                }
                if lane.recommended {
                    Image(systemName: "checkmark.circle.fill").foregroundStyle(.blue)
                }
            }
        }
    }

    private func icon(_ direction: LaneGuidance.Direction) -> String {
        switch direction {
        case .left: "arrow.turn.up.left"
        case .slightLeft, .mergeLeft: "arrow.up.left"
        case .straight: "arrow.up"
        case .slightRight, .mergeRight: "arrow.up.right"
        case .right: "arrow.turn.up.right"
        case .uTurn: "arrow.uturn.down"
        }
    }
}

private struct ActivitySheet: UIViewControllerRepresentable {
    let text: String

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [text], applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

enum RouteText {
    static func clock(_ date: Date, locale: Locale) -> String {
        NavigationValueFormatter.clock(date, locale: locale)
    }

    static func date(_ date: Date, locale: Locale) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(locale))
    }

    static func duration(_ duration: TimeInterval, locale: Locale) -> String {
        NavigationValueFormatter.duration(duration, locale: locale)
    }

    static func legTitle(_ index: Int, in waypoints: [RouteWaypoint]) -> String {
        guard waypoints.indices.contains(index), waypoints.indices.contains(index + 1) else { return "" }
        return "\(waypoints[index].title) → \(waypoints[index + 1].title)"
    }
}

private extension RouteFact {
    var label: LocalizedStringKey {
        switch self {
        case .present: "Contains toll roads"
        case .absent: "No tolls reported by Apple"
        case .unavailable: "Toll information unavailable"
        }
    }
}
