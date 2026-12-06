import SwiftUI
import UIKit

enum NovaPalette {
    /// Primary brand accent: crisp luminous blue in dark navy night mode (#78AFFF),
    /// deep accessible royal blue in light mode (#1D4ED8).
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.471, green: 0.686, blue: 1.000, alpha: 1) // #78AFFF
            : UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1) // #1D4ED8
    })
    /// Filled primary button background.
    static let actionFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.471, green: 0.686, blue: 1.000, alpha: 1) // #78AFFF
            : UIColor(red: 0.114, green: 0.306, blue: 0.847, alpha: 1) // #1D4ED8
    })
    /// High-contrast foreground text/icon on `actionFill` (#071A34 dark ~8.1:1, #FFFFFF light ~6.7:1).
    static let actionForeground = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.027, green: 0.102, blue: 0.204, alpha: 1) // #071A34
            : UIColor.white
    })
    static let accentSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.302, green: 0.549, blue: 0.910, alpha: 1) // #4D8CE8
            : UIColor(red: 0.118, green: 0.251, blue: 0.686, alpha: 1) // #1E40AF
    })
    static let accentGradient = LinearGradient(
        colors: [actionFill, accentSecondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let positive = Color(uiColor: .systemGreen)
    static let warning = Color(uiColor: .systemOrange)
    static let critical = Color(uiColor: .systemRed)

    /// Root canvas surface (#0B1220 dark / #F4F7FB light).
    static let canvas = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.043, green: 0.071, blue: 0.125, alpha: 1) // #0B1220
            : UIColor(red: 0.957, green: 0.969, blue: 0.984, alpha: 1) // #F4F7FB
    })
    /// Primary panel surface (#121C2E dark / #FFFFFF light).
    static let panel = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.071, green: 0.110, blue: 0.180, alpha: 1) // #121C2E
            : UIColor.white
    })
    /// Elevated card surface (#1A263A dark / #F4F7FB light).
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.102, green: 0.149, blue: 0.227, alpha: 1) // #1A263A
            : UIColor(red: 0.957, green: 0.969, blue: 0.984, alpha: 1) // #F4F7FB
    })
    /// Opaque sheet / modal background (#121C2E dark / #FFFFFF light).
    static let cardSolid = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.071, green: 0.110, blue: 0.180, alpha: 1) // #121C2E
            : UIColor.white
    })
    /// Primary text role (#F3F7FF dark / #0F172A light).
    static let textPrimary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.953, green: 0.969, blue: 1.000, alpha: 1) // #F3F7FF
            : UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 1) // #0F172A
    })
    /// Secondary text role (#BAC7DB dark / #475569 light).
    static let textSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.729, green: 0.780, blue: 0.859, alpha: 1) // #BAC7DB
            : UIColor(red: 0.278, green: 0.333, blue: 0.412, alpha: 1) // #475569
    })
    static let cardBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.729, green: 0.780, blue: 0.859, alpha: 0.18)
            : UIColor(red: 0.059, green: 0.090, blue: 0.165, alpha: 0.09)
    })
    static let sheetHighlight = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.471, green: 0.686, blue: 1.000, alpha: 0.24)
            : UIColor.white.withAlphaComponent(0.82)
    })
    /// Input field / subtle pill fill (#22314A dark / #EBF1F8 light).
    static let inset = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.133, green: 0.192, blue: 0.290, alpha: 1) // #22314A
            : UIColor(red: 0.922, green: 0.945, blue: 0.973, alpha: 1) // #EBF1F8
    })

    static let route = UIColor(red: 0.04, green: 0.47, blue: 1.00, alpha: 1.0)
    static let routeCasing = UIColor(red: 0.01, green: 0.24, blue: 0.66, alpha: 0.56)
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

    static let startFill = actionFill
    static let startGradient = accentGradient
    static let destructiveGradient = LinearGradient(
        colors: [
            Color(red: 0.98, green: 0.25, blue: 0.24),
            Color(red: 0.84, green: 0.14, blue: 0.16)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let roadShieldYellow = Color(red: 0.99, green: 0.82, blue: 0.14)
    static let cyclingFill = Color(red: 0.06, green: 0.72, blue: 0.50)
    static let streetPillFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.071, green: 0.110, blue: 0.180, alpha: 0.96) // #121C2E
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

struct NovaPrimaryActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline.weight(.semibold))
            .foregroundStyle(isEnabled ? NovaPalette.actionForeground : Color.secondary)
            .padding(.horizontal, NovaLayout.gutter)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(isEnabled ? NovaPalette.actionFill : NovaPalette.inset,
                        in: RoundedRectangle(cornerRadius: NovaLayout.radius))
            .opacity(configuration.isPressed ? 0.78 : 1)
            .contentShape(Rectangle())
    }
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
        content
            .background(NovaPalette.cardSolid, in: shape)
            .overlay {
                shape.strokeBorder(contrast == .increased ? Color.secondary : NovaPalette.cardBorder,
                                   lineWidth: contrast == .increased ? 1.5 : 1)
                    .allowsHitTesting(false)
            }
            .shadow(color: .black.opacity(reduceTransparency ? 0 : (scheme == .dark ? 0.25 : 0.12)),
                    radius: 14, y: -3)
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
                                (tint ?? NovaPalette.cardSolid)
                                    .opacity(tint != nil ? 0.18 : (scheme == .dark ? 0.68 : 0.72))
                            )
                        )
                        .overlay(Capsule().strokeBorder(NovaPalette.sheetHighlight, lineWidth: 0.75))
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.36 : 0.12), radius: 10, y: 3)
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
                                NovaPalette.cardSolid
                                    .opacity(scheme == .dark ? 0.72 : 0.76)
                            )
                        )
                        .overlay(Circle().strokeBorder(NovaPalette.sheetHighlight, lineWidth: 0.75))
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.36 : 0.12), radius: 9, y: 3)
        }
    }
}

private struct NovaGlassCardModifier: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    let radius: CGFloat
    let highlighted: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let border: Color = highlighted ? NovaPalette.accent
            : contrast == .increased ? .secondary : NovaPalette.cardBorder
        content
            .background(NovaPalette.card, in: shape)
            .overlay {
                shape.strokeBorder(border, lineWidth: highlighted ? 2 : 1)
                    .allowsHitTesting(false)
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
                    shape.fill(NovaPalette.cardSolid.opacity(scheme == .dark ? 0.70 : 0.74))
                        .allowsHitTesting(false)
                )
                .overlay(shape.strokeBorder(NovaPalette.sheetHighlight, lineWidth: 0.75))
                .shadow(color: .black.opacity(scheme == .dark ? 0.36 : 0.13), radius: 12, y: 4)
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
