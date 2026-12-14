import SwiftUI

extension View {
    /// The style of a picker that switches between periods of the same
    /// figures (Jour/Semaine, Semaine/Mois, 7 j/30 j…): tabs on iOS 27, which
    /// VoiceOver announces as « onglet, 1 sur 2 » (#1061); segments before.
    func periodPickerStyle() -> some View {
        modifier(PeriodPickerStyle())
    }
}

private struct PeriodPickerStyle: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 27, *) {
            content.pickerStyle(.tabs)
        } else {
            content.pickerStyle(.segmented)
        }
    }
}
