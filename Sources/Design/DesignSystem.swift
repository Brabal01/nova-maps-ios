import SwiftUI
import UIKit

enum NovaPalette {
    static let accent = Color(uiColor: .systemBlue)
    static let positive = Color(uiColor: .systemGreen)
    static let warning = Color(uiColor: .systemOrange)
    static let critical = Color(uiColor: .systemRed)
    static let panel = Color(uiColor: .secondarySystemGroupedBackground)
    static let card = Color(uiColor: .systemBackground)
    static let inset = Color(uiColor: .tertiarySystemFill)
    static let signFill = Color(red: 0.06, green: 0.34, blue: 0.25)
    static let route = UIColor.systemBlue
    static let alternative = UIColor.systemGray
    static let traveled = UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemGray2 : .systemGray
    }

    // Apple Maps–inspired vibrant green GO / Start action with crisp white contrast.
    static let startFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.49, blue: 0.32, alpha: 1)
            : UIColor(red: 0.15, green: 0.45, blue: 0.30, alpha: 1)
    })

    // High-contrast dark maneuver HUD inspired by Apple Maps.
    static let guidanceFill = Color(uiColor: UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 0.96))
    static let guidanceSecondaryFill = Color(uiColor: UIColor(red: 0.20, green: 0.20, blue: 0.22, alpha: 0.96))
    static let roadShieldYellow = Color(red: 0.98, green: 0.80, blue: 0.14)
}

extension PlaceCategory {
    var markerTint: UIColor {
        switch self {
        case .restaurants: .systemOrange
        case .cafes: .systemBrown
        case .parking: .systemBlue
        case .fuel, .charging: .systemTeal
        case .hotels: .systemPurple
        case .shops: .systemIndigo
        case .hospitals: .systemRed
        case .transit: .systemBlue
        }
    }
}

enum NovaLayout {
    static let tap: CGFloat = 44
    static let gutter: CGFloat = 16
    static let spacing: CGFloat = 12
    static let radius: CGFloat = 14
    static let panelRadius: CGFloat = 20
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
        Label {
            Text(title).foregroundStyle(.primary)
        } icon: {
            Image(systemName: icon).foregroundStyle(tone.color)
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(NovaPalette.inset, in: RoundedRectangle(cornerRadius: NovaLayout.radius))
        .accessibilityElement(children: .combine)
    }
}

private struct NovaSurface: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    let floatingControl: Bool
    let radius: CGFloat

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        if reduceTransparency || contrast == .increased {
            content.background(NovaPalette.panel, in: shape)
        } else if #available(iOS 26, *), floatingControl {
            content.glassEffect(.regular.interactive(), in: shape)
        } else if floatingControl {
            content.background(.regularMaterial, in: shape)
                .shadow(color: .black.opacity(0.12), radius: 8, y: 3)
        } else {
            content.background(NovaPalette.panel, in: shape)
                .shadow(color: .black.opacity(0.09), radius: 10, y: 3)
        }
    }
}

extension View {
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

/// A tall instruction or accessibility font can scroll without reserving that height for a short message.
struct NovaFittingPanel<Content: View>: View {
    let maximumHeight: CGFloat
    @ViewBuilder let content: () -> Content
    @State private var contentHeight: CGFloat?

    var body: some View {
        ScrollView {
            content()
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(contentHeight ?? maximumHeight, maximumHeight))
    }
}
