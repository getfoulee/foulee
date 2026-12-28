import FouleeDesignSystem
import SwiftUI

/// The Foulée symbol (#1550): a running shoe over a wave, under a sun, in
/// Piste, Lilas and Soleil. `tools/generate_app_icon.swift` draws it, with
/// the app icon, into the asset catalogue.
///
/// Decoration: VoiceOver skips it. The caller sets its size; the symbol keeps
/// its proportions inside.
struct BrandMark: View {
    enum Ground {
        /// On the screen's background: deepened on Ivoire, bright on the night.
        case screen
        /// On Encre, whatever the appearance: the app icon's colours.
        case ink
    }

    var ground: Ground = .screen

    var body: some View {
        Image(decorative: ground == .ink ? "FouleeMarkOnInk" : "FouleeMark")
            .resizable()
            .scaledToFit()
    }
}

/// The symbol beside the name, at the top of the home. Decoration too: the
/// screen's title is what VoiceOver reads.
struct BrandSignature: View {
    @ScaledMetric(relativeTo: .largeTitle) private var markHeight: CGFloat = 25

    var body: some View {
        HStack(spacing: 8) {
            BrandMark()
                .frame(height: markHeight)
            Text(verbatim: "Foulée")
                .kerning(-1)
                .scaledDisplayFont(size: 32)
                .foregroundStyle(FouleeColor.ink)
                // Shrinks beside the weather and the settings at the
                // accessibility sizes rather than pushing them off the row, far
                // enough to stay whole: at 0.6 the largest size read « Fou… ».
                .lineLimit(1)
                .minimumScaleFactor(0.4)
        }
        .accessibilityHidden(true)
    }
}
