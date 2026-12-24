import FouleeDesignSystem
import SwiftUI

/// A Réglages switch: its title, and one line saying what it changes. Green,
/// or the colour of the page it sits on (the water's).
struct SettingsToggle: View {
    let title: LocalizedStringResource
    let detail: LocalizedStringResource
    let tint: Color
    @Binding var isOn: Bool

    init(
        _ title: LocalizedStringResource,
        detail: LocalizedStringResource,
        tint: Color = FouleeColor.success,
        isOn: Binding<Bool>
    ) {
        self.title = title
        self.detail = detail
        self.tint = tint
        self._isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(FouleeFont.headline)
                Text(detail)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
        }
        .tint(tint)
    }
}
