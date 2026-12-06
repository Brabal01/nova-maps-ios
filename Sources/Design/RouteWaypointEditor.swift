import MapKit
import SwiftUI

@MainActor
struct RouteWaypointEditor: View {
    let flow: RouteFlow
    let favorites: [SavedPin]
    let map: MapEngine
    let requestLocation: () -> Void
    let selectOnMap: () -> Void
    @FocusState private var focused: Bool
    @Environment(\.locale) private var locale

    var body: some View {
        @Bindable var search = flow.search
        VStack(alignment: .leading, spacing: 12) {
            if flow.isPickingOnMap {
                VStack(alignment: .leading, spacing: 10) {
                    Button {
                        if let point = GeoPoint(coordinate: map.region.center) { flow.pick(point) }
                    } label: {
                        Label("Use map center", systemImage: "scope")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(NovaPalette.accent)
                            .padding(.horizontal, 14)
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .novaGlassCard(radius: 14)
                    }
                    .buttonStyle(.plain)

                    if let candidate = flow.candidate, let point = candidate.point {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(candidate.title).font(.headline.weight(.bold))
                            Text(point.displayText(locale: locale))
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .novaGlassCard(radius: 16)

                        Button {
                            NovaHaptics.impact(.light)
                            flow.choose(candidate)
                        } label: {
                            Label("Confirm point", systemImage: "checkmark")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(NovaPalette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("confirmRoutePoint")
                    } else {
                        Text("Touch and hold the map to place a point.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            } else {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(NovaPalette.accent)
                        .accessibilityHidden(true)
                    TextField("Search places or coordinates", text: Binding(
                        get: { search.query },
                        set: { search.userEditedQuery($0, region: map.region) }
                    ))
                        .font(.body.weight(.medium))
                        .focused($focused)
                        .submitLabel(.search)
                        .onSubmit(submit)
                        .accessibilityIdentifier("routeWaypointSearch")
                    if !search.query.isEmpty {
                        NovaIconButton(title: "Clear search", icon: "xmark.circle.fill", tint: .secondary) {
                            search.clear()
                            focused = true
                        }
                    }
                }
                .padding(.leading, 14)
                .padding(.trailing, search.query.isEmpty ? 12 : 4)
                .frame(minHeight: 46)
                .novaGlassCard(radius: 999)

                HStack(spacing: 10) {
                    Button {
                        NovaHaptics.selection()
                        focused = false
                        selectOnMap()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "map.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background(NovaPalette.accent.gradient, in: Circle())
                            Text("Choose on map")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                        .novaGlassCard(radius: 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("chooseRoutePointOnMap")

                    Button {
                        NovaHaptics.selection()
                        flow.choose(RoutePlanningSession.currentWaypoint())
                        requestLocation()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "location.fill")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 28, height: 28)
                                .background(NovaPalette.startFill.gradient, in: Circle())
                            Text("Current location")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                                .minimumScaleFactor(0.85)
                        }
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
                        .novaGlassCard(radius: 16)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Use current location")
                }

                let query = search.query.trimmingCharacters(in: .whitespacesAndNewlines)
                let localQuery = LocalSearchQuery(query)
                let nearbyFavorites = query.isEmpty ? favorites : Array(favorites.lazy.filter { localQuery.matches($0) }.prefix(4))
                if !nearbyFavorites.isEmpty && (query.isEmpty || focused) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Saved places")
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(.secondary)
                        VStack(spacing: 0) {
                            ForEach(nearbyFavorites) { pin in
                                Button {
                                    focused = false
                                    flow.chooseSaved(pin)
                                } label: {
                                    HStack(spacing: 10) {
                                        Image(systemName: pin.role.symbol)
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(.white)
                                            .frame(width: 28, height: 28)
                                            .background(pinRoleTint(pin.role).gradient, in: Circle())
                                        savedPinTitle(pin)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.primary)
                                        Spacer()
                                    }
                                    .padding(.horizontal, 12)
                                    .frame(minHeight: 46)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                if pin.id != nearbyFavorites.last?.id {
                                    Divider().padding(.leading, 48)
                                }
                            }
                        }
                        .novaGlassCard(radius: 18)
                    }
                }

                results

                if flow.loadingReference {
                    HStack(spacing: 8) {
                        ProgressView()
                        Text("Loading place details").font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                if flow.placeUnavailable {
                    Text("Place details are unavailable").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var results: some View {
        switch flow.search.state {
        case .idle, .typing, .suggesting:
            let hasQuery = !flow.search.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            if !flow.search.suggestions.isEmpty || hasQuery {
                VStack(spacing: 0) {
                    ForEach(flow.search.suggestions) { suggestion in
                        Button {
                            focused = false
                            if case let .photon(record) = suggestion.token {
                                let place = PhotonPlaceSearchProvider.makePlaceResult(from: record)
                                flow.choose(RouteWaypoint(place: place))
                            } else {
                                flow.search.run(.suggestion(suggestion), region: map.region)
                            }
                        } label: {
                            resultLabel(suggestion.title, detail: suggestion.subtitle, icon: "magnifyingglass", tint: .secondary)
                        }
                        .buttonStyle(.plain)
                        Divider().padding(.leading, 48)
                    }
                    if hasQuery {
                        Button(action: submit) {
                            resultLabel(String(localized: "Search for \(flow.search.query)"),
                                        detail: nil, icon: "arrow.turn.down.left", tint: NovaPalette.accent)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("submitRouteWaypoint")
                    }
                }
                .padding(.horizontal, 10)
                .novaGlassCard(radius: 18)
            }
        case .loading:
            HStack(spacing: 10) {
                ProgressView()
                Text("Searching for places…").font(.subheadline).foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .novaGlassCard(radius: 16)
        case let .results(places):
            VStack(spacing: 0) {
                ForEach(places) { place in
                    Button {
                        let query = flow.search.query.trimmingCharacters(in: .whitespacesAndNewlines)
                        flow.choose(RouteWaypoint(place: place, customName: query.isEmpty ? nil : query))
                    } label: {
                        resultLabel(place.title, detail: place.subtitle, icon: "mappin.circle.fill", tint: NovaPalette.accent)
                    }
                    .buttonStyle(.plain)
                    if place.id != places.last?.id {
                        Divider().padding(.leading, 48)
                    }
                }
            }
            .padding(.horizontal, 10)
            .novaGlassCard(radius: 18)
        case .empty:
            Text("No places found").font(.subheadline).foregroundStyle(.secondary)
        case .failed:
            VStack(alignment: .leading, spacing: 8) {
                Text("Search is temporarily unavailable").font(.subheadline).foregroundStyle(.secondary)
                Button("Try again", action: submit).font(.subheadline.weight(.semibold))
            }
        }
    }

    private func resultLabel(_ title: String, detail: String?, icon: String, tint: Color) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 28, height: 28)
                .background(tint.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                if let detail, !detail.isEmpty {
                    Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 46, alignment: .leading)
        .contentShape(Rectangle())
    }

    private func submit() {
        let query = flow.search.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        focused = false
        if let point = GeoPoint.parse(query) {
            flow.choose(.coordinate(point))
        } else {
            flow.search.run(.text(query), region: map.region)
        }
    }
}
