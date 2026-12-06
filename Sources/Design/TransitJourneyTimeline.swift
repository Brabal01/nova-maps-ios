import SwiftUI

struct TransitJourneyTimeline: View {
    let legs: [TransitLegDetails]
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(legs.enumerated()), id: \.element.id) { index, leg in
                if index > 0 {
                    Divider().padding(.leading, 15)
                    if leg.isTransitVehicle, legs[..<index].contains(where: \.isTransitVehicle) {
                        Label("Transfer", systemImage: "arrow.left.arrow.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 15)
                            .padding(.top, 8)
                    }
                }
                journeySegment(leg)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityIdentifier("transitJourneyTimeline")
    }

    private func journeySegment(_ leg: TransitLegDetails) -> some View {
        HStack(alignment: .center, spacing: NovaLayout.spacing) {
            Capsule()
                .fill(Color(uiColor: TransitModePalette.color(for: leg.kind)))
                .frame(width: 3)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 7) {
                TransitModeBadge(mode: leg.kind, line: leg.shortName ?? leg.lineName, lineHex: leg.colorHex)
                if leg.isTransitVehicle {
                    if let headsign = leg.headsign, !headsign.isEmpty {
                        Text("Direction: \(headsign)").foregroundStyle(.secondary)
                    }
                    stop("Board at \(leg.boardingStop.name)", at: leg.start, platform: leg.boardingStop.platform)
                    stop("Alight at \(leg.alightStop.name)", at: leg.end, platform: leg.alightStop.platform)
                    if leg.stopCount > 0 { Text("Stops to alighting: \(leg.stopCount)").foregroundStyle(.secondary) }
                    if leg.cancelled {
                        Label("Cancelled", systemImage: "xmark.circle")
                            .foregroundStyle(NovaPalette.critical)
                    }
                } else {
                    stop("Walk to \(leg.alightStop.name)", at: leg.end, platform: nil)
                    Text(RouteText.duration(leg.duration, locale: locale)).foregroundStyle(.secondary)
                }
                if leg.isTransitVehicle {
                    Text(LocalizedStringKey(leg.isRealTime ? "Updated time" : "Scheduled"))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    if leg.isRealTime, leg.start != leg.scheduledStart || leg.end != leg.scheduledEnd {
                        Text("Scheduled \(time(leg.scheduledStart)) – \(time(leg.scheduledEnd))")
                            .foregroundStyle(.secondary)
                    }
                    if leg.isRealTime, leg.delayMinutes > 0, !leg.cancelled {
                        Text("Delay \(leg.delayMinutes) min").foregroundStyle(NovaPalette.warning)
                    }
                }
            }
            .font(.subheadline)
        }
        .padding(.vertical, 8)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    private func stop(_ title: LocalizedStringKey, at date: Date, platform: String?) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(time(date)).font(.subheadline.weight(.semibold).monospacedDigit())
            Text(title)
            if let platform, !platform.isEmpty {
                Text("Platform \(platform)").font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func time(_ date: Date) -> String {
        var format = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale)
        format.timeZone = timeZone
        return date.formatted(format)
    }
}
