import SwiftUI

@MainActor
struct TransitNavigationView: View {
    let snapshot: TransitProgressSnapshot
    let locale: Locale
    let onStep: (Bool) -> Void
    var onNewConnection: (() -> Void)? = nil

    var body: some View {
        let leg = snapshot.activeLeg
        let badgeColor = leg.colorHex.flatMap(RouteOverlayManager.color(fromHex:)).map(Color.init(uiColor:)) ?? NovaPalette.accent
        let badgeText = leg.textColorHex.flatMap(RouteOverlayManager.color(fromHex:)).map(Color.init(uiColor:)) ?? Color.white

        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 10) {
                if leg.isTransitVehicle {
                    HStack(spacing: 5) {
                        Image(systemName: leg.kind.symbol)
                            .font(.subheadline.weight(.bold))
                        Text(leg.shortName ?? leg.kind.title)
                            .font(.headline.bold())
                    }
                    .foregroundStyle(badgeText)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(badgeColor, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                } else {
                    Image(systemName: "figure.walk")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.primary)
                        .frame(width: 40, height: 40)
                        .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.statusSummary)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                    if let headsign = leg.headsign, !headsign.isEmpty, leg.isTransitVehicle {
                        Text("Direction: \(headsign)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)

                if let platform = leg.boardingStop.platform, !platform.isEmpty {
                    Text("Pl. \(platform)")
                        .font(.caption.bold())
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(NovaPalette.inset, in: Capsule())
                }
            }

            TransitTimeline(legs: [leg])
            HStack(spacing: 12) {
                if leg.isTransitVehicle {
                    Label("\(snapshot.remainingStops) stops left", systemImage: "mappin.and.ellipse")
                }
                if leg.delayMinutes != 0 {
                    let sign = leg.delayMinutes > 0 ? "+" : ""
                    Text("\(sign)\(leg.delayMinutes) min")
                        .foregroundStyle(leg.delayMinutes > 0 ? NovaPalette.warning : NovaPalette.positive)
                }
                Spacer(minLength: 0)
                if snapshot.isEstimatedPosition {
                    Label("Estimated", systemImage: "clock")
                        .foregroundStyle(.secondary)
                }
                if snapshot.isRealTimeSchedule {
                    Label("Realtime schedule", systemImage: "clock.fill")
                        .foregroundStyle(NovaPalette.positive)
                } else { Text("Scheduled") }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)

            if leg.cancelled {
                Label("Cancelled", systemImage: "xmark.octagon.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.critical)
            }

            if let updatedAt = snapshot.liveUpdatedAt {
                Text("Updated \(updatedAt.formatted(date: .omitted, time: .shortened))")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(NovaPalette.textSecondary)
            }

            if (snapshot.missedConnection || leg.cancelled), let onNewConnection {
                Button(action: onNewConnection) {
                    Label("New connection", systemImage: "arrow.triangle.2.circlepath")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(NovaPalette.actionForeground)
                        .frame(maxWidth: .infinity, minHeight: NovaLayout.tap)
                        .background(NovaPalette.actionFill, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("transitNewConnection")
            }

            if let next = snapshot.nextLeg {
                HStack(spacing: 6) {
                    Image(systemName: next.kind.symbol)
                        .font(.caption)
                    Text("Next: \(next.isTransitVehicle ? (next.shortName ?? next.kind.title) : next.alightStop.name)")
                        .font(.caption.weight(.semibold))
                    Spacer(minLength: 0)
                }
            }
            if snapshot.activeLegIndex > 0 || snapshot.nextLeg != nil {
                HStack {
                    Button { onStep(false) } label: {
                        Image(systemName: "chevron.left").novaHitTarget()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Previous leg")
                    .disabled(snapshot.activeLegIndex == 0)
                    Button { onStep(true) } label: {
                        Image(systemName: "chevron.right").novaHitTarget()
                    }
                    .accessibilityLabel("Next leg")
                    .disabled(snapshot.nextLeg == nil)
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(14)
        .novaSurface(radius: NovaLayout.radius)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transitNavigationCard")
    }
}

struct TransitTimeline: View {
    let legs: [TransitLegDetails]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(legs) { leg in
                let color = leg.colorHex.flatMap(RouteOverlayManager.color(fromHex:)).map(Color.init(uiColor:)) ?? .secondary
                HStack(spacing: 10) {
                    Capsule().fill(color).frame(width: 3)
                    VStack(alignment: .leading, spacing: 4) {
                        stop(leg.boardingStop.name, time: leg.start)
                        stop(leg.alightStop.name, time: leg.end)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func stop(_ name: String, time: Date) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(name).font(.subheadline)
            Spacer(minLength: 8)
            Text(time, style: .time).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
    }
}
