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
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if session.guided {
                    remainingSection
                }
                if session.canModify {
                    if let selected {
                        insertionSection(selected)
                    } else {
                        if !session.parkingResults.isEmpty { parkingSection }
                        alongSection
                        searchSection($search.query)
                        if session.search.query.isEmpty && !favorites.isEmpty { favoritesSection }
                    }
                } else {
                    NovaNotice(title: "Stop to change waypoints.", icon: "hand.raised.fill", tone: .warning)
                }
            }
            .padding(NovaLayout.gutter)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Stops & itinerary")
        .onDisappear {
            lookup?.cancel()
            session.search.clear()
            session.along.reset()
        }
    }

    private func insertionSection(_ waypoint: RouteWaypoint) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("Insert stop")
            VStack(alignment: .leading, spacing: 12) {
                Text(waypoint.title).font(.headline.weight(.bold))
                Picker("Insert before", selection: $insertion) {
                    ForEach(Array(session.remainingTargets.enumerated()), id: \.element.id) { index, point in
                        Text(point.title).tag(index)
                    }
                }
                .pickerStyle(.menu)

                Button {
                    NovaHaptics.impact(.medium)
                    session.addStop(waypoint, before: insertion)
                    dismiss()
                } label: {
                    Text("Confirm and recalculate")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(NovaPalette.accentGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(NovaPressButtonStyle())
                .disabled(session.remainingTargets.count > RouteDraft.maxStops)

                Button("Choose another place") { selected = nil }
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.accent)
                    .frame(maxWidth: .infinity, minHeight: 40)
            }
            .padding(14)
            .novaGlassCard(radius: 20)
        }
    }

    private var remainingSection: some View {
        let completed = session.completedTargets
        let skipped = session.skippedTargets
        let remaining = session.remainingTargets
        return VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Remaining itinerary")
            VStack(spacing: 0) {
                ForEach(completed) { stop in
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(NovaPalette.positive)
                        Text(stop.title).font(.subheadline.weight(.medium)).lineLimit(1)
                        Spacer()
                        Text("Completed").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    Divider().padding(.leading, 44)
                }
                ForEach(skipped) { stop in
                    HStack(spacing: 10) {
                        Image(systemName: "forward.end.circle")
                            .foregroundStyle(.secondary)
                        Text(stop.title).font(.subheadline).lineLimit(1)
                        Spacer()
                        Text("Skipped").font(.caption2).foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 44)
                    Divider().padding(.leading, 44)
                }
                ForEach(Array(remaining.enumerated()), id: \.element.id) { index, stop in
                    HStack(spacing: 10) {
                        Image(systemName: index == remaining.count - 1
                              ? "flag.checkered" : "\(index + 1).circle.fill")
                            .foregroundStyle(index == remaining.count - 1
                                             ? NovaPalette.critical : .orange)
                            .frame(width: 24)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stop.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            if stop.plannedVisit > 0 {
                                Text("Planned visit \(RouteText.duration(stop.plannedVisit, locale: locale))")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if session.canModify, index < remaining.count - 1 {
                            Menu {
                                if index > 0 {
                                    Button("Move earlier", systemImage: "arrow.up") {
                                        session.moveRemainingStop(from: index, to: index - 1)
                                    }
                                }
                                if index < remaining.count - 2 {
                                    Button("Move later", systemImage: "arrow.down") {
                                        session.moveRemainingStop(from: index, to: index + 1)
                                    }
                                }
                                Button("Skip stop", systemImage: "forward.end") {
                                    session.skipRemainingStop(stop.id)
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 36, height: 44)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 48)
                    if stop.id != remaining.last?.id { Divider().padding(.leading, 44) }
                }
            }
            .novaGlassCard(radius: 18)

            if !session.canModify {
                Text("Stop or pause to reorder, skip or replace remaining stops.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var alongSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Find along route")
            HStack(spacing: 8) {
                ForEach([PlaceCategory.fuel, .restaurants, .parking]) { category in
                    let tint = Color(uiColor: category.markerTint)
                    Button {
                        NovaHaptics.selection()
                        session.corridorSearch(category)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: category.symbol)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 24, height: 24)
                                .background(tint.gradient, in: Circle())
                            Text(category.title)
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 10)
                        .frame(maxWidth: .infinity, minHeight: 42)
                        .novaGlassCard(radius: 14)
                    }
                    .buttonStyle(NovaPressButtonStyle())
                }
            }
            if session.along.status == .loading {
                HStack(spacing: 8) { ProgressView(); Text("Searching along the route").font(.subheadline) }
            }
            if session.along.status == .partial {
                Text("Some search areas were unavailable.").font(.footnote).foregroundStyle(.secondary)
            }
            if session.along.status == .unavailable {
                Text("Search along the route is unavailable.").font(.footnote).foregroundStyle(.secondary)
            }
            if session.along.status == .found && session.along.results.isEmpty {
                Text("No matching places in the sampled areas.").font(.footnote).foregroundStyle(.secondary)
            }
            if !session.along.results.isEmpty {
                VStack(spacing: 0) {
                    ForEach(session.along.results) { result in
                        Button {
                            pick(RouteWaypoint(place: result.place), at: result.proximity.legIndex)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(result.place.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                    if let detail = result.place.subtitle, !detail.isEmpty {
                                        Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                }
                                Spacer()
                                Image(systemName: "plus.circle.fill").foregroundStyle(NovaPalette.accent)
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 50)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if result.id != session.along.results.last?.id { Divider().padding(.leading, 14) }
                    }
                }
                .novaGlassCard(radius: 18)
            }
        }
    }

    private var parkingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Parking near destination")
            VStack(spacing: 10) {
                ForEach(session.parkingResults) { place in
                    VStack(alignment: .leading, spacing: 8) {
                        Text(place.title).font(.subheadline.weight(.bold))
                        if let destination = session.destination?.point {
                            let distance = Measurement(value: destination.distance(to: place.point), unit: UnitLength.meters)
                            Text("\(distance.formatted(.measurement(width: .abbreviated))) from destination")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        HStack(spacing: 8) {
                            Button("Drive to this parking") {
                                session.chooseParking(place, finishThere: true)
                                dismiss()
                            }
                            .buttonStyle(.borderedProminent)
                            Button("Add as stop") {
                                pick(RouteWaypoint(place: place), at: session.remainingTargets.count - 1)
                            }
                            .buttonStyle(.bordered)
                        }
                        .font(.caption.weight(.bold))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .novaGlassCard(radius: 16)
                }
            }
        }
    }

    private func searchSection(_ query: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Search places or coordinates")
            HStack(spacing: 10) {
                Image(systemName: "magnifyingglass").foregroundStyle(NovaPalette.accent)
                TextField("Search places or coordinates", text: query)
                    .submitLabel(.search)
                    .accessibilityIdentifier("navigationStopSearch")
                    .onChange(of: session.search.query) { session.search.queryChanged(region: searchRegion) }
                    .onSubmit(submit)
                if !session.search.query.isEmpty {
                    Button(action: submit) {
                        Image(systemName: "arrow.turn.down.left").foregroundStyle(NovaPalette.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 14)
            .frame(minHeight: 46)
            .novaGlassCard(radius: 999)

            switch session.search.state {
            case .idle, .typing, .suggesting:
                if !session.search.suggestions.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(session.search.suggestions) { item in
                            Button {
                                session.search.run(.suggestion(item), region: searchRegion)
                            } label: {
                                HStack {
                                    Text(item.title).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                                    Spacer()
                                }
                                .padding(.horizontal, 14).frame(minHeight: 46).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            if item.id != session.search.suggestions.last?.id { Divider().padding(.leading, 14) }
                        }
                    }
                    .novaGlassCard(radius: 18)
                }
            case .loading:
                HStack(spacing: 8) { ProgressView(); Text("Searching Apple Maps").font(.subheadline) }
            case let .results(places):
                VStack(spacing: 0) {
                    ForEach(places) { place in
                        Button { pick(RouteWaypoint(place: place), at: 0) } label: {
                            HStack {
                                Text(place.title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
                                Spacer()
                                Image(systemName: "plus.circle.fill").foregroundStyle(NovaPalette.accent)
                            }
                            .padding(.horizontal, 14).frame(minHeight: 48).contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        if place.id != places.last?.id { Divider().padding(.leading, 14) }
                    }
                }
                .novaGlassCard(radius: 18)
            case .empty: Text("No places found").font(.subheadline).foregroundStyle(.secondary)
            case .failed: Text("Search is temporarily unavailable").font(.subheadline).foregroundStyle(.secondary)
            }
        }
    }

    private var favoritesSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Saved places")
            if lookupFailed { Text("Place details are unavailable").font(.footnote).foregroundStyle(.secondary) }
            VStack(spacing: 0) {
                ForEach(favorites) { pin in
                    Button { choose(pin) } label: {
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
                        .padding(.horizontal, 14).frame(minHeight: 48).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    if pin.id != favorites.last?.id { Divider().padding(.leading, 50) }
                }
            }
            .novaGlassCard(radius: 18)
        }
    }

    private func sectionTitle(_ title: LocalizedStringKey) -> some View {
        Text(title)
            .font(.caption.weight(.bold))
            .foregroundStyle(.secondary)
            .textCase(.uppercase)
            .padding(.horizontal, 4)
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
        case let .openPlace(_, _, point): reference = .coordinate(point)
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
