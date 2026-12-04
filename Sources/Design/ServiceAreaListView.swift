import SwiftUI

/// User-initiated, bounded service-area discovery. Results are cached for 15 minutes, the query is
/// centred on the user's own reliable fix, and no Apple route geometry leaves the device.
@MainActor
struct ServiceAreaListView: View {
    let session: NavigationSession
    let units: DistanceUnits
    let locale: Locale
    @Environment(\.dismiss) private var dismiss
    @State private var areas: [ServiceArea] = []
    @State private var loading = true
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                if !session.settings.road.enabled {
                    Section {
                        ContentUnavailableView("Road intelligence is off",
                                               systemImage: "road.lanes",
                                               description: Text("Enable road intelligence in navigation settings to look up mapped service areas."))
                    }
                } else if loading && areas.isEmpty {
                    Section {
                        HStack(spacing: 10) {
                            ProgressView()
                            Text("Looking for mapped service areas")
                        }
                    }
                } else if let error {
                    Section {
                        ContentUnavailableView("Service areas unavailable",
                                               systemImage: "wifi.exclamationmark",
                                               description: Text(error))
                    }
                } else if areas.isEmpty {
                    Section {
                        ContentUnavailableView("No mapped service areas",
                                               systemImage: "fuelpump.slash",
                                               description: Text("No highway service or rest area is mapped within 30 km ahead. This is not proof that no facility exists."))
                    }
                } else {
                    Section("Ahead") {
                        ForEach(areas) { area in
                            row(area)
                        }
                    }
                }
                Section {
                    Text("Mapped OSM facilities only. Live availability is not verified. © OpenStreetMap contributors")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Service areas")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .refreshable { await load() }
        }
        .task { await load() }
    }

    private func row(_ area: ServiceArea) -> some View {
        Button {
            let index = max(0, session.remainingTargets.count - 1)
            if session.addStopQuick(area.waypoint, before: index) {
                dismiss()
            } else {
                error = String(localized: "The stop could not be added while the current route is being updated.")
            }
        } label: {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: area.kind == .services ? "building.2.fill" : "leaf.fill")
                    .foregroundStyle(NovaPalette.accent)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 4) {
                    Text(area.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                    HStack(spacing: 6) {
                        Text(area.kind == .services
                             ? String(localized: "Service area") : String(localized: "Rest area"))
                        Text("·")
                        Text(units.navigationDistance(meters: area.distance, locale: locale))
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    if !area.facilities.isEmpty {
                        HStack(spacing: 8) {
                            ForEach(ServiceArea.Facility.allCases.filter { area.facilities.contains($0) },
                                    id: \.self) { facility in
                                Label(facility.title, systemImage: facility.symbol)
                            }
                        }
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .labelStyle(.iconOnly)
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "plus.circle.fill")
                    .foregroundStyle(NovaPalette.accent)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!session.canQuickEdit)
    }

    private func load() async {
        guard session.settings.road.enabled else {
            loading = false
            return
        }
        guard !session.simulated,
              session.gpsQuality == .reliable,
              let point = session.frame?.raw else {
            loading = false
            error = String(localized: "A reliable current location is required.")
            return
        }
        loading = true
        error = nil
        do {
            areas = try await ServiceAreaProvider.shared.areas(
                near: point, course: session.frame?.heading
            )
        } catch is CancellationError {
            return
        } catch {
            areas = []
            self.error = String(localized: "The service-area provider is unavailable. No data is invented.")
        }
        loading = false
    }
}
