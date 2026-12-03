import SwiftUI
import UIKit

enum NovaPalette {
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.24, green: 0.56, blue: 1.00, alpha: 1)
            : UIColor(red: 0.04, green: 0.45, blue: 0.98, alpha: 1)
    })
    static let accentSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.42, green: 0.44, blue: 1.00, alpha: 1)
            : UIColor(red: 0.30, green: 0.34, blue: 0.96, alpha: 1)
    })
    static let accentGradient = LinearGradient(
        colors: [accent, accentSecondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let positive = Color(uiColor: .systemGreen)
    static let warning = Color(uiColor: .systemOrange)
    static let critical = Color(uiColor: .systemRed)

    static let panel = Color(uiColor: .secondarySystemGroupedBackground)
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.115, blue: 0.13, alpha: 0.94)
            : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.94)
    })
    static let cardSolid = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.115, blue: 0.13, alpha: 1.0)
            : UIColor.systemBackground
    })
    static let cardBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.11)
            : UIColor.black.withAlphaComponent(0.06)
    })
    static let sheetHighlight = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.18)
            : UIColor.white.withAlphaComponent(0.75)
    })
    static let inset = Color(uiColor: .tertiarySystemFill)

    static let route = UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 1.0)
    static let routeCasing = UIColor(red: 0.01, green: 0.28, blue: 0.72, alpha: 0.48)
    static let alternative = UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemGray : .systemGray2
    }
    static let alternativeCasing = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.35)
            : UIColor.white.withAlphaComponent(0.65)
    }
    static let traveled = UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemGray3 : .systemGray3
    }

    static let startFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.15, green: 0.76, blue: 0.36, alpha: 1)
            : UIColor(red: 0.13, green: 0.75, blue: 0.34, alpha: 1)
    })
    static let startGradient = LinearGradient(
        colors: [
            Color(red: 0.16, green: 0.80, blue: 0.38),
            Color(red: 0.09, green: 0.67, blue: 0.30)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
    static let destructiveGradient = LinearGradient(
        colors: [
            Color(red: 0.98, green: 0.25, blue: 0.24),
            Color(red: 0.84, green: 0.14, blue: 0.16)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let guidanceFill = Color(uiColor: UIColor(red: 0.08, green: 0.09, blue: 0.11, alpha: 0.96))
    static let guidanceTopHighlight = Color.white.opacity(0.12)
    static let guidanceSecondaryFill = Color(uiColor: UIColor(red: 0.14, green: 0.15, blue: 0.18, alpha: 0.96))
    static let roadShieldYellow = Color(red: 0.99, green: 0.82, blue: 0.14)
    static let cyclingFill = Color(red: 0.06, green: 0.72, blue: 0.50)
    static let streetPillFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.12, green: 0.13, blue: 0.16, alpha: 0.95)
            : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.96)
    })
}

extension PlaceCategory {
    var markerTint: UIColor {
        switch self {
        case .restaurants: .systemOrange
        case .cafes: .systemBrown
        case .supermarkets: .systemGreen
        case .parking: .systemBlue
        case .fuel, .charging: .systemTeal
        case .hotels: .systemPurple
        case .shops: .systemIndigo
        case .pharmacies: .systemMint
        case .sights: .systemPink
        case .atms: .systemCyan
        case .hospitals: .systemRed
        case .transit: .systemBlue
        }
    }
}

enum NovaLayout {
    static let tap: CGFloat = 44
    static let gutter: CGFloat = 16
    static let spacing: CGFloat = 12
    static let radius: CGFloat = 16
    static let cardRadius: CGFloat = 22
    static let panelRadius: CGFloat = 30
    static let pillRadius: CGFloat = 999
}

@MainActor
enum NovaHaptics {
    static func selection(enabled: Bool = true) {
        guard enabled else { return }
        UISelectionFeedbackGenerator().selectionChanged()
    }

    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light, enabled: Bool = true) {
        guard enabled else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    static func success(enabled: Bool = true) {
        guard enabled else { return }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

enum NovaNoticeTone {
    case information, success, warning, critical

    var color: Color {
        switch self {
        case .information: NovaPalette.accent
        case .success: NovaPalette.positive
        case .warning: NovaPalette.warning
        case .critical: NovaPalette.critical
        }
    }
}

struct NovaNotice: View {
    let title: LocalizedStringKey
    let icon: String
    var tone: NovaNoticeTone = .information

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(tone.color)
                .accessibilityHidden(true)
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .novaGlassPill(interactive: false)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Nova 2.0 Liquid Glass Modifiers

private struct NovaGlassSheetModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    let topCornersOnly: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: radius,
            bottomLeadingRadius: topCornersOnly ? 0 : radius,
            bottomTrailingRadius: topCornersOnly ? 0 : radius,
            topTrailingRadius: radius,
            style: .continuous
        )
        if reduceTransparency || contrast == .increased {
            content
                .background(NovaPalette.panel, in: shape)
                .overlay(shape.strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
        } else if #available(iOS 26, *) {
            content
                .glassEffect(.regular, in: shape)
                .shadow(color: .black.opacity(scheme == .dark ? 0.36 : 0.12), radius: 20, y: -4)
        } else {
            content
                .background {
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(
                            shape.fill(
                                Color(uiColor: .systemBackground)
                                    .opacity(scheme == .dark ? 0.42 : 0.56)
                            )
                        )
                        .overlay(
                            shape.strokeBorder(NovaPalette.sheetHighlight, lineWidth: 0.75)
                        )
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.40 : 0.14), radius: 20, y: -4)
        }
    }
}

private struct NovaGlassPillModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    let interactive: Bool
    let tint: Color?

    func body(content: Content) -> some View {
        if reduceTransparency || contrast == .increased {
            content
                .background(NovaPalette.panel, in: Capsule())
                .overlay(Capsule().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
        } else if #available(iOS 26, *) {
            if interactive {
                content
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .overlay {
                        if let tint {
                            Capsule().fill(tint.opacity(0.14)).allowsHitTesting(false)
                        }
                    }
            } else {
                content
                    .glassEffect(.regular, in: Capsule())
                    .overlay {
                        if let tint {
                            Capsule().fill(tint.opacity(0.14)).allowsHitTesting(false)
                        }
                    }
            }
        } else {
            content
                .background {
                    Capsule()
                        .fill(.ultraThinMaterial)
                        .overlay(
                            Capsule().fill(
                                (tint ?? Color(uiColor: .systemBackground))
                                    .opacity(tint != nil ? 0.16 : (scheme == .dark ? 0.36 : 0.58))
                            )
                        )
                        .overlay(Capsule().strokeBorder(NovaPalette.sheetHighlight, lineWidth: 0.75))
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.34 : 0.12), radius: 10, y: 3)
        }
    }
}

private struct NovaGlassCircleModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    let size: CGFloat
    let interactive: Bool

    func body(content: Content) -> some View {
        let sized = content.frame(width: size, height: size)
        if reduceTransparency || contrast == .increased {
            sized
                .background(NovaPalette.panel, in: Circle())
                .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
        } else if #available(iOS 26, *) {
            if interactive {
                sized.glassEffect(.regular.interactive(), in: Circle())
            } else {
                sized.glassEffect(.regular, in: Circle())
            }
        } else {
            sized
                .background {
                    Circle()
                        .fill(.ultraThinMaterial)
                        .overlay(
                            Circle().fill(
                                Color(uiColor: .systemBackground)
                                    .opacity(scheme == .dark ? 0.38 : 0.62)
                            )
                        )
                        .overlay(Circle().strokeBorder(NovaPalette.sheetHighlight, lineWidth: 0.75))
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.34 : 0.12), radius: 9, y: 3)
        }
    }
}

private struct NovaGlassCardModifier: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    let radius: CGFloat
    let highlighted: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if reduceTransparency || contrast == .increased {
            content
                .background(NovaPalette.cardSolid, in: shape)
                .overlay(
                    shape.strokeBorder(highlighted ? NovaPalette.accent : NovaPalette.cardBorder,
                                       lineWidth: highlighted ? 2 : 1)
                )
        } else {
            content
                .background(NovaPalette.card, in: shape)
                .overlay(
                    shape.strokeBorder(
                        highlighted ? NovaPalette.accent : NovaPalette.cardBorder,
                        lineWidth: highlighted ? 2 : 0.75
                    )
                )
                .shadow(color: .black.opacity(scheme == .dark ? 0.26 : 0.07), radius: 10, y: 3)
        }
    }
}

private struct NovaSurface: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    let floatingControl: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if reduceTransparency || contrast == .increased {
            content
                .background(NovaPalette.panel, in: shape)
                .overlay(shape.strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
        } else if #available(iOS 26, *), floatingControl {
            content.glassEffect(.regular.interactive(), in: shape)
        } else if floatingControl {
            content
                .background(.ultraThinMaterial, in: shape)
                .overlay(
                    shape.fill(Color(uiColor: .systemBackground).opacity(scheme == .dark ? 0.34 : 0.50))
                        .allowsHitTesting(false)
                )
                .overlay(shape.strokeBorder(NovaPalette.sheetHighlight, lineWidth: 0.75))
                .shadow(color: .black.opacity(scheme == .dark ? 0.34 : 0.13), radius: 12, y: 4)
        } else {
            content
                .background(NovaPalette.card, in: shape)
                .overlay(shape.strokeBorder(NovaPalette.cardBorder, lineWidth: 0.75))
                .shadow(color: .black.opacity(scheme == .dark ? 0.28 : 0.08), radius: 10, y: 3)
        }
    }
}

extension View {
    func novaGlassSheet(topCornersOnly: Bool = true, radius: CGFloat = NovaLayout.panelRadius) -> some View {
        modifier(NovaGlassSheetModifier(topCornersOnly: topCornersOnly, radius: radius))
    }

    func novaGlassPill(interactive: Bool = true, tint: Color? = nil) -> some View {
        modifier(NovaGlassPillModifier(interactive: interactive, tint: tint))
    }

    func novaGlassCircle(size: CGFloat = NovaLayout.tap, interactive: Bool = true) -> some View {
        modifier(NovaGlassCircleModifier(size: size, interactive: interactive))
    }

    func novaGlassCard(radius: CGFloat = NovaLayout.cardRadius, highlighted: Bool = false) -> some View {
        modifier(NovaGlassCardModifier(radius: radius, highlighted: highlighted))
    }

    func novaSurface(floatingControl: Bool = false, radius: CGFloat = NovaLayout.panelRadius) -> some View {
        modifier(NovaSurface(floatingControl: floatingControl, radius: radius))
    }

    func novaHitTarget() -> some View {
        frame(minWidth: NovaLayout.tap, minHeight: NovaLayout.tap)
            .contentShape(Rectangle())
    }
}

struct NovaIconButton: View {
    let title: LocalizedStringKey
    let icon: String
    var tint: Color = .primary
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .novaHitTarget()
                .accessibilityHidden(true)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }
}

struct NovaPressButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .opacity(configuration.isPressed ? 0.92 : 1)
            .animation(reduceMotion ? nil : .snappy(duration: 0.16), value: configuration.isPressed)
    }
}
