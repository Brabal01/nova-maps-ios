import SwiftUI
import UIKit

enum TransitMarkerStyle {
    static func tint(for mode: TransitVehicleKind) -> UIColor {
        switch mode {
        case .bus: .systemBlue
        case .tram: .systemRed
        case .subway: .systemIndigo
        case .rail: .systemTeal
        case .ferry: .systemCyan
        case .trolleybus: .systemOrange
        case .funicular: .systemPurple
        case .walk, .other: .systemGray
        }
    }
}

struct TransitLayerStatusPill: View {
    let store: TransitLayerStore

    var body: some View {
        Label(store.statusTitle, systemImage: "tram.fill")
            .font(.caption2.weight(.semibold))
            .lineLimit(1)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .novaGlassPill()
            .overlay(alignment: .bottomTrailing) {
                Text("Transitous")
                    .font(.system(size: 8, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .padding(.trailing, 5)
                    .padding(.bottom, 1)
            }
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
    @State private var board: TransitBoard?
    @State private var phase: Phase = .loading
    @State private var lastError: String?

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
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(favorites.contains(stop.id) ? "Remove favorite stop" : "Save favorite stop")
                    .accessibilityIdentifier("favoriteTransitStop")
                }
            }

            if let board, !board.departures.isEmpty {
                Section {
                    ForEach(board.departures) { departure in
                        TransitDepartureRow(departure: departure, now: Date())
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
                    Text("Scheduled and predicted values are shown separately. Missing realtime data is not treated as on-time operation.")
                        .font(.footnote)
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
                                           description: Text(lastError ?? String(localized: "The transit provider is temporarily unavailable.")))
                    Button("Try again") { Task { await load() } }
                }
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
                Text("Transitous / MOTIS. Real-time and scheduled data remain distinct; coverage depends on the source feed. Attribution: transitous.org/sources.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Link("Transitous data sources", destination: URL(string: "https://transitous.org/sources/")!)
                Text("No live vehicle position is shown because the authorised provider does not expose observed vehicle coordinates through the endpoints used by this build.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle(stop.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") { dismiss() }
            }
        }
        .task(id: stop.id) {
            await load()
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(30)) } catch { return }
                await load()
            }
        }
        .refreshable { await load() }
        .accessibilityIdentifier("transitStopDetail")
    }

    private func load() async {
        if board == nil { phase = .loading }
        do {
            let result = try await service.departures(stopID: stop.id, limit: 12,
                                                      language: Locale.current.language.languageCode?.identifier ?? "en")
            board = result
            phase = result.departures.isEmpty ? .empty : .available
            lastError = nil
        } catch is CancellationError {
            return
        } catch {
            phase = .failed
            lastError = String(describing: error)
        }
    }
}

private struct TransitDepartureRow: View {
    let departure: TransitDeparture
    let now: Date

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Text(departure.line)
                .font(.caption.weight(.bold))
                .foregroundStyle(Color(hex: departure.textColorHex) ?? .white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(minWidth: 38, minHeight: 26)
                .padding(.horizontal, 6)
                .background(Color(hex: departure.colorHex) ?? NovaPalette.accent,
                            in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                .accessibilityLabel(Text("Line \(departure.line)"))

            VStack(alignment: .leading, spacing: 3) {
                Text(departure.headsign ?? departure.line)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Image(systemName: departure.mode.symbol)
                    Text(departure.mode.title)
                    if let platform = departure.platform, !platform.isEmpty {
                        Text("· Platform \(platform)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                if departure.cancelled {
                    Label("Cancelled", systemImage: "xmark.octagon.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.red)
                }
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(timeText)
                    .font(.headline.monospacedDigit())
                if departure.isRealTime {
                    Label("Live", systemImage: "dot.radiowaves.left.and.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.green)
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
        .padding(.vertical, 3)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text("\(departure.line) to \(departure.headsign ?? "") at \(timeText), \(departure.isRealTime ? "live" : "scheduled")"))
    }

    private var timeText: String {
        guard departure.expected > now else { return String(localized: "Now") }
        return departure.expected.formatted(date: .omitted, time: .shortened)
    }

    private var delayText: String {
        let minutes = Int((departure.delay / 60).rounded())
        return minutes >= 0 ? "+\(minutes) min" : "\(minutes) min"
    }
}

private extension Color {
    init?(hex: String?) {
        guard let hex else { return nil }
        let cleaned = hex.trimmingCharacters(in: CharacterSet(charactersIn: "# "))
        guard cleaned.count == 6, let value = UInt64(cleaned, radix: 16) else { return nil }
        self.init(red: Double((value >> 16) & 0xFF) / 255,
                  green: Double((value >> 8) & 0xFF) / 255,
                  blue: Double(value & 0xFF) / 255)
    }
}
