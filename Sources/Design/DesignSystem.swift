import SwiftUI
import UIKit

enum NovaPalette {
    // MARK: - Core Semantic Tokens (Light & Dark Reference Palettes)

    /// Root canvas surface (#F8F7FC light / #0A1327 dark).
    static let canvas = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.039, green: 0.075, blue: 0.153, alpha: 1) // #0A1327
            : UIColor(red: 0.973, green: 0.969, blue: 0.988, alpha: 1) // #F8F7FC
    })

    /// Primary panel surface (#FFFFFF light / #14233F dark).
    static let panel = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.078, green: 0.137, blue: 0.247, alpha: 1) // #14233F
            : UIColor.white
    })

    /// Dark-mode panel gradient bottom tint (#FFFFFF light / #202855 dark).
    static let panelGradientEnd = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.125, green: 0.157, blue: 0.333, alpha: 1) // #202855
            : UIColor.white
    })

    /// Inner card surface (#F0F2FC light / #192C4A dark).
    static let card = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.098, green: 0.173, blue: 0.290, alpha: 1) // #192C4A
            : UIColor(red: 0.941, green: 0.949, blue: 0.988, alpha: 1) // #F0F2FC
    })

    /// Elevated inner card surface (#FFFFFF light / #203654 dark).
    static let cardElevated = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.125, green: 0.212, blue: 0.329, alpha: 1) // #203654
            : UIColor.white
    })

    /// Opaque sheet / modal background (#FFFFFF light / #14233F dark).
    static let cardSolid = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.078, green: 0.137, blue: 0.247, alpha: 1) // #14233F
            : UIColor.white
    })

    /// Primary text role (#10132D light / #F5F7FF dark).
    static let textPrimary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.961, green: 0.969, blue: 1.000, alpha: 1) // #F5F7FF
            : UIColor(red: 0.063, green: 0.075, blue: 0.176, alpha: 1) // #10132D
    })

    /// Secondary text role (#505477 light / #B7C7E4 dark).
    static let textSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.718, green: 0.780, blue: 0.894, alpha: 1) // #B7C7E4
            : UIColor(red: 0.314, green: 0.329, blue: 0.467, alpha: 1) // #505477
    })

    /// Brand primary accent (#0648F6 light / #40DAF7 dark).
    static let accent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.251, green: 0.855, blue: 0.969, alpha: 1) // #40DAF7
            : UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 1) // #0648F6
    })

    /// Secondary violet accent (#5430EB light / #9D8AF8 dark).
    static let accentViolet = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.616, green: 0.541, blue: 0.973, alpha: 1) // #9D8AF8
            : UIColor(red: 0.329, green: 0.188, blue: 0.922, alpha: 1) // #5430EB
    })

    /// Filled primary button solid fallback (#0648F6 light / #0051D9 dark).
    static let actionFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.000, green: 0.318, blue: 0.851, alpha: 1) // #0051D9
            : UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 1) // #0648F6
    })

    /// High-contrast white foreground on the primary blue-violet gradient in both light and dark modes.
    static let actionForeground = Color.white

    static let accentSecondary = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.286, green: 0.157, blue: 0.804, alpha: 1) // #4928CD
            : UIColor(red: 0.329, green: 0.188, blue: 0.922, alpha: 1) // #5430EB
    })

    /// Primary blue-to-violet gradient fill for Start CTA, active search field, and driving maneuver card.
    static func primaryFillGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color(red: 0.000, green: 0.427, blue: 0.667), // #006DAA
                    Color(red: 0.000, green: 0.318, blue: 0.851), // #0051D9
                    Color(red: 0.286, green: 0.157, blue: 0.804)  // #4928CD
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            return LinearGradient(
                colors: [
                    Color(red: 0.000, green: 0.392, blue: 0.867), // #0064DD
                    Color(red: 0.024, green: 0.282, blue: 0.965), // #0648F6
                    Color(red: 0.329, green: 0.188, blue: 0.922)  // #5430EB
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }

    static let accentGradient = LinearGradient(
        colors: [
            Color(red: 0.000, green: 0.392, blue: 0.867),
            Color(red: 0.024, green: 0.282, blue: 0.965),
            Color(red: 0.329, green: 0.188, blue: 0.922)
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    // MARK: - Mint Active Context (Transit, Dark Switches, Dark Place Detail CTA)

    /// Mint accent for text/icons (#007D65 light / #32F5D0 dark).
    static let mintAccent = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.196, green: 0.961, blue: 0.816, alpha: 1) // #32F5D0
            : UIColor(red: 0.000, green: 0.490, blue: 0.396, alpha: 1) // #007D65
    })

    /// Mint surface fill (#C9FAEA light / #32F5D0 dark).
    static let mintSurface = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.196, green: 0.961, blue: 0.816, alpha: 1) // #32F5D0
            : UIColor(red: 0.788, green: 0.980, blue: 0.918, alpha: 1) // #C9FAEA
    })

    /// Mint secondary bright green-mint (#36EE9D).
    static let mintBright = Color(red: 0.212, green: 0.933, blue: 0.616) // #36EE9D

    /// High-contrast dark ink on solid mint fills (#071B29).
    static let mintOnFill = Color(red: 0.027, green: 0.106, blue: 0.161) // #071B29

    static let mintGradient = LinearGradient(
        colors: [
            Color(red: 0.420, green: 0.969, blue: 0.725), // luminous mint-green
            Color(red: 0.196, green: 0.961, blue: 0.816), // #32F5D0
            Color(red: 0.251, green: 0.855, blue: 0.969)  // #40DAF7
        ],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// Transit top banner gradient matching reference 04 (teal-navy in dark, deep readable teal in light).
    static func transitBannerGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color(red: 0.039, green: 0.302, blue: 0.420),
                    Color(red: 0.016, green: 0.435, blue: 0.471),
                    Color(red: 0.020, green: 0.569, blue: 0.510)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        } else {
            return LinearGradient(
                colors: [
                    Color(red: 0.000, green: 0.412, blue: 0.380),
                    Color(red: 0.000, green: 0.490, blue: 0.396)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
        }
    }

    // MARK: - Favorite Pink, Cyan Edge, Alternatives & Status

    /// Favorite heart/star and destination pin (#E80070 light / #FF68B2 dark).
    static let favoritePink = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1.000, green: 0.408, blue: 0.698, alpha: 1) // #FF68B2
            : UIColor(red: 0.910, green: 0.000, blue: 0.439, alpha: 1) // #E80070
    })

    /// Cyan luminous edge highlight for dark-mode active elements (#40DAF7).
    static let cyanEdge = Color(red: 0.251, green: 0.855, blue: 0.969)

    /// Subtle dark panel gradient (#152742 -> #202855).
    static func panelBackgroundGradient(for scheme: ColorScheme) -> LinearGradient {
        if scheme == .dark {
            return LinearGradient(
                colors: [
                    Color(red: 0.082, green: 0.153, blue: 0.259), // #152742
                    Color(red: 0.098, green: 0.157, blue: 0.294),
                    Color(red: 0.125, green: 0.157, blue: 0.333)  // #202855
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else {
            return LinearGradient(
                colors: [Color.white, Color.white],
                startPoint: .top,
                endPoint: .bottom
            )
        }
    }

    static let positive = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.196, green: 0.961, blue: 0.816, alpha: 1) // #32F5D0
            : UIColor(red: 0.000, green: 0.490, blue: 0.396, alpha: 1) // #007D65
    })
    static let warning = Color(uiColor: .systemOrange)
    static let critical = Color(uiColor: .systemRed)

    static let cardBorder = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.435, green: 0.659, blue: 0.910, alpha: 0.26)
            : UIColor(red: 0.067, green: 0.082, blue: 0.176, alpha: 0.09)
    })

    static let sheetHighlight = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.251, green: 0.855, blue: 0.969, alpha: 0.32) // cyan-tinted dark sheet top edge
            : UIColor.white.withAlphaComponent(0.90)
    })

    /// Input field / subtle pill fill (#F0F2FC light / #203654 dark).
    static let inset = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.125, green: 0.212, blue: 0.329, alpha: 1) // #203654
            : UIColor(red: 0.941, green: 0.949, blue: 0.988, alpha: 1) // #F0F2FC
    })

    /// Active route polyline color: saturated blue in light, bright cyan (#24D8FA) in dark.
    static let route = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.141, green: 0.847, blue: 0.980, alpha: 1.0) // #24D8FA
            : UIColor(red: 0.024, green: 0.282, blue: 0.965, alpha: 1.0) // #0648F6
    }

    static let routeCasing = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.722, green: 0.957, blue: 1.000, alpha: 0.80) // pale cyan glow casing
            : UIColor(red: 0.008, green: 0.184, blue: 0.659, alpha: 0.56)
    }

    /// Alternative route color: muted lavender (#7A70DC light / #B2A6FF dark).
    static let alternative = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.698, green: 0.651, blue: 1.000, alpha: 0.82) // #B2A6FF
            : UIColor(red: 0.478, green: 0.439, blue: 0.863, alpha: 0.78) // #7A70DC
    }

    static let alternativeCasing = UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.059, green: 0.106, blue: 0.204, alpha: 0.55)
            : UIColor.white.withAlphaComponent(0.75)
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
            ? UIColor(red: 0.082, green: 0.153, blue: 0.259, alpha: 0.96) // #152742
            : UIColor(red: 1.0, green: 1.0, blue: 1.0, alpha: 0.96)
    })

    /// Lane guidance strip background matching references 03 and 08.
    static func laneStripFill(for scheme: ColorScheme) -> Color {
        scheme == .dark
            ? Color(red: 0.063, green: 0.125, blue: 0.235) // deep navy
            : Color(red: 0.145, green: 0.220, blue: 0.435) // crisp dark slate-blue
    }
}

/// Deterministic WCAG 2.1 contrast calculation for Aurora Design System token verification.
enum AuroraContrast {
    static func relativeLuminance(red: Double, green: Double, blue: Double) -> Double {
        func linearize(_ channel: Double) -> Double {
            let clamped = min(1, max(0, channel))
            return clamped <= 0.03928 ? clamped / 12.92 : pow((clamped + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linearize(red) + 0.7152 * linearize(green) + 0.0722 * linearize(blue)
    }

    static func ratio(foreground: UIColor, background: UIColor, style: UIUserInterfaceStyle) -> Double {
        let traits = UITraitCollection(userInterfaceStyle: style)
        let fg = foreground.resolvedColor(with: traits)
        let bg = background.resolvedColor(with: traits)
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        fg.getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        bg.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let l1 = relativeLuminance(red: Double(r1), green: Double(g1), blue: Double(b1))
        let l2 = relativeLuminance(red: Double(r2), green: Double(g2), blue: Double(b2))
        let lighter = max(l1, l2)
        let darker = min(l1, l2)
        return (lighter + 0.05) / (darker + 0.05)
    }
}

extension PlaceCategory {
    var markerTint: UIColor {
        switch self {
        case .restaurants: UIColor(red: 0.96, green: 0.47, blue: 0.10, alpha: 1) // vivid orange
        case .cafes: UIColor(red: 0.94, green: 0.50, blue: 0.13, alpha: 1)       // warm coffee orange
        case .supermarkets: UIColor(red: 0.13, green: 0.67, blue: 0.36, alpha: 1)
        case .parking: UIColor(red: 0.12, green: 0.42, blue: 0.95, alpha: 1)
        case .fuel, .charging: UIColor(red: 0.05, green: 0.56, blue: 0.82, alpha: 1)
        case .hotels: UIColor(red: 0.91, green: 0.18, blue: 0.48, alpha: 1)      // rose-pink
        case .shops: UIColor(red: 0.56, green: 0.24, blue: 0.92, alpha: 1)       // violet
        case .pharmacies: UIColor(red: 0.00, green: 0.62, blue: 0.50, alpha: 1)
        case .sights: UIColor(red: 0.58, green: 0.26, blue: 0.86, alpha: 1)      // purple
        case .atms: UIColor(red: 0.08, green: 0.64, blue: 0.82, alpha: 1)
        case .hospitals: .systemRed
        case .transit: UIColor(red: 0.10, green: 0.44, blue: 0.94, alpha: 1)
        }
    }
}

enum NovaLayout {
    static let tap: CGFloat = 44
    static let gutter: CGFloat = 14
    static let spacing: CGFloat = 12
    static let radius: CGFloat = 18
    static let cardRadius: CGFloat = 20
    static let panelRadius: CGFloat = 28
    static let pillRadius: CGFloat = 999
}

struct NovaPrimaryActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme
    var capsule: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: capsule ? 27 : NovaLayout.radius, style: .continuous)
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(isEnabled ? NovaPalette.actionForeground : Color.secondary)
            .padding(.horizontal, NovaLayout.gutter)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                if isEnabled {
                    shape.fill(NovaPalette.primaryFillGradient(for: scheme))
                } else {
                    shape.fill(NovaPalette.inset)
                }
            }
            .overlay {
                if isEnabled && scheme == .dark {
                    shape.strokeBorder(NovaPalette.cyanEdge.opacity(0.45), lineWidth: 1)
                }
            }
            .shadow(color: isEnabled ? Color(red: 0.024, green: 0.282, blue: 0.965).opacity(scheme == .dark ? 0.36 : 0.24) : .clear,
                    radius: 12, y: 4)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .contentShape(shape)
    }
}

/// Adaptive Place Detail primary CTA: luminous mint with dark ink in dark mode (Ref 06),
/// vivid blue-violet gradient with white ink in light mode.
struct NovaMintActionStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.colorScheme) private var scheme

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        configuration.label
            .font(.headline.weight(.bold))
            .foregroundStyle(
                isEnabled
                    ? (scheme == .dark ? NovaPalette.mintOnFill : Color.white)
                    : Color.secondary
            )
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background {
                if isEnabled {
                    if scheme == .dark {
                        shape.fill(NovaPalette.mintGradient)
                    } else {
                        shape.fill(NovaPalette.primaryFillGradient(for: scheme))
                    }
                } else {
                    shape.fill(NovaPalette.inset)
                }
            }
            .shadow(color: isEnabled && scheme == .dark ? NovaPalette.mintAccent.opacity(0.30) : .clear,
                    radius: 10, y: 3)
            .opacity(configuration.isPressed ? 0.82 : 1)
            .contentShape(shape)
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
                .foregroundStyle(NovaPalette.textPrimary)
                .lineLimit(2)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 8)
        .novaGlassPill(interactive: false)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Nova 3.0 Surface Modifiers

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
            .background {
                if reduceTransparency || contrast == .increased {
                    shape.fill(NovaPalette.cardSolid)
                } else {
                    shape.fill(NovaPalette.panelBackgroundGradient(for: scheme))
                }
            }
            .overlay {
                if contrast == .increased {
                    shape.strokeBorder(Color.secondary, lineWidth: 1.5)
                        .allowsHitTesting(false)
                } else if scheme == .dark {
                    shape.strokeBorder(
                        LinearGradient(
                            colors: [
                                NovaPalette.cyanEdge.opacity(0.45),
                                NovaPalette.accentViolet.opacity(0.28),
                                NovaPalette.cardBorder
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
                    .allowsHitTesting(false)
                } else {
                    shape.strokeBorder(NovaPalette.cardBorder, lineWidth: 0.75)
                        .allowsHitTesting(false)
                }
            }
            .shadow(color: .black.opacity(reduceTransparency ? 0 : (scheme == .dark ? 0.42 : 0.12)),
                    radius: 16, y: -4)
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
                .overlay(Capsule().strokeBorder(contrast == .increased ? Color.secondary : NovaPalette.cardBorder, lineWidth: 1))
        } else {
            content
                .background {
                    Capsule()
                        .fill(scheme == .dark ? NovaPalette.panel.opacity(0.92) : Color.white.opacity(0.95))
                        .overlay {
                            if let tint {
                                Capsule().fill(tint.opacity(0.16)).allowsHitTesting(false)
                            }
                        }
                        .overlay(
                            Capsule().strokeBorder(
                                scheme == .dark ? NovaPalette.cyanEdge.opacity(0.32) : NovaPalette.cardBorder,
                                lineWidth: 1
                            )
                        )
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.38 : 0.10), radius: 10, y: 3)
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
                .overlay(Circle().strokeBorder(contrast == .increased ? Color.secondary : NovaPalette.cardBorder, lineWidth: 1.25))
        } else {
            sized
                .background {
                    Circle()
                        .fill(scheme == .dark ? NovaPalette.panel.opacity(0.92) : Color.white.opacity(0.96))
                        .overlay(
                            Circle().strokeBorder(
                                scheme == .dark ? NovaPalette.cyanEdge.opacity(0.38) : NovaPalette.cardBorder,
                                lineWidth: 1
                            )
                        )
                }
                .shadow(color: .black.opacity(scheme == .dark ? 0.42 : 0.14), radius: 10, y: 3)
        }
    }
}

private struct NovaGlassCardModifier: ViewModifier {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var scheme
    let radius: CGFloat
    let highlighted: Bool

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let border: Color = highlighted
            ? (scheme == .dark ? NovaPalette.cyanEdge : NovaPalette.accent)
            : (contrast == .increased ? .secondary : NovaPalette.cardBorder)
        content
            .background {
                if highlighted {
                    shape.fill(
                        scheme == .dark
                            ? NovaPalette.cardElevated
                            : Color(red: 0.925, green: 0.953, blue: 1.000)
                    )
                } else {
                    shape.fill(NovaPalette.card)
                }
            }
            .overlay {
                shape.strokeBorder(border, lineWidth: highlighted ? 1.75 : 1)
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
                .overlay(shape.strokeBorder(contrast == .increased ? Color.secondary : NovaPalette.cardBorder, lineWidth: 1.25))
        } else if floatingControl {
            content
                .background(scheme == .dark ? NovaPalette.panel.opacity(0.92) : Color.white.opacity(0.96), in: shape)
                .overlay(shape.strokeBorder(scheme == .dark ? NovaPalette.cyanEdge.opacity(0.35) : NovaPalette.cardBorder, lineWidth: 1))
                .shadow(color: .black.opacity(scheme == .dark ? 0.40 : 0.13), radius: 12, y: 4)
        } else {
            content
                .background(NovaPalette.card, in: shape)
                .overlay(shape.strokeBorder(NovaPalette.cardBorder, lineWidth: 0.85))
                .shadow(color: .black.opacity(scheme == .dark ? 0.30 : 0.08), radius: 10, y: 3)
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
