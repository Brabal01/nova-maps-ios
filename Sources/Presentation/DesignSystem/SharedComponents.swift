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
