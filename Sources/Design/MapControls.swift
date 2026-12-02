import SwiftUI

enum PanelHeight: Int, Equatable {
    case compact, middle, expanded

    var description: LocalizedStringKey {
        switch self {
        case .compact: "Compact"
        case .middle: "Half height"
        case .expanded: "Expanded"
        }
    }

    func contentHeight(in available: CGFloat, editing: Bool, results: Bool = false) -> CGFloat {
        // Account for panel header and safe keyboard headroom so scroll content never clips behind keyboard.
        let safeAvailable = max(120, available - 110)
        switch self {
        case .compact: return 0
        case .middle: return results ? min(safeAvailable * 0.32, 230) : min(safeAvailable * 0.44, 310)
        case .expanded: return editing ? min(safeAvailable * 0.72, 360) : min(safeAvailable * 0.68, 520)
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
                .frame(width: 34, height: 4)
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
    let compassRelevant: Bool
    let onNorth: () -> Void
    let onPitch: () -> Void
    let onLayers: () -> Void
    let onTracking: (TrackingMode) -> Void

    var body: some View {
        let layout = horizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
        layout {
            if compassRelevant {
                Button(action: onNorth) {
                    Image(systemName: "location.north")
                        .rotationEffect(.degrees(-heading))
                        .novaHitTarget()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Orient north")
            }
            Menu {
                Button("Map layers", systemImage: "square.2.layers.3d", action: onLayers)
                Button(LocalizedStringKey(pitched ? "Switch to 2D" : "Switch to 3D"),
                       systemImage: pitched ? "map" : "view.3d", action: onPitch)
                Button("Follow compass heading", systemImage: "location.north.line") { onTracking(.compass) }
                Button("Follow direction of travel", systemImage: "location.north.line.fill") { onTracking(.course) }
            } label: {
                Image(systemName: "square.3.layers.3d").foregroundStyle(.primary).novaHitTarget()
            }
            .accessibilityLabel("Map controls")

            NovaIconButton(title: "Current location", icon: tracking == .off ? "location" : "location.fill",
                           tint: tracking == .off ? .primary : NovaPalette.accent) {
                onTracking(tracking == .off ? .position : .off)
            }
            .accessibilityValue(Text(LocalizedStringKey(tracking == .off ? "Following off" : "Following on")))
        }
        .font(.body.weight(.semibold))
        .novaSurface(floatingControl: true, radius: 24)
    }
}
