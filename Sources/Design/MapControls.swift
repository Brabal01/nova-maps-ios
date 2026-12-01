import SwiftUI
import UIKit

enum NovaPalette {
    static let accent = Color(uiColor: UIColor { traits in
        if traits.userInterfaceStyle == .dark {
            return UIColor(red: 0.41, green: 0.86, blue: 0.77, alpha: 1)
        }
        return UIColor(red: 0.02, green: 0.36, blue: 0.33, alpha: 1)
    })
}

enum PanelHeight: Int {
    case compact, middle, expanded

    var fraction: CGFloat {
        switch self {
        case .compact: 0
        case .middle: 0.31
        case .expanded: 0.59
        }
    }

    var description: LocalizedStringKey {
        switch self {
        case .compact: "Compact"
        case .middle: "Half height"
        case .expanded: "Expanded"
        }
    }

    func moved(_ step: Int) -> PanelHeight {
        PanelHeight(rawValue: min(Self.expanded.rawValue, max(Self.compact.rawValue, rawValue + step))) ?? self
    }
}

struct PanelHandle: View {
    let height: PanelHeight
    let onChange: (PanelHeight) -> Void

    var body: some View {
        Button {
            onChange(height == .expanded ? .compact : height.moved(1))
        } label: {
            Capsule()
                .fill(.secondary.opacity(0.55))
                .frame(width: 35, height: 5)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .simultaneousGesture(DragGesture(minimumDistance: 24).onEnded {
            if abs($0.translation.height) > abs($0.translation.width) {
                onChange(height.moved($0.translation.height < 0 ? 1 : -1))
            }
        })
        .accessibilityLabel("Map panel height")
        .accessibilityValue(Text(height.description))
        .accessibilityAdjustableAction {
            switch $0 {
            case .increment: onChange(height.moved(1))
            case .decrement: onChange(height.moved(-1))
            @unknown default: break
            }
        }
        .accessibilityIdentifier("panelHandle")
    }
}

struct MapControls: View {
    let heading: Double
    let pitched: Bool
    let tracking: TrackingMode
    let horizontal: Bool
    let onNorth: () -> Void
    let onPitch: () -> Void
    let onLayers: () -> Void
    let onTracking: (TrackingMode) -> Void

    var body: some View {
        let layout = horizontal ? AnyLayout(HStackLayout(spacing: 8)) : AnyLayout(VStackLayout(spacing: 8))
        layout {
            control("Orient north", action: onNorth) {
                Image(systemName: "location.north")
                    .rotationEffect(.degrees(-heading))
                    .accessibilityHidden(true)
            }

            control("Map layers", action: onLayers) {
                Image(systemName: "square.2.layers.3d").accessibilityHidden(true)
            }

            control(pitched ? "Switch to 2D" : "Switch to 3D", action: onPitch) {
                Text(pitched ? "2D" : "3D").font(.caption.weight(.bold)).accessibilityHidden(true)
            }

            Menu {
                Button("Follow my location", systemImage: "location.fill") { onTracking(.position) }
                Button("Follow compass heading", systemImage: "location.north.line") { onTracking(.compass) }
                Button("Follow direction of travel", systemImage: "location.north.line.fill") { onTracking(.course) }
                if tracking != .off {
                    Button("Stop following", systemImage: "location.slash") { onTracking(.off) }
                }
            } label: {
                Image(systemName: tracking == .off ? "location" : "location.fill")
                    .foregroundStyle(NovaPalette.accent)
                    .frame(width: 48, height: 48)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
            } primaryAction: {
                onTracking(tracking == .off ? .position : .off)
            }
            .accessibilityLabel("Current location")
            .accessibilityValue(Text(LocalizedStringKey(tracking == .off ? "Following off" : "Following on")))
        }
        .font(.body.weight(.semibold))
    }

    private func control<Label: View>(_ title: LocalizedStringKey, action: @escaping () -> Void,
                                     @ViewBuilder label: () -> Label) -> some View {
        Button(action: action) {
            label()
                .foregroundStyle(NovaPalette.accent)
                .frame(width: 48, height: 48)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(title))
    }
}
