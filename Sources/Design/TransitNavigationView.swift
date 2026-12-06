import SwiftUI

/// Reference 04 Active Transit Top HUD: Teal/mint-bordered primary boarding/riding card,
/// 5-slot mode context strip, and status bar with "Route details".
@MainActor
struct TransitNavigationView: View {
    let snapshot: TransitProgressSnapshot
    let locale: Locale
    let onStep: (Bool) -> Void
    var onNewConnection: (() -> Void)? = nil
    var onRouteDetails: (() -> Void)? = nil
    var onSwitchMode: ((RouteMode) -> Void)? = nil
    var onMoreOptions: (() -> Void)? = nil

    @Environment(\.colorScheme) private var scheme

    private var activeLeg: TransitLegDetails { snapshot.activeLeg }

    private var countdownText: String? {
        let now = Date()
        let target = activeLeg.start > now ? activeLeg.start : activeLeg.end
        let delta = target.timeIntervalSince(now)
        guard delta > 0, delta < 7200 else {
            return RouteText.clock(target, locale: locale)
        }
        let mins = max(1, Int((delta / 60).rounded()))
        return "\(mins) min"
    }

    private var remainingTotalDurationText: String {
        let totalSeconds = max(60, activeLeg.duration)
        return RouteText.duration(totalSeconds, locale: locale)
    }

    var body: some View {
        VStack(spacing: 8) {
            // 1. Primary Teal-Navy Instruction Card (Ref 04)
            HStack(spacing: 12) {
                Image(systemName: activeLeg.kind.symbol)
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        Text(snapshot.statusSummary)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(.white)
                            .lineLimit(2)
                        if let line = activeLeg.shortName ?? activeLeg.lineName, !line.isEmpty, activeLeg.isTransitVehicle {
                            Text(line)
                                .font(.subheadline.weight(.heavy).monospacedDigit())
                                .foregroundStyle(NovaPalette.mintOnFill)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .background(NovaPalette.mintAccent, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                        }
                    }

                    HStack(spacing: 6) {
                        Text(activeLeg.boardingStop.name)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(Color.white.opacity(0.90))
                            .lineLimit(1)
                        if let platform = activeLeg.boardingStop.platform, !platform.isEmpty {
                            Text("· Pl. \(platform)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(NovaPalette.mintAccent)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let countdownText {
                    Rectangle()
                        .fill(Color.white.opacity(0.28))
                        .frame(width: 1, height: 44)
                        .accessibilityHidden(true)

                    VStack(alignment: .trailing, spacing: 2) {
                        Text(countdownText)
                            .font(.title3.weight(.bold).monospacedDigit())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(LocalizedStringKey(snapshot.isRealTimeSchedule ? "Live" : "Scheduled"))
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(snapshot.isRealTimeSchedule ? NovaPalette.mintAccent : Color.white.opacity(0.78))
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(minHeight: 78)
            .background(NovaPalette.transitBannerGradient(for: scheme),
                        in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(scheme == .dark ? NovaPalette.mintAccent.opacity(0.72) : Color.white.opacity(0.28), lineWidth: 1.5)
            )
            .shadow(color: .black.opacity(scheme == .dark ? 0.42 : 0.16), radius: 14, y: 4)

            // 2. Context Mode Bar (Auto / MHD [mint] / Walk / Cycle / More)
            HStack(spacing: 0) {
                modeSlot(icon: "car.fill", label: "Drive", active: false) {
                    onSwitchMode?(.driving)
                }
                modeDivider
                modeSlot(icon: activeLeg.kind.symbol, label: "Transit", active: true) {}
                modeDivider
                modeSlot(icon: "figure.walk", label: "Walk", active: false) {
                    onSwitchMode?(.walking)
                }
                modeDivider
                modeSlot(icon: "bicycle", label: "Cycle", active: false) {
                    onSwitchMode?(.cycling)
                }
                modeDivider
                modeSlot(icon: "ellipsis", label: "Options", active: false) {
                    onMoreOptions?()
                }
            }
            .padding(4)
            .frame(height: 46)
            .background(
                scheme == .dark ? NovaPalette.panel.opacity(0.92) : Color.white.opacity(0.96),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    scheme == .dark ? NovaPalette.cyanEdge.opacity(0.40) : NovaPalette.cardBorder,
                    lineWidth: 1
                )
            )

            // 3. Compact Status Bar (MHD · duration · N stops + Route details)
            HStack(spacing: 8) {
                Image(systemName: activeLeg.kind.symbol)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(scheme == .dark ? NovaPalette.mintAccent : NovaPalette.textPrimary)
                    .accessibilityHidden(true)

                Text("Transit")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                Text("·").foregroundStyle(NovaPalette.textSecondary)
                Text(remainingTotalDurationText)
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(NovaPalette.textPrimary)
                if activeLeg.isTransitVehicle {
                    Text("·").foregroundStyle(NovaPalette.textSecondary)
                    Text("\(snapshot.remainingStops) stops left")
                        .font(.caption.weight(.medium).monospacedDigit())
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if let onRouteDetails {
                    Button(action: onRouteDetails) {
                        HStack(spacing: 3) {
                            Text("Route details")
                                .font(.caption.weight(.bold))
                            Image(systemName: "chevron.right")
                                .font(.caption2.weight(.bold))
                        }
                        .foregroundStyle(scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent)
                        .padding(.horizontal, 10)
                        .frame(minHeight: 30)
                        .background(
                            (scheme == .dark ? NovaPalette.mintAccent : NovaPalette.accent).opacity(0.16),
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("transitRouteDetailsButton")
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                scheme == .dark ? NovaPalette.panel.opacity(0.90) : Color.white.opacity(0.96),
                in: Capsule()
            )
            .overlay(
                Capsule().strokeBorder(
                    scheme == .dark ? NovaPalette.cyanEdge.opacity(0.28) : NovaPalette.cardBorder,
                    lineWidth: 1
                )
            )

            if activeLeg.cancelled || snapshot.missedConnection {
                HStack(spacing: 10) {
                    Label(activeLeg.cancelled ? "Cancelled" : "Connection missed", systemImage: "exclamationmark.triangle.fill")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(NovaPalette.critical)
                    Spacer()
                    if let onNewConnection {
                        Button("New connection", action: onNewConnection)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(NovaPalette.mintOnFill)
                            .padding(.horizontal, 12)
                            .frame(minHeight: 36)
                            .background(NovaPalette.mintAccent, in: Capsule())
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("transitNewConnection")
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .novaGlassCard(radius: 14)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("transitNavigationCard")
    }

    private func modeSlot(icon: String, label: LocalizedStringKey, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(
                    active
                        ? (scheme == .dark ? NovaPalette.mintOnFill : Color.white)
                        : NovaPalette.textSecondary
                )
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background {
                    if active {
                        Capsule().fill(scheme == .dark ? NovaPalette.mintAccent : NovaPalette.mintAccent)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(label))
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var modeDivider: some View {
        Rectangle()
            .fill(NovaPalette.cardBorder)
            .frame(width: 1, height: 20)
            .accessibilityHidden(true)
    }
}

/// Reference 04 Bottom Transit Sheet Header + Compact Vertical Stop Timeline.
@MainActor
struct TransitBottomSheetView: View {
    let snapshot: TransitProgressSnapshot
    let locale: Locale
    let expanded: Bool
    let onStep: (Bool) -> Void

    @Environment(\.colorScheme) private var scheme

    private var leg: TransitLegDetails { snapshot.activeLeg }

    private var eventLabel: LocalizedStringKey {
        let now = Date()
        if leg.start > now { return "Boarding" }
        return "Arrival"
    }

    private var eventTime: Date {
        let now = Date()
        return leg.start > now ? leg.start : leg.end
    }

    private var countdownBadge: String? {
        let delta = eventTime.timeIntervalSinceNow
        guard delta > 0, delta < 7200 else { return nil }
        let mins = max(1, Int((delta / 60).rounded()))
        return String(format: String(localized: "in %lld min"), mins)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            // Header: vehicle icon + mint line pill + mode + route endpoints | time + countdown
            HStack(spacing: 12) {
                Image(systemName: leg.kind.symbol)
                    .font(.title3.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .frame(width: 44, height: 44)
                    .background(NovaPalette.cardElevated, in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 7) {
                        if let line = leg.shortName ?? leg.lineName, !line.isEmpty, leg.isTransitVehicle {
                            Text(line)
                                .font(.caption.weight(.heavy).monospacedDigit())
                                .foregroundStyle(NovaPalette.mintOnFill)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(NovaPalette.mintAccent, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                        Text(leg.kind.title)
                            .font(.headline.weight(.bold))
                            .foregroundStyle(NovaPalette.textPrimary)
                    }
                    Text("\(leg.boardingStop.name) → \(leg.alightStop.name)")
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Rectangle()
                    .fill(NovaPalette.cardBorder)
                    .frame(width: 1, height: 42)
                    .accessibilityHidden(true)

                VStack(alignment: .trailing, spacing: 2) {
                    Text(eventLabel)
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(NovaPalette.textSecondary)
                    Text(RouteText.clock(eventTime, locale: locale))
                        .font(.title3.weight(.bold).monospacedDigit())
                        .foregroundStyle(NovaPalette.textPrimary)
                    if let countdownBadge {
                        Text(countdownBadge)
                            .font(.caption2.weight(.bold).monospacedDigit())
                            .foregroundStyle(scheme == .dark ? NovaPalette.mintAccent : NovaPalette.mintAccent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(NovaPalette.mintAccent.opacity(0.18), in: Capsule())
                    }
                }
            }

            // Vertical stop timeline (boarding -> intermediate -> arrival)
            VStack(alignment: .leading, spacing: 0) {
                stopTimelineRow(
                    title: leg.boardingStop.name,
                    subtitle: String(localized: "Boarding"),
                    timeText: RouteText.clock(leg.start, locale: locale),
                    role: .boarding,
                    hasNextLine: true
                )

                let intermediates = expanded
                    ? leg.intermediateStops
                    : Array(leg.intermediateStops.prefix(1))

                ForEach(intermediates) { stop in
                    let deltaText: String = {
                        if let t = stop.arrival ?? stop.departure {
                            let mins = max(1, Int((t.timeIntervalSince(leg.start) / 60).rounded()))
                            return "+\(mins) min"
                        }
                        return ""
                    }()
                    stopTimelineRow(
                        title: stop.name,
                        subtitle: nil,
                        timeText: deltaText,
                        role: .intermediate,
                        hasNextLine: true
                    )
                }

                stopTimelineRow(
                    title: leg.alightStop.name,
                    subtitle: String(localized: "Arrival"),
                    timeText: RouteText.clock(leg.end, locale: locale),
                    role: .arrival,
                    hasNextLine: false
                )
            }
            .padding(12)
            .background(NovaPalette.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(NovaPalette.cardBorder, lineWidth: 1))

            if snapshot.activeLegIndex > 0 || snapshot.nextLeg != nil {
                HStack(spacing: 10) {
                    Button { onStep(false) } label: {
                        Label("Previous leg", systemImage: "chevron.left")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(NovaPalette.card, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(snapshot.activeLegIndex == 0)

                    Button { onStep(true) } label: {
                        Label("Next leg", systemImage: "chevron.right")
                            .font(.caption.weight(.bold))
                            .frame(maxWidth: .infinity, minHeight: 40)
                            .background(NovaPalette.card, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .disabled(snapshot.nextLeg == nil)
                }
                .foregroundStyle(NovaPalette.textPrimary)
            }
        }
    }

    private enum StopRowRole { case boarding, intermediate, arrival }

    private func stopTimelineRow(
        title: String,
        subtitle: String?,
        timeText: String,
        role: StopRowRole,
        hasNextLine: Bool
    ) -> some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                switch role {
                case .boarding:
                    Circle()
                        .strokeBorder(NovaPalette.mintAccent, lineWidth: 3)
                        .background(Circle().fill(NovaPalette.panel))
                        .frame(width: 16, height: 16)
                case .intermediate:
                    Circle()
                        .strokeBorder(NovaPalette.textSecondary, lineWidth: 2)
                        .background(Circle().fill(NovaPalette.panel))
                        .frame(width: 11, height: 11)
                        .padding(.horizontal, 2.5)
                case .arrival:
                    ZStack {
                        Circle()
                            .fill(NovaPalette.favoritePink)
                            .frame(width: 18, height: 18)
                        Image(systemName: "star.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(.white)
                    }
                }
                if hasNextLine {
                    Rectangle()
                        .fill(NovaPalette.mintAccent.opacity(0.85))
                        .frame(width: 3, height: 24)
                }
            }
            .frame(width: 20)
            .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline.weight(role == .intermediate ? .medium : .bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .lineLimit(1)
                if let subtitle {
                    Text(subtitle)
                        .font(.caption2)
                        .foregroundStyle(NovaPalette.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(timeText)
                .font(.subheadline.weight(role == .intermediate ? .medium : .bold).monospacedDigit())
                .foregroundStyle(role == .intermediate ? NovaPalette.textSecondary : NovaPalette.textPrimary)
        }
        .padding(.vertical, 2)
    }
}

struct TransitTimeline: View {
    let legs: [TransitLegDetails]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(legs) { leg in
                let color = Color(uiColor: TransitModePalette.color(for: leg.kind))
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
