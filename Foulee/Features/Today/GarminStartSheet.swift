import FouleeDesignSystem
import SwiftUI

/// « Sur ma Forerunner » (#1207): how to start an outing on a Garmin watch,
/// which measures it better and which the iPhone cannot start (ADR 0009).
struct GarminStartSheet: View {
    /// The watch's name in Garmin Connect, « Forerunner ».
    let watchName: String
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Sur ta \(watchName)")
                .font(FouleeFont.title2)
                .accessibilityAddTraits(.isHeader)
            Text("Ta montre mesure mieux ta sortie : cardio et parcours. L'iPhone ne peut pas la lancer à ta place.")
                .font(FouleeFont.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 12) {
                step(1, "Ouvre Foulée sur ta montre")
                step(2, "Appuie sur START")
                step(3, "Ta sortie s'affiche ici, avec l'heure de sa dernière mise à jour")
            }
            Spacer(minLength: 0)
            SecondaryButton(title: "Compris", systemIcon: nil, action: onClose)
        }
        .screenColumn()
        .padding(.top, 28)
        .padding(.bottom, 20)
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
        .presentationDetents([.medium])
        .presentationBackground { SheetBackground() }
    }

    private func step(_ number: Int, _ text: LocalizedStringResource) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("\(number)")
                .font(FouleeFont.headline)
                .foregroundStyle(ReadablePalette.purpleText)
                .accessibilityHidden(true)
            Text(text)
                .font(FouleeFont.body)
                .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}
