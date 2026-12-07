import SwiftUI

struct TransitAttributionLinks: View {
    var body: some View {
        #if DEBUG
        if InterfaceLayerFixtures.enabled {
            Text("TEST FIXTURE")
        } else {
            providerLinks
        }
        #else
        providerLinks
        #endif
    }

    private var providerLinks: some View {
        Group {
            Link("Transitous data sources", destination: TransitousHTTP.sourcesURL)
            Link("© OpenStreetMap contributors", destination: URL(string: "https://www.openstreetmap.org/copyright")!)
        }
    }
}

struct TransitLinesView: View {
    let stop: TransitStopSummary
    let departures: [TransitDeparture]
    let service: TransitousService
    let language: String
    @State private var lines: [TransitLine]?
    @State private var failed = false
    @State private var retry = 0

    var body: some View {
        List {
            if let lines {
                if lines.isEmpty {
                    ContentUnavailableView("No lines listed", systemImage: "tram")
                } else {
                    ForEach(lines) { line in
                        let events = departures.filter { $0.routeID == line.id }
                        NavigationLink {
                            lineDepartures(line, events: events)
                        } label: {
                            Label {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(line.name).font(.headline)
                                    let destinations = Array(Set(events.compactMap(\.headsign))).sorted()
                                    if !destinations.isEmpty {
                                        Text(destinations.formatted(.list(type: .and)))
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    } else if let agency = line.agency {
                                        Text(agency).font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                            } icon: {
                                TransitModeBadge(mode: line.mode)
                            }
                            .frame(minHeight: 44)
                        }
                    }
                }
            } else if failed {
                ContentUnavailableView("Lines unavailable", systemImage: "wifi.exclamationmark")
                Button("Try again") { retry += 1 }
            } else {
                ProgressView("Loading lines")
            }
            Section("Provider") { TransitAttributionLinks() }
        }
        .navigationTitle("Lines serving this stop")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: retry) {
            failed = false
            do {
                let result = try await service.lines(stopID: stop.id, language: language)
                try Task.checkCancellation()
                lines = result
            } catch is CancellationError {
                return
            } catch {
                failed = true
            }
        }
    }

    private func lineDepartures(_ line: TransitLine, events: [TransitDeparture]) -> some View {
        List {
            if events.isEmpty {
                ContentUnavailableView("No departures in this board", systemImage: "clock",
                                       description: Text("The current departure board has no events for this line."))
            } else {
                ForEach(events) { departure in
                    TransitDepartureLink(departure: departure, service: service, language: language)
                }
            }
        }
        .navigationTitle(line.name)
    }
}

struct TransitTripDetailsView: View {
    let departure: TransitDeparture
    let service: TransitousService
    let language: String
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @State private var detail: TransitTripDetails?
    @State private var failed = false
    @State private var loading = false
    @State private var retry = 0

    var body: some View {
        List {
            if departure.cancelled {
                Label("Selected departure cancelled", systemImage: "xmark.octagon.fill")
                    .foregroundStyle(NovaPalette.critical)
            }
            if let detail {
                Section {
                    TransitTripRouteMap(detail: detail, departure: departure, lineColor: lineColor)
                        .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12))
                } header: {
                    Text("Route")
                        .textCase(nil)
                }
                ForEach(Array(detail.segments.enumerated()), id: \.offset) { _, segment in
                    Section {
                        ForEach(Array(segment.calls.enumerated()), id: \.offset) { _, call in
                            let selected = (segment.tripID == nil || segment.tripID == departure.tripID)
                                && call.stopID == departure.stopID
                                && call.scheduledDeparture == departure.scheduled
                            callRow(call, selected: selected)
                        }
                    } header: {
                        VStack(alignment: .leading, spacing: 4) {
                            TransitModeBadge(mode: segment.mode, line: segment.line)
                            if let headsign = segment.headsign { Text(headsign).font(.subheadline) }
                            if let agency = segment.agency { Text(agency) }
                            if segment.interlineWithPrevious {
                                Label("Stay on board", systemImage: "arrow.right")
                            }
                            if segment.cancelled {
                                Label("Cancelled", systemImage: "xmark.octagon.fill")
                                    .foregroundStyle(NovaPalette.critical)
                            }
                        }
                        .textCase(nil)
                    }
                }
                if failed {
                    Text("Refresh failed. Showing the last fetched trip details.")
                        .foregroundStyle(NovaPalette.warning)
                }
                Text("Fetched at \(detail.fetchedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } else if failed {
                ContentUnavailableView("Trip details unavailable", systemImage: "wifi.exclamationmark")
                Button("Try again") { retry += 1 }
            } else {
                ProgressView("Loading trip details")
            }
            Section("Provider") { TransitAttributionLinks() }
        }
        .navigationTitle("Trip details")
        .navigationBarTitleDisplayMode(.inline)
        .task(id: retry) { await load() }
        .refreshable { await load() }
        .accessibilityIdentifier("transitTripDetails")
    }

    private var lineColor: UIColor {
        if let hex = departure.colorHex, let color = RouteOverlayManager.color(fromHex: hex) {
            return color
        }
        return TransitMarkerStyle.tint(for: departure.mode)
    }

    private func load() async {
        guard let id = departure.tripID, !loading else { return }
        loading = true
        defer { loading = false }
        failed = false
        do {
            let result = try await service.trip(id: id, language: language)
            try Task.checkCancellation()
            detail = result
        } catch is CancellationError {
            return
        } catch {
            failed = true
        }
    }

    private func callRow(_ call: TransitTripCall, selected: Bool) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(call.name).font(.headline)
            if selected {
                Label("Selected stop", systemImage: "mappin.circle.fill")
                    .foregroundStyle(NovaPalette.accent)
            }
            if call.cancelled {
                Label("Stop cancelled", systemImage: "xmark.circle")
                    .foregroundStyle(NovaPalette.critical)
            }
            if let platform = call.platform, !platform.isEmpty { Text("Platform \(platform)") }
            if let arrival = call.scheduledArrival {
                timeRow("Arrival", scheduled: arrival, updated: call.updatedArrival,
                        reason: call.arrivalReason, zone: call.timeZone)
            }
            if let departure = call.scheduledDeparture {
                timeRow("Departure", scheduled: departure, updated: call.updatedDeparture,
                        reason: call.departureReason, zone: call.timeZone)
            }
        }
        .font(.subheadline)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }

    private func timeRow(_ title: LocalizedStringKey, scheduled: Date, updated: Date?,
                         reason: TransitTimestampReason?, zone: TimeZone?) -> some View {
        let start = time(scheduled, zone: zone)
        return VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.caption.weight(.semibold))
            Text("Scheduled \(start)").foregroundStyle(.secondary)
            if let updated, let reason {
                let value = time(updated, zone: zone)
                Text(reason == .observed ? "Observed \(value)" : "Predicted \(value)")
                    .foregroundStyle(NovaPalette.accent)
                let delay = Int((updated.timeIntervalSince(scheduled) / 60).rounded())
                if delay > 0 { Text("Delay \(delay) min").foregroundStyle(NovaPalette.warning) }
            }
        }
        .monospacedDigit()
    }

    private func time(_ date: Date, zone: TimeZone?) -> String {
        var format = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        format.timeZone = zone ?? timeZone
        return date.formatted(format)
    }
}
