import SwiftUI

/// Dedicated Free Drive bottom bar: no empty ETA or fake turn instructions, foreground-only.
@MainActor
struct FreeDriveBottomBar: View {
    let currentRoadTitle: String?
    let onFindDestination: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "steeringwheel")
                .font(.body.weight(.bold))
                .foregroundStyle(NovaPalette.actionForeground)
                .frame(width: 34, height: 34)
                .background(NovaPalette.actionFill, in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 1) {
                Text("Free Drive")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .accessibilityIdentifier("freeDriveTitle")
                if let currentRoadTitle {
                    Text(currentRoadTitle)
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 4)

            Button(action: onFindDestination) {
                Text("Find a destination")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(NovaPalette.actionForeground)
                    .padding(.horizontal, 12)
                    .frame(minHeight: NovaLayout.tap)
                    .background(NovaPalette.actionFill, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("freeDriveNavigate")
        }
    }
}

/// Compact mode context pill for Walking and Cycling guidance (distinct from automotive HUD).
@MainActor
struct ModeGuidanceBadge: View {
    let mode: RouteMode
    let gpsDegraded: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: mode == .walking ? "figure.walk" : "bicycle")
                .font(.caption.weight(.bold))
                .foregroundStyle(mode == .cycling ? NovaPalette.cyclingFill : NovaPalette.accent)
            Text(mode.title)
                .font(.caption.weight(.bold))
                .foregroundStyle(NovaPalette.textPrimary)
            if gpsDegraded {
                Text("·")
                    .foregroundStyle(NovaPalette.textSecondary)
                Image(systemName: "location.slash")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(NovaPalette.warning)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .novaGlassPill(interactive: false)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("modeGuidanceBadge")
    }
}
