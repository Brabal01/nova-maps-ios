import SwiftUI

/// Shared presentation header with >=44 pt Back/Close affordance and consistent typography.
@MainActor
struct NovaPanelHeader: View {
    let title: LocalizedStringKey
    var subtitle: String? = nil
    var backTitle: LocalizedStringKey = "Back"
    var backIcon: String = "chevron.left"
    var backIdentifier: String = "panelBackButton"
    let onBack: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Button(action: onBack) {
                Image(systemName: backIcon)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .frame(width: NovaLayout.tap, height: NovaLayout.tap)
                    .background(NovaPalette.card, in: Circle())
                    .overlay(Circle().strokeBorder(NovaPalette.cardBorder, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(backTitle))
            .accessibilityIdentifier(backIdentifier)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                if let subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(NovaPalette.textSecondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// Typed status banner for loading, empty, offline, stale, throttled or permission states.
@MainActor
struct NovaStatusBanner: View {
    let title: LocalizedStringKey
    var detail: LocalizedStringKey? = nil
    let icon: String
    var tone: NovaNoticeTone = .information
    var actionTitle: LocalizedStringKey? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(tone.color)
                .frame(width: 28, height: 28)
                .background(tone.color.opacity(0.15), in: Circle())
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(NovaPalette.textPrimary)
                if let detail {
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(NovaPalette.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(NovaPalette.actionForeground)
                        .padding(.horizontal, 12)
                        .frame(minHeight: 36)
                        .background(NovaPalette.actionFill, in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .novaGlassCard(radius: 16)
    }
}

/// Stable-height loading placeholder row for search and transit panels.
/// Respects Reduce Motion and provides a clear VoiceOver status without shifting layout.
@MainActor
struct NovaSkeletonRow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var height: CGFloat = 68

    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(NovaPalette.inset)
                .frame(width: 44, height: 44)
            VStack(alignment: .leading, spacing: 8) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(NovaPalette.inset)
                    .frame(maxWidth: 180, minHeight: 14, maxHeight: 14)
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(NovaPalette.inset.opacity(0.75))
                    .frame(maxWidth: 120, minHeight: 11, maxHeight: 11)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: height, maxHeight: height, alignment: .leading)
        .novaGlassCard(radius: 16)
        .opacity(reduceMotion ? 0.92 : 0.85)
        .accessibilityHidden(true)
    }
}

/// Optional, non-blocking Aurora quick guide introducing map controls, panels, transit, and privacy.
@MainActor
struct AuroraQuickGuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    VStack(alignment: .leading, spacing: 6) {
                        NovaBrandHeader()
                        Text("Explore maps, public transit, walking, cycling, and driving with clear local controls.")
                            .font(.subheadline)
                            .foregroundStyle(NovaPalette.textSecondary)
                    }
                    .padding(.bottom, 4)

                    guideItem(
                        icon: "hand.draw.fill",
                        tint: NovaPalette.accent,
                        title: "Continuous map panels",
                        detail: "Drag the bottom sheet to any height and release it where you want it to stay."
                    )
                    guideItem(
                        icon: "location.north.fill",
                        tint: NovaPalette.accentViolet,
                        title: "Driving, walking, cycling & transit",
                        detail: "Switch travel modes right above the map panel, compare alternatives, and inspect live or scheduled departures."
                    )
                    guideItem(
                        icon: "camera.fill",
                        tint: NovaPalette.warning,
                        title: "Independent radar map layer",
                        detail: "Enable mapped cameras in Map layers whenever you want, separately from audio warnings."
                    )
                    guideItem(
                        icon: "lock.shield.fill",
                        tint: NovaPalette.positive,
                        title: "Saved locally on this device",
                        detail: "Your favorites, collections, routes, and settings stay local with backup and export support."
                    )
                }
                .padding(NovaLayout.gutter)
            }
            .background(NovaPalette.canvas.ignoresSafeArea())
            .navigationTitle("Quick guide")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationBackground(NovaPalette.cardSolid)
    }

    private func guideItem(icon: String, tint: Color, title: LocalizedStringKey, detail: LocalizedStringKey) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(NovaPalette.textPrimary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(NovaPalette.textSecondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .novaGlassCard(radius: 16)
    }
}
