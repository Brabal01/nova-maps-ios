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
        VStack(alignment: .leading, spacing: 10) {
            if flow.isPickingOnMap {
                Button("Use map center", systemImage: "scope") {
                    if let point = GeoPoint(coordinate: map.region.center) { flow.pick(point) }
                }
                .frame(minHeight: 44)
                if let candidate = flow.candidate, let point = candidate.point {
                    Text(candidate.title).font(.headline)
                    Text(point.displayText(locale: locale)).font(.footnote).foregroundStyle(.secondary)
                    Button("Confirm point", systemImage: "checkmark") { flow.choose(candidate) }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("confirmRoutePoint")
                } else {
                    Text("Touch and hold the map to place a point.").font(.subheadline)
                }
            } else {
                TextField("Search places or coordinates", text: $search.query)
                    .textFieldStyle(.roundedBorder)
                    .focused($focused)
                    .submitLabel(.search)
                    .onChange(of: flow.search.query) { flow.search.queryChanged(region: map.region) }
                    .onSubmit(submit)
                    .accessibilityIdentifier("routeWaypointSearch")

                Button("Choose on map", systemImage: "map") { focused = false; selectOnMap() }
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("chooseRoutePointOnMap")

                Button("Use current location", systemImage: "location") {
                    flow.choose(RoutePlanningSession.currentWaypoint())
                    requestLocation()
                }
                .frame(minHeight: 44)

                results
                if flow.search.query.isEmpty && !favorites.isEmpty {
                    Text("Saved places").font(.headline)
                    ForEach(favorites) { pin in
                        Button {
                            flow.chooseSaved(pin)
                        } label: {
                            Label {
                                if pin.name.isEmpty { Text(pin.role.title) } else { Text(pin.name) }
                            } icon: {
                                Image(systemName: pin.role.symbol)
                            }
                        }
                        .frame(minHeight: 44)
                    }
                }
                if flow.loadingReference { ProgressView("Loading place details") }
                if flow.placeUnavailable { Text("Place details are unavailable").foregroundStyle(.secondary) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var results: some View {
        switch flow.search.state {
        case .idle, .typing, .suggesting:
            ForEach(flow.search.suggestions) { suggestion in
                Button {
                    focused = false
                    flow.search.run(.suggestion(suggestion), region: map.region)
                } label: {
                    resultLabel(suggestion.title, detail: suggestion.subtitle, icon: "magnifyingglass")
                }
                .buttonStyle(.plain)
            }
            if !flow.search.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Button("Search for \(flow.search.query)", systemImage: "magnifyingglass", action: submit)
                    .frame(minHeight: 44)
                    .accessibilityIdentifier("submitRouteWaypoint")
            }
        case .loading:
            ProgressView("Searching Apple Maps")
        case let .results(places):
            ForEach(places) { place in
                Button {
                    let query = flow.search.query.trimmingCharacters(in: .whitespacesAndNewlines)
                    flow.choose(RouteWaypoint(place: place, customName: query.isEmpty ? nil : query))
                } label: {
                    resultLabel(place.title, detail: place.subtitle, icon: "mappin.circle")
                }
                .buttonStyle(.plain)
            }
        case .empty:
            Text("No places found").foregroundStyle(.secondary)
        case .failed:
            Text("Search is temporarily unavailable").foregroundStyle(.secondary)
            Button("Try again", action: submit)
        }
    }

    private func resultLabel(_ title: String, detail: String?, icon: String) -> some View {
        Label {
            VStack(alignment: .leading) {
                Text(title)
                if let detail, !detail.isEmpty { Text(detail).font(.caption).foregroundStyle(.secondary) }
            }
        } icon: {
            Image(systemName: icon)
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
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
