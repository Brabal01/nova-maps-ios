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
    @Environment(\.colorScheme) private var scheme
    @State private var sharePayload: SharePayload?
    @State private var confirmLocationSharing = false
    @State private var showSaved = false
    @State private var saving = false
    @State private var routeName = ""
    @State private var shareRecord: RouteRecord?

    private var session: RoutePlanningSession { flow.session }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let selected = session.selected {
                if selected.isTransit {
                    transitConnections(selected: selected)
                } else {
                    routeCarousel(selected: selected)
                }

                if session.showsLimitedAlternatives {
                    Text("Some alternative sections could not be calculated.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if session.draft.mode == .driving { warnings(selected) }

                // Quick action pill bar
                HStack(spacing: 8) {
                    previewPill("Preview steps", icon: "list.number", id: "previewRouteSteps") {
                        flow.screen = .steps
                    }
                    previewPill("Edit route", icon: "slider.horizontal.3", id: "editRouteDraft") {
                        flow.showsDraft = true
                    }
                    previewPill("Overview", icon: "arrow.up.left.and.arrow.down.right", id: "fitRouteOnMap") {
                        session.showOverview()
                        showMap()
                    }
                }

                DisclosureGroup("Route details") { legs(selected) }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .novaGlassCard(radius: 16)

                if !selected.isTransit {
                    alongRoute
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .novaGlassCard(radius: 16)
                }

                DisclosureGroup("Save and share itinerary") { transferActions }
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .novaGlassCard(radius: 16)
            }
        }
        .sheet(item: $sharePayload) { ActivitySheet(text: $0.text) }
        .sheet(item: $shareRecord) { RouteSharePreviewView(record: $0) }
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

    private var destinationSubtitle: String {
        let dest = session.draft.destination?.title ?? ""
        return dest.isEmpty ? String(localized: "Selected destination") : dest
    }

    private func routeCarousel(selected: RouteAlternative) -> some View {
        let fastest = session.alternatives.map(\.duration).min() ?? selected.duration
        return VStack(alignment: .leading, spacing: 12) {
            // Reference 02 Header: Route to destination + Save route button
            HStack(spacing: 10) {
                Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(NovaPalette.accent)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text("Route to destination")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(NovaPalette.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                    Text(destinationSubtitle)
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    NovaHaptics.selection()
                    routeName = flow.suggestedItineraryName
                    saving = true
                } label: {
                    Image(systemName: showSaved ? "bookmark.fill" : "bookmark")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(showSaved ? NovaPalette.accent : NovaPalette.textPrimary)
                        .frame(width: 44, height: 44)
                        .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                }
                .buttonStyle(NovaPressButtonStyle())
                .accessibilityLabel("Save route")
                .accessibilityIdentifier("saveRouteButton")
            }

            // Vertical stack of full-width route cards (Reference 02)
            VStack(spacing: 8) {
                ForEach(session.alternatives) { route in
                    routeCard(route, selected: selected, fastest: fastest)
                        .id(route.id)
                }
            }
            .accessibilityIdentifier("routeCarouselScroll")

            startButton
        }
    }

    private func transitConnections(selected: RouteAlternative) -> some View {
        let alternatives = session.alternatives
        let start = alternatives.compactMap { $0.transitLegs.first?.start }.min()
        let end = alternatives.compactMap { $0.transitLegs.last?.end }.max()
        let window: ClosedRange<Date>? = if let start, let end, end > start { start...end } else { nil }
        return VStack(alignment: .leading, spacing: 10) {
            Text("Connections").font(.headline).accessibilityAddTraits(.isHeader)
            if let window {
                HStack {
                    Text(RouteText.clock(window.lowerBound, locale: locale))
                    Spacer(minLength: 8)
                    Text(RouteText.clock(window.upperBound, locale: locale))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .padding(.horizontal, 12)
                .accessibilityHidden(true)
            }
            ForEach(alternatives) { route in
                TransitConnectionRow(route: route, comparisonWindow: window, isSelected: route.id == selected.id) {
                    NovaHaptics.selection()
                    flow.selectAlternative(route.id)
                }
                if route.id == selected.id {
                    startButton
                    DisclosureGroup("Journey timeline") {
                        TransitJourneyTimeline(legs: route.transitLegs)
                    }
                    .padding(12)
                    .novaGlassCard(radius: 16)
                }
            }
            Text(routeProviders(selected))
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("routeActualProvider")
            TransitAttributionLinks().font(.footnote)
        }
    }

    private var startButton: some View {
        let isCalculating: Bool = {
            if case .loading = session.state { return true }
            return false
        }()
        return Button(action: startNavigation) {
            HStack(spacing: 8) {
                if isCalculating {
                    ProgressView().tint(.white)
                    Text("Calculating route…")
                } else {
                    Image(systemName: "location.north.fill")
                        .font(.subheadline.weight(.bold))
                        .accessibilityHidden(true)
                    Text("Start")
                }
            }
        }
        .buttonStyle(NovaPrimaryActionStyle(capsule: true))
        .disabled(isCalculating || session.selected == nil)
        .accessibilityLabel(LocalizedStringKey(isCalculating ? "Calculating route…" : "Start navigation"))
        .accessibilityIdentifier("startGuidance")
    }

    private func routeCard(_ route: RouteAlternative, selected: RouteAlternative, fastest: TimeInterval) -> some View {
        let isSelected = route.id == selected.id
        let isFastest = route.duration <= fastest + 1
        let reasonIcon: String = {
            if isFastest { return "bolt.fill" }
            if session.draft.mode == .driving && route.tolls == .absent { return "checkmark.shield.fill" }
            return "arrow.triangle.branch"
        }()
        let reasonTint: Color = {
            if isFastest { return NovaPalette.accentViolet }
            if session.draft.mode == .driving && route.tolls == .absent { return NovaPalette.positive }
            return NovaPalette.textSecondary
        }()
        let reasonTitle: LocalizedStringKey = {
            if isFastest { return "Fastest route" }
            if session.draft.mode == .driving && route.tolls == .absent && selected.tolls == .present {
                return "No tolls"
            }
            return "Alternative route"
        }()
        let secondaryDetail: String = {
            if route.legs.count == 1, let roadName = route.legs.first?.option.name, !roadName.isEmpty {
                return roadName
            }
            let delta = route.duration - fastest
            if delta >= 60 {
                return "+\(RouteText.duration(delta, locale: locale)) · \(routeProviders(route))"
            }
            if session.draft.mode == .driving && route.tolls == .present {
                return "\(String(localized: "Tolls")) · \(routeProviders(route))"
            }
            return routeProviders(route)
        }()

        return Button {
            NovaHaptics.selection()
            withAnimation(.snappy(duration: 0.24)) {
                flow.selectAlternative(route.id)
            }
        } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 10) {
                    // Left: mode badge + duration & distance
                    HStack(spacing: 9) {
                        Image(systemName: session.draft.mode.symbol)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(isSelected ? NovaPalette.accent : NovaPalette.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(
                                isSelected ? NovaPalette.accent.opacity(0.14) : NovaPalette.inset,
                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                            )
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 1) {
                            Text(RouteText.duration(route.duration, locale: locale))
                                .font(.headline.weight(.bold).monospacedDigit())
                                .foregroundStyle(isSelected ? NovaPalette.accent : NovaPalette.textPrimary)
                                .lineLimit(1)
                            Text(units.navigationDistance(meters: route.distance, locale: locale))
                                .font(.caption.weight(.medium).monospacedDigit())
                                .foregroundStyle(NovaPalette.textSecondary)
                                .lineLimit(1)
                        }
                    }
                    .frame(minWidth: 104, alignment: .leading)

                    Rectangle()
                        .fill(NovaPalette.cardBorder)
                        .frame(width: 1, height: 32)
                        .accessibilityHidden(true)

                    // Center: reason icon + verified title & subtitle
                    HStack(spacing: 7) {
                        Image(systemName: reasonIcon)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(reasonTint)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 1) {
                            Text(reasonTitle)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(NovaPalette.textPrimary)
                                .lineLimit(1)
                            Text(secondaryDetail)
                                .font(.caption)
                                .foregroundStyle(NovaPalette.textSecondary)
                                .lineLimit(1)
                                .accessibilityIdentifier("routeActualProvider")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    // Right: selection checkmark or empty circle
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isSelected ? NovaPalette.accent : NovaPalette.textSecondary.opacity(0.45))
                        .accessibilityHidden(true)
                }

                if session.draft.mode == .driving, route.tolls == .present {
                    let countries = GlobalRegionEngine.traversedCountries(
                        along: route.legs.flatMap(\.option.geometry)
                    ).filter { RoadFeeCatalog.hasVerifiedRequirement(for: $0) }
                    if !countries.isEmpty {
                        Text(String(format: String(localized: "Toll route. Check official vignette and toll rules for %@."),
                                    countries.joined(separator: ", ")))
                            .font(.caption2)
                            .foregroundStyle(NovaPalette.textSecondary)
                            .padding(.top, 2)
                            .accessibilityIdentifier("routeTollFeeHint")
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 58, alignment: .leading)
            .novaGlassCard(radius: 18, highlighted: isSelected)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("routeAlternative")
    }

    private func routeProviders(_ route: RouteAlternative) -> String {
        let metadata = route.legs.map(\.option.providerMetadata)
        var seen = Set<String>()
        let names = metadata.map { provider in
            let actual = provider.provider.shortName
            guard let preferred = provider.fallbackFrom else { return actual }
            return String(localized: "\(actual) (fallback for \(preferred.shortName))")
        }.filter { seen.insert($0).inserted }
        return names.formatted(.list(type: .and).locale(locale))
    }

    private func metaBadge(_ title: LocalizedStringKey, icon: String, tint: Color) -> some View {
        HStack(spacing: 3) {
            Image(systemName: icon).font(.caption2.weight(.bold))
            Text(title).font(.caption2.weight(.semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(tint.opacity(0.12), in: Capsule())
    }

    private func previewPill(_ title: LocalizedStringKey, icon: String, id: String,
                             action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: icon)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NovaPalette.accent)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: NovaLayout.tap)
            .padding(.horizontal, 8)
            .novaGlassCard(radius: 14)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    @ViewBuilder
    private func warnings(_ route: RouteAlternative) -> some View {
        let omitted = Set(route.legs.flatMap(\.option.providerMetadata.unhonoredPreferences))
        let labels = [
            ("highways", String(localized: "Avoid highways")),
            ("tolls", String(localized: "Avoid tolls")),
            ("ferries", String(localized: "Avoid ferries"))
        ].filter { omitted.contains($0.0) }.map { $0.1 }
        if !labels.isEmpty {
            let list = labels.formatted(.list(type: .and).locale(locale))
            NovaNotice(
                title: "Some route sections could not apply these preferences: \(list)",
                icon: "exclamationmark.triangle.fill",
                tone: .warning
            )
            .accessibilityIdentifier("routeFallbackPreferenceWarning")
        }
        if session.draft.preferences.avoidHighways && route.highways == .present {
            NovaNotice(title: "This route still uses highways.", icon: "exclamationmark.triangle", tone: .warning)
        }
        if session.draft.preferences.avoidTolls && route.tolls == .present {
            NovaNotice(title: "This route still has tolls.", icon: "exclamationmark.triangle", tone: .warning)
        }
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
        .padding(.top, 6)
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
                HStack {
                    Label("Find along route", systemImage: "magnifyingglass")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.secondary)
                }
                .frame(minHeight: 36)
            }

            if flow.along.status == .loading { ProgressView("Searching along the route") }
            if flow.along.status == .unavailable { Text("Search along the route is unavailable.").font(.footnote) }
            if flow.along.status == .partial { Text("Some search areas were unavailable.").font(.footnote) }
            if flow.along.status != .idle && flow.along.status != .loading {
                Text("Search covers sampled areas. Distance is measured from the route line.")
                    .font(.footnote).foregroundStyle(.secondary)
                if flow.along.results.isEmpty && flow.along.status == .found {
                    Text("No matching places in the sampled areas.").font(.footnote)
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
                if let itinerary = RouteItinerary(draft: session.draft) {
                    shareRecord = RouteRecord(id: UUID(), itinerary: itinerary,
                                              name: flow.suggestedItineraryName,
                                              createdAt: Date(), lastUsedAt: Date())
                }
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

            if session.draft.mode == .driving,
               let handoff = WazeHandoff.destination(for: session.resolvedWaypoints),
               let wazeURL = WazeHandoff.navigationURL(for: handoff.point) {
                Button("Open in Waze", systemImage: "car.fill") { openURL(wazeURL) }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("routePreviewOpenInWaze")
                if handoff.hasIntermediateStops {
                    Text("Sends only the final destination to Waze. Waze calculates its own route.")
                        .font(.footnote).foregroundStyle(.secondary)
                } else {
                    Text("Waze calculates its own route to this destination.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.top, 6)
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
    let cachedTopology: RoadGraph?
    let focus: (RouteManeuver) -> Void
    @Environment(\.locale) private var locale
    @State private var geometry: RouteGeometryIndex?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(route.legs) { leg in
                Text(RouteText.legTitle(leg.index, in: waypoints))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.secondary)
                    .accessibilityAddTraits(.isHeader)
                ForEach(leg.option.notices, id: \.self) { notice in
                    Label(notice, systemImage: "exclamationmark.triangle").font(.footnote)
                }
                if !leg.option.steps.contains(where: \.hasInstruction) {
                    Text("Apple Maps provided no maneuvers for this section.").font(.footnote)
                }
                VStack(spacing: 0) {
                    let visibleSteps = leg.option.steps.filter(\.hasInstruction)
                    let resolved = geometry?.legs.first(where: { $0.route.id == leg.id })?.maneuvers ?? []
                    ForEach(visibleSteps) { step in
                        let candidate = resolved.first { $0.id == step.id } ?? fallbackManeuver(step, in: leg)
                        let maneuver = candidate.map { geometry?.resolvedRoundabout($0, topology: cachedTopology) ?? $0 }
                        if step.geometry.isEmpty {
                            stepLabel(step, maneuver: maneuver)
                        } else {
                            Button { focus(step) } label: { stepLabel(step, maneuver: maneuver) }
                                .buttonStyle(.plain)
                        }
                        if step.id != visibleSteps.last?.id {
                            Divider().padding(.leading, 50)
                        }
                    }
                }
                .padding(.horizontal, 10)
                .novaGlassCard(radius: 18)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .task(id: route.id) { geometry = RouteGeometryIndex(route) }
    }

    private func fallbackManeuver(_ step: RouteManeuver, in leg: RouteLeg) -> NavigationManeuver? {
        guard let point = step.maneuverPoint ?? step.geometry.first ?? leg.option.geometry.first else { return nil }
        return ManeuverResolver.resolve(
            step, routeID: route.id, legIndex: leg.index,
            stepIndex: leg.option.steps.firstIndex(where: { $0.id == step.id }) ?? 0,
            location: point, offset: 0, shape: .init(angle: nil, circle: false),
            endsLeg: leg.option.steps.last?.id == step.id, finalLeg: route.legs.last?.id == leg.id
        )
    }

    private func stepLabel(_ step: RouteManeuver, maneuver: NavigationManeuver?) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if let details = maneuver?.roundabout {
                    RoundaboutIconView(details: details, foregroundColor: NovaPalette.accent, size: 30)
                } else {
                    Image(systemName: maneuver?.kind.symbol ?? "arrow.turn.up.right")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(NovaPalette.accent)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: 32, height: 32)
            .background(NovaPalette.accent.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 3) {
                Text(maneuver?.presentationInstruction ?? step.presentationInstruction).font(.subheadline.weight(.semibold))
                Text(units.navigationDistance(meters: step.distance, locale: locale))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                if let notice = step.notice, !notice.isEmpty {
                    Text(notice).font(.caption).foregroundStyle(.secondary)
                }
                if let lanes = step.lanes {
                    LaneGuidanceStripView(guidance: lanes, onDarkBackground: false, compact: true)
                        .padding(.top, 2)
                }
                if let sign = step.signpost, sign.hasDisplayableContent {
                    HStack(spacing: 6) {
                        if let exit = sign.displayExitNumber {
                            Text("Exit \(exit)")
                                .font(.caption2.weight(.black))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(NovaPalette.roadShieldYellow, in: RoundedRectangle(cornerRadius: 4))
                        }
                        if let interchange = sign.primaryInterchangeName {
                            Text(interchange).lineLimit(1)
                        }
                        if let destination = sign.towardNames.first(where: { !$0.isEmpty }) {
                            Text(destination).lineLimit(1)
                        }
                        if let reference = sign.roadReferences.first {
                            RoadShieldBadge(display: reference.display, kind: reference.kind)
                        } else if let reference = sign.roadNumbers.first {
                            RoadShieldBadge(display: reference, kind: .unknown)
                        }
                    }
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 1)
                }
            }
            Spacer(minLength: 0)
            if !step.geometry.isEmpty {
                Image(systemName: "scope").font(.caption).foregroundStyle(.tertiary).accessibilityHidden(true)
            }
        }
        .padding(.vertical, 10)
        .frame(minHeight: 48)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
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
