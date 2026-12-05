import SwiftUI

struct TransitJourneyTimeline: View {
    let legs: [TransitLegDetails]
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Journey timeline")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .padding(.bottom, 8)
            ForEach(Array(legs.enumerated()), id: \.element.id) { index, leg in
                if index > 0 {
                    Divider().padding(.leading, 44)
                    if leg.isTransitVehicle, legs[..<index].contains(where: \.isTransitVehicle) {
                        Label("Transfer", systemImage: "arrow.left.arrow.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.leading, 44)
                            .padding(.top, 8)
                    }
                }
                journeySegment(leg)
            }
            TransitAttributionLinks()
                .font(.footnote)
                .padding(.top, 8)
                .frame(minHeight: 44, alignment: .leading)
        }
        .padding(NovaLayout.gutter)
        .frame(maxWidth: .infinity, alignment: .leading)
        .novaGlassCard()
        .accessibilityIdentifier("transitJourneyTimeline")
    }

    private func journeySegment(_ leg: TransitLegDetails) -> some View {
        HStack(alignment: .top, spacing: NovaLayout.spacing) {
            Image(systemName: leg.kind.symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(NovaPalette.accent)
                .frame(width: 32, height: 32)
                .background(NovaPalette.accent.opacity(0.12), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 5) {
                if leg.isTransitVehicle {
                    Text(leg.shortName ?? leg.lineName ?? leg.kind.title)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(NovaPalette.actionFill, in: RoundedRectangle(cornerRadius: 8))
                    if let headsign = leg.headsign { Text(headsign).foregroundStyle(.secondary) }
                    Text("Board at \(leg.boardingStop.name)")
                    if let platform = leg.boardingStop.platform { Text("Platform \(platform)") }
                    Text("Alight at \(leg.alightStop.name)")
                    if leg.stopCount > 0 { Text("Stops to alighting: \(leg.stopCount)").foregroundStyle(.secondary) }
                    if leg.cancelled {
                        Label("Cancelled", systemImage: "xmark.circle")
                            .foregroundStyle(NovaPalette.critical)
                    }
                } else {
                    Text("Walk").font(.headline)
                    Text("Walk to \(leg.alightStop.name)").foregroundStyle(.secondary)
                }
                let start = RouteText.clock(leg.start, locale: locale)
                let end = RouteText.clock(leg.end, locale: locale)
                Text("\(start) – \(end)").monospacedDigit()
                if leg.isTransitVehicle, leg.isRealTime {
                    let scheduledStart = RouteText.clock(leg.scheduledStart, locale: locale)
                    let scheduledEnd = RouteText.clock(leg.scheduledEnd, locale: locale)
                    Text("Scheduled \(scheduledStart) – \(scheduledEnd)")
                        .foregroundStyle(.secondary)
                    if leg.delayMinutes > 0 {
                        Text("Delay \(leg.delayMinutes) min").foregroundStyle(NovaPalette.warning)
                    }
                }
            }
            .font(.subheadline)
        }
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
    }
}
