import MapKit
import SwiftUI

@MainActor
struct NavigationStopEditor: View {
    let session: NavigationSession
    let region: MKCoordinateRegion
    let favorites: [SavedPin]
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @State private var selected: RouteWaypoint?
    @State private var insertion = 0
    @State private var lookup: Task<Void, Never>?
    @State private var lookupFailed = false

    var body: some View {
        @Bindable var search = session.search
        List {
            if session.canModify {
                if let selected {
                    insertionSection(selected)
                } else {
                    if !session.parkingResults.isEmpty { parkingSection }
                    alongSection
                    searchSection($search.query)
                    if session.search.query.isEmpty { favoritesSection }
                }
            } else {
                Text("Stop to change waypoints.").foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Add stop")
        .onDisappear {
            lookup?.cancel()
            session.search.clear()
            session.along.reset()
        }
    }

    private func insertionSection(_ waypoint: RouteWaypoint) -> some View {
        Section("Insert stop") {
            Text(waypoint.title).font(.headline)
            Picker("Insert before", selection: $insertion) {
                ForEach(Array(session.remainingTargets.enumerated()), id: \.element.id) { index, point in
                    Text(point.title).tag(index)
                }
            }
            Button("Confirm and recalculate") {
                session.addStop(waypoint, before: insertion)
                dismiss()
            }
            .disabled(session.remainingTargets.count > RouteDraft.maxStops)
            Button("Choose another place") { selected = nil }
        }
    }

    private var alongSection: some View {
        Section("Find along route") {
            Menu("Category", systemImage: "magnifyingglass") {
                ForEach([PlaceCategory.fuel, .restaurants, .parking]) { category in
                    Button { session.corridorSearch(category) } label: {
                        Label(category.title, systemImage: category.symbol)
                    }
                }
            }
            if session.along.status == .loading { ProgressView("Searching along the route") }
            if session.along.status == .partial { Text("Some search areas were unavailable.") }
            if session.along.status == .unavailable { Text("Search along the route is unavailable.") }
            if session.along.status == .found && session.along.results.isEmpty {
                Text("No matching places in the sampled areas.")
            }
            ForEach(session.along.results) { result in
                Button {
                    pick(RouteWaypoint(place: result.place), at: result.proximity.legIndex)
                } label: {
                    VStack(alignment: .leading) {
                        Text(result.place.title)
                        if let detail = result.place.subtitle, !detail.isEmpty {
                            Text(detail).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private var parkingSection: some View {
        Section("Parking near destination") {
            ForEach(session.parkingResults) { place in
                VStack(alignment: .leading, spacing: 5) {
                    Text(place.title).font(.headline)
                    if let destination = session.destination?.point {
                        let distance = Measurement(value: destination.distance(to: place.point), unit: UnitLength.meters)
                        Text("\(distance.formatted(.measurement(width: .abbreviated))) from destination")
                            .font(.caption)
                    }
                    Menu("Parking options") {
                        Button("Drive to this parking") {
                            session.chooseParking(place, finishThere: true)
                            dismiss()
                        }
                        Button("Add as stop") {
                            pick(RouteWaypoint(place: place), at: session.remainingTargets.count - 1)
                        }
                    }
                }
            }
        }
    }

    private func searchSection(_ query: Binding<String>) -> some View {
        Section("Search places or coordinates") {
            TextField("Search places or coordinates", text: query)
                .submitLabel(.search)
                .accessibilityIdentifier("navigationStopSearch")
                .onChange(of: session.search.query) { session.search.queryChanged(region: searchRegion) }
                .onSubmit(submit)
            if !session.search.query.isEmpty {
                Button("Search", systemImage: "magnifyingglass", action: submit)
            }
            switch session.search.state {
            case .idle, .typing, .suggesting:
                ForEach(session.search.suggestions) { item in
                    Button(item.title) { session.search.run(.suggestion(item), region: searchRegion) }
                }
            case .loading: ProgressView("Searching Apple Maps")
            case let .results(places):
                ForEach(places) { place in
                    Button(place.title) { pick(RouteWaypoint(place: place), at: 0) }
                }
            case .empty: Text("No places found").foregroundStyle(.secondary)
            case .failed: Text("Search is temporarily unavailable").foregroundStyle(.secondary)
            }
        }
    }

    private var favoritesSection: some View {
        Section("Saved places") {
            if lookupFailed { Text("Place details are unavailable").foregroundStyle(.secondary) }
            ForEach(favorites) { pin in
                Button { choose(pin) } label: {
                    if pin.name.isEmpty { Text(pin.role.title) } else { Text(pin.name) }
                }
            }
        }
    }

    private var searchRegion: MKCoordinateRegion {
        guard let point = session.frame?.raw else { return region }
        return MKCoordinateRegion(center: point.coordinate, latitudinalMeters: 15_000, longitudinalMeters: 15_000)
    }

    private func pick(_ waypoint: RouteWaypoint, at index: Int) {
        insertion = min(max(0, index), max(0, session.remainingTargets.count - 1))
        selected = waypoint
    }

    private func submit() {
        let query = session.search.query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        if let point = GeoPoint.parse(query) { pick(.coordinate(point), at: 0) }
        else { session.search.run(.text(query), region: searchRegion) }
    }

    private func choose(_ pin: SavedPin) {
        lookup?.cancel()
        lookupFailed = false
        let reference: RouteReference
        switch pin.reference {
        case let .coordinate(point): reference = .coordinate(point)
        case let .apple(id): reference = .applePlace(id)
        }
        lookup = Task {
            let item = await WaypointPlaceService.resolve(.init(reference: reference, customName: pin.name))
            guard !Task.isCancelled else { return }
            if item.point == nil { lookupFailed = true }
            else { pick(item, at: 0) }
        }
    }
}
