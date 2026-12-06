import SwiftUI

struct TransitConnectionRow: View {
    let route: RouteAlternative
    let comparisonWindow: ClosedRange<Date>?
    let isSelected: Bool
    let onSelect: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.timeZone) private var timeZone
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let segments = route.transitLegs
        let transfers = max(0, segments.count(where: \.isTransitVehicle) - 1)
        let walk = segments.lazy.filter { !$0.isTransitVehicle }.reduce(0) { $0 + $1.duration }
        Button(action: onSelect) {
            VStack(alignment: .leading, spacing: 9) {
                HStack(alignment: .top, spacing: 8) {
                    VStack(alignment: .leading, spacing: 3) {
                        if let departure = segments.first?.start, let arrival = segments.last?.end {
                            Text("\(time(departure)) → \(time(arrival))")
                                .font(.headline.monospacedDigit())
                        }
                        Text(RouteText.duration(journeyDuration, locale: locale))
                            .font(.subheadline.monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 4)
                    Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(isSelected ? NovaPalette.accent : .secondary)
                        .accessibilityHidden(true)
                }

                if let comparisonWindow {
                    journeyStrip(segments, in: comparisonWindow)
                }

                let shownSegments = segments.filter { $0.isTransitVehicle || $0.duration >= 60 }
                if dynamicTypeSize.isAccessibilitySize {
                    VStack(alignment: .leading, spacing: 5) { badges(shownSegments) }
                } else {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 5) { badges(shownSegments) }.fixedSize(horizontal: true, vertical: false)
                        VStack(alignment: .leading, spacing: 5) { badges(shownSegments) }
                    }
                }

                VStack(alignment: .leading, spacing: 4) {
                    if segments.contains(where: \.isTransitVehicle) {
                        if transfers == 0 {
                            Label("Direct", systemImage: "arrow.right")
                        } else {
                            Label("Transfers: \(transfers)", systemImage: "arrow.left.arrow.right")
                        }
                    }
                    if walk >= 60 {
                        Label("Walk: \(RouteText.duration(walk, locale: locale))", systemImage: "figure.walk")
                    }
                    if segments.contains(where: \.cancelled) {
                        Label("Cancelled leg", systemImage: "xmark.circle.fill").foregroundStyle(NovaPalette.critical)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .foregroundStyle(.primary)
            .novaGlassCard(radius: 16, highlighted: isSelected)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("routeAlternative")
    }

    private var journeyDuration: TimeInterval {
        guard let start = route.transitLegs.first?.start, let end = route.transitLegs.last?.end,
              end >= start else { return route.duration }
        return end.timeIntervalSince(start)
    }

    private func badges(_ legs: [TransitLegDetails]) -> some View {
        ForEach(legs) { leg in
            TransitModeBadge(mode: leg.kind, line: leg.shortName ?? leg.lineName, lineHex: leg.colorHex)
        }
    }

    private func journeyStrip(_ legs: [TransitLegDetails], in window: ClosedRange<Date>) -> some View {
        let duration = window.upperBound.timeIntervalSince(window.lowerBound)
        return GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(NovaPalette.inset)
                ForEach(legs) { leg in
                    let start = max(leg.start, window.lowerBound)
                    let end = min(leg.end, window.upperBound)
                    if duration > 0, end > start {
                        Capsule()
                            .fill(Color(uiColor: TransitModePalette.color(for: leg.kind)))
                            .frame(width: geometry.size.width * CGFloat(end.timeIntervalSince(start) / duration))
                            .offset(x: geometry.size.width * CGFloat(start.timeIntervalSince(window.lowerBound) / duration))
                    }
                }
            }
        }
        .frame(height: 7)
        .accessibilityHidden(true)
    }

    private func time(_ date: Date) -> String {
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = timeZone
        let dayStyle: Date.FormatStyle.DateStyle = calendar.isDateInToday(date) ? .omitted : .abbreviated
        var format = Date.FormatStyle(date: dayStyle, time: .shortened, locale: locale)
        format.timeZone = timeZone
        return date.formatted(format)
    }
}
