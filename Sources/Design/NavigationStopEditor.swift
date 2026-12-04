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
    @State private var editingStop: RouteWaypoint?
    @State private var scope: NavigationSearchScope = .nearby
    @State private var lastCategory: PlaceCategory?
    @State private var insertionEstimate: TimeInterval?
    @State private var isFindingBest = false
    @State private var confirmParking: ParkingSuggestion?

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
                    NovaNotice(title: "Stop to change waypoints.", icon: "hand.raised.fill",
                               tone: .warning)
                }
            }
            .padding(NovaLayout.gutter)
        }
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Stops & itinerary")
        .onAppear {
            if scope == .nearby, session.supportsAheadSearch { scope = .ahead }
        }
        .onChange(of: scope) { _, _ in
            guard let lastCategory else { return }
            session.corridorSearch(lastCategory, scope: scope)
        }
        .onDisappear {
            lookup?.cancel()
            session.search.clear()
            session.along.reset()
            session.cancelRemainingOptimization()
        }
        .sheet(item: $editingStop) { stop in
            NavigationStopDetailsView(session: session, waypoint: stop)
        }
        .confirmationDialog("Drive to this parking?",
                            isPresented: Binding(
                                get: { confirmParking != nil },
                                set: { if !$0 { confirmParking = nil } }
                            ),
                            presenting: confirmParking) { parking in
            Button("Drive to parking") {
                session.chooseParking(parking, finishThere: true)
                confirmParking = nil
                dismiss()
            }
            Button("Cancel", role: .cancel) { confirmParking = nil }
        } message: { parking in
            Text("The original destination stays saved for walking navigation after you park. \(parking.title)")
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

                HStack(spacing: 8) {
                    if let insertionEstimate {
                        Label("About +\(RouteText.duration(insertionEstimate, locale: locale))",
                              systemImage: "clock.badge.plus")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    } else {
                        Label("Added time unavailable", systemImage: "clock")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                    Button {
                        findBestInsertion(waypoint)
                    } label: {
                        if isFindingBest {
                            ProgressView().controlSize(.mini)
                        } else {
                            Label("Best position", systemImage: "arrow.triangle.branch")
                        }
                    }
                    .font(.caption.weight(.bold))
                    .buttonStyle(.bordered)
                    .disabled(isFindingBest)
                }

                Button {
                    NovaHaptics.impact(.medium)
                    session.addStop(waypoint, before: insertion)
                    dismiss()
                } label: {
                    Text("Confirm and recalculate")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(NovaPalette.accentGradient,
                                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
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
        .task(id: "\(waypoint.id)-\(insertion)") {
            insertionEstimate = nil
            let estimate = await session.estimateInsertionDelay(for: waypoint, before: insertion)
            guard !Task.isCancelled else { return }
            insertionEstimate = estimate
        }
    }

    private var remainingSection: some View {
        let completed = session.completedTargets
        let skipped = session.skippedTargets
        let remaining = session.remainingTargets
        let schedule = session.remainingSchedule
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
                    let stopSchedule = schedule?.stops.first { $0.waypointID == stop.id }
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: index == remaining.count - 1
                              ? "flag.checkered" : "\(index + 1).circle.fill")
                            .foregroundStyle(index == remaining.count - 1
                                             ? NovaPalette.critical : .orange)
                            .frame(width: 24)
                            .padding(.top, 2)
                        VStack(alignment: .leading, spacing: 3) {
                            Text(stop.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            HStack(spacing: 8) {
                                if let stopSchedule {
                                    Text(RouteText.clock(stopSchedule.arrival, locale: locale))
                                }
                                if stop.plannedVisit > 0 {
                                    Text("Visit \(RouteText.duration(stop.plannedVisit, locale: locale))")
                                }
                                if let waiting = stopSchedule?.waiting, waiting >= 60 {
                                    Text("Wait \(RouteText.duration(waiting, locale: locale))")
                                }
                            }
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            if let conflict = stopSchedule?.conflicts.first {
                                Label(conflictText(conflict), systemImage: conflict.isHard
                                      ? "exclamationmark.octagon.fill" : "exclamationmark.triangle.fill")
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(conflict.isHard ? NovaPalette.critical : .orange)
                                    .lineLimit(2)
                            }
                        }
                        Spacer(minLength: 4)
                        if session.canModify {
                            Menu {
                                Button("Edit visit & schedule", systemImage: "slider.horizontal.3") {
                                    editingStop = stop
                                }
                                if index < remaining.count - 1 {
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
                                    Button("Remove stop", systemImage: "trash", role: .destructive) {
                                        session.removeRemainingStop(stop.id)
                                    }
                                }
                            } label: {
                                Image(systemName: "ellipsis.circle")
                                    .foregroundStyle(.secondary)
                                    .frame(width: 36, height: 44)
                            }
                        }
                    }
                    .padding(.horizontal, 14)
                    .frame(minHeight: 52)
                    if stop.id != remaining.last?.id { Divider().padding(.leading, 44) }
                }
            }
            .novaGlassCard(radius: 18)

            if let schedule {
                HStack(spacing: 12) {
                    Label("Final arrival", systemImage: "flag.checkered")
                    Text(RouteText.clock(schedule.finalArrival, locale: locale))
                        .fontWeight(.bold)
                    if schedule.totalWaiting >= 60 {
                        Text("Waiting \(RouteText.duration(schedule.totalWaiting, locale: locale))")
                            .foregroundStyle(.secondary)
                    }
                }
                .font(.caption.weight(.semibold))
                .padding(.horizontal, 4)
            }

            if !session.canModify {
                Text("Stop or pause to reorder, skip or replace remaining stops.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            remainingOptimizationSection
        }
    }

    @ViewBuilder
    private var remainingOptimizationSection: some View {
        switch session.remainingOptimization {
        case .idle:
            if session.canOptimizeRemaining {
                Button {
                    session.previewRemainingOptimization()
                } label: {
                    Label("Optimize remaining stops", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline.weight(.bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
            }
        case .loading:
            HStack(spacing: 8) {
                ProgressView()
                Text("Comparing directed travel times").font(.subheadline)
                Spacer(minLength: 4)
                Button("Cancel", action: session.cancelRemainingOptimization)
                    .font(.caption.weight(.bold))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .novaGlassCard(radius: 16)
        case .consentRequired:
            VStack(alignment: .leading, spacing: 8) {
                Text("Remaining-trip optimization on an Apple route needs explicit permission to use a Valhalla travel-time matrix. Only waypoint coordinates are sent; Apple route geometry is never transmitted.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 8) {
                    Button("Allow for optimization") {
                        session.allowCrossProviderRemainingOptimization()
                    }
                    .buttonStyle(.borderedProminent)
                    Button("Not now", action: session.cancelRemainingOptimization)
                        .buttonStyle(.bordered)
                }
                .font(.caption.weight(.bold))
            }
            .padding(12)
            .novaGlassCard(radius: 16)
        case let .preview(preview):
            VStack(alignment: .leading, spacing: 8) {
                Label("Remaining-trip comparison", systemImage: "arrow.triangle.2.circlepath")
                    .font(.subheadline.weight(.bold))
                HStack(spacing: 14) {
                    Text("Now \(RouteText.duration(preview.originalDuration, locale: locale))")
                    Text("Optimized \(RouteText.duration(preview.optimizedDuration, locale: locale))")
                    Text("Save \(RouteText.duration(preview.estimatedSavings, locale: locale))")
                        .foregroundStyle(NovaPalette.positive)
                }
                .font(.caption.weight(.semibold))
                if let finalArrival = preview.finalArrival {
                    Text("Final arrival \(RouteText.clock(finalArrival, locale: locale))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text("\(preview.method.title) · \(preview.matrixProvider.title). Matrix savings are estimates, not a guaranteed Apple route result.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                ForEach(preview.titles.indices, id: \.self) { index in
                    Text("\(index + 1). \(preview.titles[index])")
                        .font(.caption.weight(.medium))
                }
                HStack(spacing: 8) {
                    Button("Apply order") { session.applyRemainingOptimization(); dismiss() }
                        .buttonStyle(.borderedProminent)
                    Button("Cancel", action: session.cancelRemainingOptimization)
                        .buttonStyle(.bordered)
                }
                .font(.caption.weight(.bold))
            }
            .padding(12)
            .novaGlassCard(radius: 16, highlighted: true)
        case .noImprovement:
            VStack(alignment: .leading, spacing: 6) {
                Text("No meaningful remaining-trip saving was found. The current order is unchanged.")
                    .font(.caption)
                Button("Dismiss", action: session.cancelRemainingOptimization)
                    .font(.caption.weight(.bold))
            }
            .padding(12)
            .novaGlassCard(radius: 16)
        case let .failed(error):
            VStack(alignment: .leading, spacing: 6) {
                Text(optimizationErrorText(error))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Dismiss", action: session.cancelRemainingOptimization)
                    .font(.caption.weight(.bold))
            }
            .padding(12)
            .novaGlassCard(radius: 16)
        }
    }

    private var alongSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Find along route")
            Picker("Search area", selection: $scope) {
                ForEach(NavigationSearchScope.allCases) { value in
                    Text(value.title).tag(value)
                }
            }
            .pickerStyle(.menu)
            if scope == .ahead && !session.supportsAheadSearch {
                Text("Ahead-along-route search is unavailable for Apple routes. Nearby, next-stop and destination searches remain available.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach([PlaceCategory.fuel, .charging, .restaurants, .cafes,
                             .supermarkets, .parking, .pharmacies, .hotels]) { category in
                        let tint = Color(uiColor: category.markerTint)
                        Button {
                            NovaHaptics.selection()
                            lastCategory = category
                            session.corridorSearch(category, scope: scope)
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
                            .frame(minHeight: 42)
                            .novaGlassCard(radius: 14)
                        }
                        .buttonStyle(NovaPressButtonStyle())
                    }
                }
            }
            if session.along.status == .loading {
                HStack(spacing: 8) { ProgressView(); Text("Searching places").font(.subheadline) }
            }
            if session.along.status == .partial {
                Text("Some search areas were unavailable.").font(.footnote).foregroundStyle(.secondary)
            }
            if session.along.status == .unavailable {
                Text("Search is unavailable for this area.").font(.footnote).foregroundStyle(.secondary)
            }
            if session.along.status == .found && session.along.results.isEmpty {
                Text("No matching places.").font(.footnote).foregroundStyle(.secondary)
            }
            if !session.along.results.isEmpty {
                VStack(spacing: 0) {
                    ForEach(session.along.results) { result in
                        Button {
                            pick(RouteWaypoint(place: result.place), at: result.proximity.legIndex)
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(result.place.title)
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.primary)
                                    if let detail = result.place.subtitle, !detail.isEmpty {
                                        Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                                    }
                                    if scope != .ahead {
                                        Text("Nearby result; detour is verified after selection.")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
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
                        if result.id != session.along.results.last?.id {
                            Divider().padding(.leading, 14)
                        }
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
                ForEach(session.parkingResults) { parking in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Text(parking.title).font(.subheadline.weight(.bold))
                            Spacer(minLength: 6)
                            Text(parking.source == .photonOSM
                                 ? LocalizedStringKey("OpenStreetMap")
                                 : LocalizedStringKey("Apple Maps"))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        Label("About \(Measurement(value: parking.walkingDistance, unit: UnitLength.meters).formatted(.measurement(width: .abbreviated))) from destination",
                              systemImage: "figure.walk")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        ForEach(parkingDetailRows(parking).indices, id: \.self) { index in
                            let row = parkingDetailRows(parking)[index]
                            HStack(spacing: 6) {
                                Text(row.0).foregroundStyle(.secondary)
                                Text(row.1)
                            }
                            .font(.caption2)
                        }
                        if let status = parkingOpeningStatus(parking.details) {
                            Label(status, systemImage: "clock")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                        if !parking.hasVerifiedDetails {
                            Text("Fees, height, access and hours are not verified for this place.")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        HStack(spacing: 8) {
                            Button("Drive to this parking") {
                                confirmParking = parking
                            }
                            .buttonStyle(.borderedProminent)
                            Button("Add as stop") {
                                pick(RouteWaypoint(place: parking.place),
                                     at: session.remainingTargets.count - 1)
                            }
                            .buttonStyle(.bordered)
                        }
                        .font(.caption.weight(.bold))
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .novaGlassCard(radius: 16)
                }
                Text("Walking distance is approximate until a pedestrian route is calculated. Mapped capacity is not live occupancy.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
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
                            if item.id != session.search.suggestions.last?.id {
                                Divider().padding(.leading, 14)
                            }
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
        return MKCoordinateRegion(center: point.coordinate, latitudinalMeters: 15_000,
                                  longitudinalMeters: 15_000)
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
            let item = await WaypointPlaceService.resolve(.init(reference: reference,
                                                                 customName: pin.name))
            guard !Task.isCancelled else { return }
            if item.point == nil { lookupFailed = true }
            else { pick(item, at: 0) }
        }
    }

    private func findBestInsertion(_ waypoint: RouteWaypoint) {
        isFindingBest = true
        Task {
            let recommendation = await session.bestInsertion(for: waypoint)
            guard !Task.isCancelled else { return }
            if let recommendation {
                insertion = recommendation.index
                insertionEstimate = recommendation.additionalDrivingTime
            }
            isFindingBest = false
        }
    }

    private func parkingDetailRows(_ parking: ParkingSuggestion) -> [(String, String)] {
        var rows: [(String, String)] = []
        if let type = parking.details.parkingTypeTitle { rows.append(("Type", type)) }
        if let fee = parking.details.fee { rows.append(("Fee mapped", fee)) }
        if let charge = parking.details.charge { rows.append(("Charge", charge)) }
        if let height = parking.details.maximumHeight { rows.append(("Max height", height)) }
        if let capacity = parking.details.capacity { rows.append(("Mapped capacity", capacity)) }
        if let access = parking.details.access { rows.append(("Access", access)) }
        return rows
    }

    private func parkingOpeningStatus(_ details: ParkingDetails) -> String? {
        guard let hours = details.openingHours else { return nil }
        switch hours.state {
        case .open24Hours:
            return String(localized: "Open 24 hours")
        case let .open(closesAt):
            guard let closesAt else { return String(localized: "Open now") }
            return String(localized: "Open until \(closesAt)")
        case let .closed(opensAt):
            guard let opensAt else { return String(localized: "Closed now") }
            return String(localized: "Closed; opens \(opensAt)")
        case .unknown:
            return nil
        }
    }

    private func conflictText(_ conflict: ItineraryConflict) -> String {
        let kind: String
        switch conflict.kind {
        case .timeWindow: kind = String(localized: "arrival window")
        case .openingHours: kind = String(localized: "opening hours")
        case .openingHoursUnknown: kind = String(localized: "opening hours unknown")
        case .departureInPast: kind = String(localized: "departure in the past")
        }
        return conflict.isHard
            ? String(localized: "Hard conflict: \(kind)")
            : String(localized: "Warning: \(kind)")
    }

    private func optimizationErrorText(_ error: ItineraryOptimizationError) -> String {
        switch error {
        case .insufficientStops: return String(localized: "At least two intermediate stops are needed.")
        case .invalidMatrix: return String(localized: "The travel-time matrix was invalid.")
        case .missingMatrixEntry: return String(localized: "A required travel-time entry was missing.")
        case .unsupportedMode: return String(localized: "Optimization is unavailable for this travel mode.")
        case .unsupportedPreferences: return String(localized: "The selected route preferences are not supported by the matrix provider.")
        case .unsupportedProvider: return String(localized: "The active provider does not support optimization.")
        case .noFeasibleOrder: return String(localized: "No order satisfies the hard constraints.")
        case .providerUnavailable: return String(localized: "The optimization provider is unavailable.")
        case .throttled: return String(localized: "The optimization provider is busy. Try again later.")
        case .consentRequired: return String(localized: "Cross-provider optimization requires explicit permission.")
        case .tooManyLocations: return String(localized: "The remaining itinerary is too large for the matrix provider.")
        case .missingLocation: return String(localized: "A remaining stop has no reliable location.")
        case .routeValidationFailed: return String(localized: "The optimized route could not be validated. The current route is unchanged.")
        }
    }
}
