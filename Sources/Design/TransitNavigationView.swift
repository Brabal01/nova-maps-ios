import SwiftUI

@MainActor
struct TransitNavigationView: View {
    let snapshot: TransitProgressSnapshot
    let locale: Locale
    let onStep: (Bool) -> Void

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
                        .foregroundStyle(.white)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(snapshot.statusSummary)
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if let headsign = leg.headsign, !headsign.isEmpty, leg.isTransitVehicle {
                        Text("Direction: \(headsign)")
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.8))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)

                if let platform = leg.boardingStop.platform, !platform.isEmpty {
                    Text("Pl. \(platform)")
                        .font(.caption.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.white.opacity(0.18), in: Capsule())
                }
            }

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
                        .foregroundStyle(.white.opacity(0.7))
                } else if snapshot.isRealTimeSchedule {
                    Label("Live", systemImage: "dot.radiowaves.left.and.right")
                        .foregroundStyle(NovaPalette.positive)
                }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.white.opacity(0.85))

            if let next = snapshot.nextLeg {
                HStack(spacing: 6) {
                    Image(systemName: next.kind.symbol)
                        .font(.caption)
                    Text("Next: \(next.isTransitVehicle ? (next.shortName ?? next.kind.title) : next.alightStop.name)")
                        .font(.caption.weight(.semibold))
                    Spacer(minLength: 0)
                    Button { onStep(false) } label: {
                        Image(systemName: "chevron.left").frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                    .disabled(snapshot.activeLegIndex == 0)
                    Button { onStep(true) } label: {
                        Image(systemName: "chevron.right").frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }
                .foregroundStyle(.white.opacity(0.9))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(NovaPalette.guidanceSecondaryFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(14)
        .background(NovaPalette.guidanceFill, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transitNavigationCard")
    }
}
