import FouleeDesignSystem
import SwiftUI

/// A warning with the one button that acts on it, at the top of a Réglages
/// page: notifications cut in iOS (issue #394), what Santé never tells
/// (issue #611). The button is the redesign's quiet pill (#1417), the one
/// way back from a refusal on every page.
struct SettingsBanner: View {
    let message: LocalizedStringResource
    let icon: String
    let action: LocalizedStringResource
    let perform: () -> Void

    var body: some View {
        GlassSection {
            Label {
                Text(message).font(FouleeFont.callout)
            } icon: {
                Image(systemName: icon).foregroundStyle(FouleeColor.warning)
            }
            SecondaryButton(title: action, systemIcon: nil, action: perform)
        }
    }
}
