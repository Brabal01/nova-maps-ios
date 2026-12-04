import SwiftUI

/// Native presentation of verified provider signpost data. It is a navigation card, not a claim
/// to reproduce exact roadside gantry artwork. The source label makes the data provenance clear.
struct HighwaySignboardView: View {
    let signpost: RouteSignpost
    let maneuverKind: NavigationManeuver.Kind
    let countryCode: String?
    let onDarkBackground: Bool

    private var style: SignboardStyle { SignboardStyle(countryCode: countryCode) }

    private var destinations: [String] {
        var seen = Set<String>()
        var result: [String] = []
        var references = Set(signpost.roadReferences.map { RoadLabel.comparisonKey($0.display) })
        references.formUnion(signpost.roadNumbers.map { RoadLabel.comparisonKey($0) })
        let exit = signpost.displayExitNumber.map(RoadLabel.comparisonKey)
        for value in signpost.towardNames + signpost.branchNames {
            let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, text.count <= 80 else { continue }
            let key = RoadLabel.comparisonKey(text)
            if let exit, exit == key { continue }
            guard !references.contains(key), seen.insert(key).inserted else { continue }
            result.append(text)
            if result.count >= 3 { break }
        }
        return result
    }

    private var references: [(display: String, kind: RoadReference.Kind)] {
        var seen = Set<String>()
        var result: [(String, RoadReference.Kind)] = []
        for reference in signpost.roadReferences {
            guard seen.insert(reference.key).inserted else { continue }
            result.append((reference.display, reference.kind))
        }
        for value in signpost.roadNumbers {
            let text = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty, seen.insert(RoadLabel.comparisonKey(text)).inserted else { continue }
            result.append((text, .unknown))
        }
        return result
    }

    private var sourceLabel: String {
        switch signpost.source {
        case .valhalla: String(localized: "Valhalla sign data")
        case .osrm: String(localized: "OSRM sign data")
        case .openStreetMap: String(localized: "Mapped destinations")
        case .unknown: String(localized: "Sign data")
        }
    }

    private var accessibilityLabel: String {
        var parts: [String] = []
        if let exit = signpost.displayExitNumber { parts.append(String(localized: "Exit \(exit)")) }
        if let interchange = signpost.primaryInterchangeName { parts.append(interchange) }
        parts.append(contentsOf: references.map(\.display))
        parts.append(contentsOf: destinations)
        return parts.joined(separator: ", ")
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: arrowSymbol)
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(style.foreground)
                .frame(width: 30, height: 30)
                .background(style.foreground.opacity(0.12), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    if let exit = signpost.displayExitNumber {
                        Text("Exit \(exit)")
                            .font(.caption.weight(.black))
                            .foregroundStyle(style.exitForeground)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(style.exitBackground, in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                    }
                    if let interchange = signpost.primaryInterchangeName {
                        Text(interchange)
                            .font(.subheadline.weight(.bold))
                            .foregroundStyle(style.foreground)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    Text(sourceLabel)
                        .font(.caption2.weight(.medium))
                        .foregroundStyle(style.foreground.opacity(0.65))
                        .lineLimit(1)
                }

                if !references.isEmpty {
                    HStack(spacing: 5) {
                        ForEach(Array(references.enumerated()), id: \.offset) { item in
                            RoadShieldBadge(display: item.element.display, kind: item.element.kind)
                        }
                    }
                }

                ForEach(destinations, id: \.self) { destination in
                    Text(destination)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(style.foreground)
                        .lineLimit(1)
                }

                if destinations.isEmpty, references.isEmpty, signpost.displayExitNumber == nil {
                    Text(signpost.primaryLabel ?? "")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(style.foreground)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style.background, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(style.border, lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityIdentifier("highwaySignboard")
    }

    private var arrowSymbol: String {
        switch maneuverKind {
        case .exit, .rampOn, .right, .slightRight, .sharpRight, .keepRight:
            return "arrow.up.right"
        case .left, .slightLeft, .sharpLeft, .keepLeft:
            return "arrow.up.left"
        case .merge:
            return "arrow.merge"
        case .fork:
            return "arrow.triangle.branch"
        default:
            return "arrow.up"
        }
    }
}

private struct SignboardStyle {
    let background: Color
    let foreground: Color
    let exitBackground: Color
    let exitForeground: Color
    let border: Color

    init(countryCode: String?) {
        switch countryCode?.uppercased() {
        case "US", "CA":
            background = Color(red: 0.05, green: 0.36, blue: 0.20)
            foreground = .white
            exitBackground = Color.white.opacity(0.18)
            exitForeground = .white
            border = Color.white.opacity(0.28)
        case "GB":
            background = Color(red: 0.04, green: 0.20, blue: 0.42)
            foreground = .white
            exitBackground = Color.white.opacity(0.18)
            exitForeground = .white
            border = Color.white.opacity(0.28)
        case "CZ", "SK", "DE", "AT", "PL", "HU", "SI", "HR", "NL", "BE", "FR", "IT", "ES", "PT":
            background = Color(red: 0.04, green: 0.26, blue: 0.54)
            foreground = .white
            exitBackground = NovaPalette.roadShieldYellow
            exitForeground = .black
            border = Color.white.opacity(0.28)
        default:
            background = NovaPalette.inset
            foreground = .primary
            exitBackground = NovaPalette.accent.opacity(0.18)
            exitForeground = NovaPalette.accent
            border = NovaPalette.cardBorder
        }
    }
}

struct RoadShieldBadge: View {
    let display: String
    let kind: RoadReference.Kind

    private var background: Color {
        switch kind {
        case .motorway, .expressway, .usInterstate:
            return Color(red: 0.06, green: 0.32, blue: 0.62)
        case .international:
            return Color(red: 0.06, green: 0.42, blue: 0.24)
        case .national, .regional, .local, .usHighway:
            return Color.white
        case .unknown:
            return NovaPalette.roadShieldYellow
        }
    }

    private var foreground: Color {
        switch kind {
        case .motorway, .expressway, .usInterstate, .international:
            return .white
        case .national, .regional, .local, .usHighway, .unknown:
            return .black
        }
    }

    var body: some View {
        Text(display)
            .font(.caption.weight(.black))
            .foregroundStyle(foreground)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(background, in: RoundedRectangle(cornerRadius: 4, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .strokeBorder(foreground.opacity(0.18), lineWidth: 0.5)
            )
            .accessibilityLabel(display)
    }
}
