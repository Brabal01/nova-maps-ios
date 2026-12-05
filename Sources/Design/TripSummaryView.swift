import SwiftUI

@MainActor
struct TripSummaryView: View {
    let summary: TripSummary?
    let store: TripHistoryStore
    let units: DistanceUnits
    let locale: Locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @AppStorage(TripHistoryStore.enabledKey) private var historyEnabled = false

    var body: some View {
        NavigationStack {
            Form {
                if let summary {
                    Section("This trip") {
                        observedMetrics(summary)
                        LabeledContent("Mode", value: summary.modeTitle)
                        if let destination = summary.destinationTitle {
                            LabeledContent("Destination", value: destination)
                        }
                        LabeledContent("Started", value: summary.startedAt.formatted(date: .abbreviated,
                                                                                  time: .shortened))
                        LabeledContent("Finished", value: summary.finishedAt.formatted(date: .abbreviated,
                                                                                     time: .shortened))
                    }
                    Section("Compared with plan") {
                        LabeledContent("Planned distance",
                                       value: units.navigationDistance(meters: summary.plannedDistance,
                                                                       locale: locale))
                        if let arrival = summary.plannedArrival {
                            LabeledContent("Planned arrival",
                                           value: arrival.formatted(date: .abbreviated, time: .shortened))
                            LabeledContent("Arrival vs plan", value: arrivalComparison(summary, planned: arrival))
                        }
                        if let visit = summary.plannedVisitSeconds, visit > 0 {
                            LabeledContent("Planned visit time",
                                           value: RouteText.duration(visit, locale: locale))
                        }
                    }
                    if !summary.completedStops.isEmpty {
                        Section("Completed stops") {
                            ForEach(summary.completedStops, id: \.self) { stop in
                                Label(stop, systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(NovaPalette.positive)
                            }
                        }
                    }
                    if !summary.skippedStops.isEmpty {
                        Section("Skipped stops") {
                            ForEach(summary.skippedStops, id: \.self) { stop in
                                Label(stop, systemImage: "forward.end.circle")
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    Text("Observed values come from reliable navigation fixes. Planned values are estimates. Fuel, emissions and vehicle telemetry are never invented.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("No trip summary is available yet.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if !store.records.isEmpty {
                    Section("Stored summaries") {
                        ForEach(store.records) { record in
                            VStack(alignment: .leading, spacing: 3) {
                                Text(record.modeTitle).font(.subheadline.weight(.semibold))
                                Text("\(record.startedAt.formatted(date: .abbreviated, time: .shortened)) · \(units.navigationDistance(meters: record.observedDistance, locale: locale))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .onDelete { offsets in
                            for index in offsets {
                                if store.records.indices.contains(index) {
                                    store.remove(store.records[index].id)
                                }
                            }
                        }
                        Button("Clear trip history", role: .destructive) { store.clear() }
                    }
                }
            }
            .navigationTitle("Trip summary")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .safeAreaInset(edge: .bottom) {
                Toggle("Save trip summaries", isOn: $historyEnabled)
                    .font(.footnote)
                    .padding(.horizontal, NovaLayout.gutter)
                    .padding(.vertical, 8)
                    .background(NovaPalette.cardSolid)
                    .onChange(of: historyEnabled) { _, value in
                        store.historyEnabled = value
                        if value, let summary { store.record(summary) }
                    }
            }
        }
    }

    private func observedMetrics(_ summary: TripSummary) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: NovaLayout.spacing))
            : AnyLayout(HStackLayout(alignment: .top, spacing: NovaLayout.spacing))
        return layout {
            metric("Observed distance", value: units.navigationDistance(
                meters: summary.observedDistance, locale: locale
            ))
            metric("Observed duration", value: RouteText.duration(
                summary.finishedAt.timeIntervalSince(summary.startedAt), locale: locale
            ))
            if let speed = summary.averageSpeedMetersPerSecond {
                metric("Average speed", value: speedText(speed))
            }
        }
        .padding(.vertical, 4)
    }

    private func metric(_ title: LocalizedStringKey, value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.headline.weight(.bold).monospacedDigit())
                .foregroundStyle(NovaPalette.accent)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func arrivalComparison(_ summary: TripSummary, planned: Date) -> String {
        let delta = summary.finishedAt.timeIntervalSince(planned)
        if abs(delta) < 60 { return String(localized: "On plan") }
        let duration = RouteText.duration(abs(delta), locale: locale)
        return delta < 0
            ? String(localized: "\(duration) early")
            : String(localized: "\(duration) later")
    }

    private func speedText(_ metersPerSecond: Double) -> String {
        let metric = units == .metric || (units == .system && locale.measurementSystem == .metric)
        let value = NavigationValueFormatter.speed(metersPerSecond, metric: metric, locale: locale)
        return "\(value.amount) \(value.unit)"
    }
}
