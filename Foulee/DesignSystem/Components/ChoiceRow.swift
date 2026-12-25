import FouleeDesignSystem
import SwiftUI

/// One tappable glass row: the sports of « Autre sport » (#743), and the
/// favourite sports of Réglages and the onboarding (#835). A selected row
/// carries a check, a ring and the selected trait.
struct ChoiceRow: View {
    var title: Text
    var subtitle: Text?
    var systemIcon: String
    var isSelected: Bool
    /// « Bêta » after the title (#1666). VoiceOver reads it as part of the row.
    var isBeta = false
    var select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 14) {
                icon
                VStack(alignment: .leading, spacing: 2) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        title
                            .font(FouleeFont.headline)
                            .foregroundStyle(Color.primary)
                        if isBeta { BetaBadge() }
                    }
                    if let subtitle {
                        subtitle
                            .font(FouleeFont.footnote)
                            .foregroundStyle(FouleeColor.secondaryText)
                    }
                }
                Spacer()
                Image(systemName: FouleeIcon.check)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(FouleeColor.accentMid)
                    .opacity(isSelected ? 1 : 0)
                    // The selected trait says it.
                    .accessibilityHidden(true)
            }
            .padding(14)
            .fouleeGlass(cornerRadius: FouleeRadius.inner)
            .overlay {
                RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous)
                    .stroke(FouleeColor.accentMid.opacity(isSelected ? 0.8 : 0), lineWidth: 2)
            }
        }
        .buttonStyle(.pressable)
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }

    private var icon: some View {
        RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous)
            .fill(
                isSelected
                    ? AnyShapeStyle(FouleeColor.accentGradient)
                    : AnyShapeStyle(FouleeColor.accentMid.opacity(0.15))
            )
            .frame(width: 40, height: 40)
            .overlay {
                Image(systemName: systemIcon)
                    .font(.system(size: 20))
                    .foregroundStyle(isSelected ? AnyShapeStyle(FouleeColor.onAccent) : AnyShapeStyle(FouleeColor.accentMid))
            }
            .accessibilityHidden(true)
    }
}
