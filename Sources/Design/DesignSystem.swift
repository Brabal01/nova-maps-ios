import SwiftUI
import UIKit

enum NovaPalette {
    static let accent = Color(uiColor: .systemBlue)
    static let positive = Color(uiColor: .systemGreen)
    static let warning = Color(uiColor: .systemOrange)
    static let critical = Color(uiColor: .systemRed)
    static let panel = Color(uiColor: .systemBackground)
    static let inset = Color(uiColor: .secondarySystemBackground)
    static let route = UIColor.systemBlue
    static let alternative = UIColor.systemGray
    static let traveled = UIColor { traits in
        traits.userInterfaceStyle == .dark ? .systemGray2 : .systemGray
    }

    // A filled action needs white label contrast in both appearances.
    static let startFill = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 0.13, green: 0.41, blue: 0.27, alpha: 1)
            : UIColor(red: 0.08, green: 0.38, blue: 0.21, alpha: 1)
    })
}

enum NovaLayout {
    static let tap: CGFloat = 44
    static let gutter: CGFloat = 16
    static let spacing: CGFloat = 12
    static let radius: CGFloat = 15
    static let panelRadius: CGFloat = 26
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
                .overlay { shape.strokeBorder(.primary.opacity(0.18)).allowsHitTesting(false).accessibilityHidden(true) }
        } else if #available(iOS 26, *), floatingControl {
            content.glassEffect(.regular.interactive(), in: shape)
        } else if floatingControl {
            content.background(.regularMaterial, in: shape)
                .overlay { shape.strokeBorder(.primary.opacity(0.10)).allowsHitTesting(false).accessibilityHidden(true) }
                .shadow(color: .black.opacity(0.10), radius: 8, y: 3)
        } else {
            content.background(NovaPalette.panel, in: shape)
                .overlay { shape.strokeBorder(.primary.opacity(0.10)).allowsHitTesting(false).accessibilityHidden(true) }
                .shadow(color: .black.opacity(0.10), radius: 12, y: 4)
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
