import SwiftUI

/// Compact advanced-mode motorway context. Every value comes from the accepted route or the
/// independent road-intelligence layer; service discovery is user-initiated and bounded.
@MainActor
struct MotorwayAssistantView: View {
    let session: NavigationSession
    let units: DistanceUnits
    let locale: Locale
    let onServices: (PlaceCategory) -> Void
    let onServiceAreas: () -> Void

    private var info: RoadDrivingInfo? { session.road.details }

    private var isMotorway: Bool {
        let roadClass = info?.attributes.roadClass?.lowercased() ?? ""
        if roadClass.contains("motorway") || roadClass.contains("trunk") { return true }
        return session.progress?.current?.step.isHighway == true ||
            session.progress?.following?.step.isHighway == true
    }

    private var nextExit: (number: String?, label: String?)? {
        guard let progress = session.progress else { return nil }
        for step in [progress.current, progress.following].compactMap({ $0 }) {
            guard [.exit, .fork, .rampOn, .merge].contains(step.kind) else { continue }
            let number = step.signpost?.displayExitNumber
                ?? step.exitNumber.map { String($0) }
            let label = step.signpost?.primaryLabel
            if number != nil || (label?.isEmpty == false) {
                return (number, label)
            }
        }
        return nil
    }

    var body: some View {
        if isMotorway {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 8) {
                    Label("Motorway assistant", systemImage: "road.lanes")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(.white)
                    Spacer(minLength: 4)
                    if session.guided && session.canModify {
                        Button { onServiceAreas() } label: {
                            Image(systemName: "fuelpump.fill")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                        }
                        .accessibilityLabel("Mapped service areas")
                        Menu {
                            ForEach([PlaceCategory.fuel, .charging, .restaurants, .parking]) { category in
                                Button(category.title) { onServices(category) }
                            }
                        } label: {
                            Label("Services ahead", systemImage: "fork.knife")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                        }
                    } else {
                        Text(verbatim: session.guided
                             ? String(localized: "Stop to search services")
                             : String(localized: "Start navigation to add a service stop"))
                            .font(.caption2)
                            .foregroundStyle(.white.opacity(0.72))
                    }
                }

                HStack(spacing: 14) {
                    if let nextExit {
                        if let number = nextExit.number {
                            Label("Exit \(number)", systemImage: "arrow.up.right.square")
                        } else if let label = nextExit.label {
                            Label(label, systemImage: "arrow.up.right.square")
                        }
                    }
                    if let upcoming = info?.upcoming, let limit = upcoming.limit.numeric {
                        Label("\(limit.value) \(limit.symbol) in \(units.navigationDistance(meters: upcoming.distance, locale: locale))",
                              systemImage: "arrow.up.circle.fill")
                    } else if let limit = info?.limit?.numeric {
                        Label("\(limit.value) \(limit.symbol)", systemImage: "gauge.with.dots.needle.50percent")
                    }
                    if info?.toll == .yes {
                        Label("Toll road", systemImage: "banknote")
                    }
                    if let restriction = info?.attributes.mostImportantRestriction,
                       let value = restrictionValue(restriction) {
                        Label("\(restriction.title): \(value)",
                              systemImage: "exclamationmark.triangle.fill")
                    }
                }
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(.white.opacity(0.9))
                .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .frame(maxWidth: 620, alignment: .leading)
            .background(NovaPalette.guidanceSecondaryFill,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("motorwayAssistant")
        }
    }

    private func restrictionValue(_ restriction: RoadRestriction) -> String? {
        switch restriction.value {
        case let .meters(meters):
            return units.navigationDistance(meters: meters, locale: locale)
        case let .tonnes(tonnes):
            return String(format: "%.1f t", tonnes)
        case let .text(text):
            return text
        }
    }
}
