import FouleeDesignSystem
import SwiftUI

/// One line of the Réglages home: a tinted glyph, the setting's name, its
/// current value, and a chevron — the iOS Settings grammar in Foulée glass.
/// A label only: the caller wraps it in a `NavigationLink` or a `Button`.
struct SettingsRow: View {
    var icon: String
    var tint: Color
    var title: LocalizedStringResource
    var summary: String

    /// Greyed with the rest of a disabled section, as a `Toggle` is (#1315).
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .scaledSystemFont(size: 16, weight: .semibold)
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(tint.gradient, in: RoundedRectangle(cornerRadius: FouleeRadius.icon, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(FouleeFont.headline)
                    .foregroundStyle(.primary)
                Text(summary)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            Spacer(minLength: 0)
            Image(systemName: FouleeIcon.chevron)
                // swiftlint:disable:next system_text_style
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .opacity(isEnabled ? 1 : 0.45)
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        // The whole line is the hit area, not just its glyphs.
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

/// A Réglages row that opens one of its pages.
struct SettingsPageLink: View {
    let page: SettingsPage
    let summary: String

    var body: some View {
        NavigationLink(value: page) {
            SettingsRow(icon: page.icon, tint: page.tint, title: page.title, summary: summary)
        }
        .buttonStyle(.pressable)
    }
}
