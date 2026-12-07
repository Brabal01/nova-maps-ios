import SwiftUI
import UIKit

enum TransitMarkerStyle {
    static func tint(for mode: TransitVehicleKind) -> UIColor {
        TransitModePalette.color(for: mode)
    }
}

struct TransitLayerStatusPill: View {
    let store: TransitLayerStore

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(store.statusTitle, systemImage: "tram.fill")
                .font(.caption2.weight(.semibold))
            Text("Transitous")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .novaGlassPill()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("transitLayerStatus")
    }
}

@MainActor
struct TransitFavoritesView: View {
    let favorites: FavoriteTransitStopStore

    var body: some View {
        List {
            if favorites.stops.isEmpty {
                ContentUnavailableView("No favorite stops",
                                       systemImage: "star",
                                       description: Text("Open a transit stop and tap the star to save it here."))
            } else {
                ForEach(favorites.stops) { stop in
                    HStack(spacing: 10) {
                        Image(systemName: stop.primaryMode.symbol)
                            .foregroundStyle(Color(uiColor: TransitMarkerStyle.tint(for: stop.primaryMode)))
                        VStack(alignment: .leading, spacing: 2) {
                            Text(stop.name)
                                .font(.subheadline.weight(.semibold))
                            Text(stop.modeSummary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button {
                            favorites.toggle(stop)
                        } label: {
                            Image(systemName: "star.fill")
                                .foregroundStyle(NovaPalette.accent)
                                .novaHitTarget()
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove favorite stop")
                    }
                }
            }
        }
        .navigationTitle("Favorite transit stops")
        .task { favorites.reload() }
    }
}

@MainActor
struct TransitStopDetailView: View {
    let stop: TransitStopSummary
    let service: TransitousService
    let favorites: FavoriteTransitStopStore
    var onDirections: ((TransitStopSummary) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase
    @State private var board: TransitBoard?
    @State private var phase: Phase = .loading
    @State private var loading = false
    @State private var departureMode: TransitVehicleKind?

    private var language: String { locale.language.languageCode?.identifier ?? "en" }

    private enum Phase: Equatable {
        case loading, available, empty, failed
    }

    var body: some View {
        List {
            Section {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color(uiColor: TransitMarkerStyle.tint(for: stop.primaryMode)).gradient)
                        Image(systemName: stop.primaryMode.symbol)
                            .font(.title3.weight(.bold))
                            .foregroundStyle(.white)
                    }
                    .frame(width: 46, height: 46)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(stop.name)
                            .font(.headline)
                        Text(stop.modeSummary)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Button {
                        favorites.toggle(stop)
                    } label: {
                        Image(systemName: favorites.contains(stop.id) ? "star.fill" : "star")
                            .font(.title3)
                            .foregroundStyle(favorites.contains(stop.id) ? NovaPalette.accent : Color.secondary)
                            .novaHitTarget()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(favorites.contains(stop.id) ? "Remove favorite stop" : "Save favorite stop")
                    .accessibilityIdentifier("favoriteTransitStop")
                }
                NavigationLink {
                    TransitLinesView(stop: stop, departures: board?.departures ?? [],
                                     service: service, language: language)
                } label: {
                    Label("Show lines", systemImage: "list.bullet")
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("transitStopShowLines")
            }

            if let board, !board.departures.isEmpty {
                let modes = Array(Set(board.departures.map(\.mode))).sorted { $0.rawValue < $1.rawValue }
                let visible = board.departures.filter { departureMode == nil || $0.mode == departureMode }
                Section {
                    if modes.count > 1 || departureMode != nil {
                        Menu {
                            Button {
                                departureMode = nil
                            } label: {
                                Label("All transport modes", systemImage: departureMode == nil ? "checkmark" : "line.3.horizontal.decrease")
                            }
                            ForEach(modes, id: \.self) { mode in
                                Button {
                                    departureMode = mode
                                } label: {
                                    Label(mode.title, systemImage: departureMode == mode ? "checkmark" : mode.symbol)
                                }
                            }
                        } label: {
                            if let departureMode {
                                TransitModeBadge(mode: departureMode)
                            } else {
                                Label("All transport modes", systemImage: "line.3.horizontal.decrease")
                            }
                        }
                        .accessibilityIdentifier("transitDepartureModeFilter")
                    }
                    if visible.isEmpty {
                        Text("No departures for this mode").foregroundStyle(.secondary)
                    }
                    ForEach(visible) { departure in
                        TransitDepartureLink(departure: departure, service: service, language: language)
                    }
                } header: {
                    HStack {
                        Text("Departures")
                        Spacer()
                        Text(board.fetchedAt.formatted(date: .omitted, time: .shortened))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                } footer: {
                    if phase == .failed {
                        Text("Refresh failed. Showing the last fetched departures.")
                            .foregroundStyle(NovaPalette.warning)
                    }
                }
            } else if phase == .loading {
                Section {
                    HStack(spacing: 10) {
                        ProgressView()
                        Text("Loading departures")
                            .foregroundStyle(.secondary)
                    }
                }
            } else if phase == .empty {
                Section {
                    ContentUnavailableView("No upcoming departures",
                                           systemImage: "tram",
                                           description: Text("The provider returned no scheduled departures for this stop."))
                }
            } else if phase == .failed {
                Section {
                    ContentUnavailableView("Departures unavailable",
                                           systemImage: "wifi.exclamationmark",
                                           description: Text("The transit provider is temporarily unavailable."))
                    Button("Try again") { Task { await load() } }
                }
            }

            Section {
                NavigationLink {
                    TransitLinesView(stop: stop, departures: board?.departures ?? [],
                                     service: service, language: language)
                } label: {
                    Label("Lines serving this stop", systemImage: "list.bullet")
                        .frame(minHeight: 44)
                }
                .accessibilityIdentifier("transitStopLines")
            }

            if let onDirections {
                Section {
                    Button {
                        onDirections(stop)
                    } label: {
                        Label("Directions to this stop", systemImage: "arrow.triangle.turn.up.right.diamond.fill")
                    }
                    .accessibilityIdentifier("transitDirectionsToStop")
                }
            }

            Section("Provider") {
                TransitAttributionLinks()
            }
        }
        .navigationTitle(stop.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task(id: "\(stop.id)|\(language)|\(scenePhase == .active)") {
            guard scenePhase == .active else { return }
            await load()
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(phase == .failed ? 120 : 60)) } catch { return }
                await load()
            }
        }
        .refreshable { await load() }
        .accessibilityIdentifier("transitStopDetail")
    }

    private func load() async {
        guard !loading, !Task.isCancelled else { return }
        loading = true
        defer { loading = false }
        if board == nil { phase = .loading }
        do {
            let result = try await service.departures(stopID: stop.id, limit: 12, language: language)
            try Task.checkCancellation()
            board = result
            phase = result.departures.isEmpty ? .empty : .available
        } catch is CancellationError {
            return
        } catch {
            phase = .failed
        }
    }
}

struct TransitDepartureLink: View {
    let departure: TransitDeparture
    let service: TransitousService
    let language: String

    var body: some View {
        if departure.tripID != nil {
            NavigationLink {
                TransitTripDetailsView(departure: departure, service: service, language: language)
            } label: {
                TransitDepartureRow(departure: departure)
            }
            .accessibilityIdentifier("transitDepartureTrip")
        } else {
            TransitDepartureRow(departure: departure)
        }
    }
}

private struct TransitDepartureRow: View {
    let departure: TransitDeparture
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        return layout {
            VStack(alignment: .leading, spacing: 3) {
                TransitModeBadge(mode: departure.mode, line: departure.line, lineHex: departure.colorHex)
                Text(departure.headsign ?? departure.line)
                    .font(.subheadline.weight(.semibold))
                if let platform = departure.platform, !platform.isEmpty {
                    Text("Platform \(platform)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if departure.cancelled {
                    Label("Cancelled", systemImage: "xmark.octagon.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                }
            }

            if !dynamicTypeSize.isAccessibilitySize { Spacer(minLength: 8) }

            VStack(alignment: dynamicTypeSize.isAccessibilitySize ? .leading : .trailing, spacing: 3) {
                Text(time(departure.expected))
                    .font(.headline.monospacedDigit())
                if departure.isRealTime {
                    Text(departure.timestampReason == .observed ? "Observed time" : "Updated time")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(NovaPalette.accent)
                    Text("Scheduled \(time(departure.scheduled))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Scheduled")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                if departure.isDelayed && !departure.cancelled {
                    Text(delayText)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.orange)
                }
            }
        }
        .frame(minHeight: 44)
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
    }

    private func time(_ date: Date) -> String {
        var format = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        format.timeZone = departure.timeZone ?? timeZone
        return date.formatted(format)
    }

    private var delayText: String {
        let minutes = Int((departure.delay / 60).rounded())
        return minutes >= 0 ? "+\(minutes) min" : "\(minutes) min"
    }
}
