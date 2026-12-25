import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The last outing on the home (#1208, #1415): the illustration of the sport
/// it was — never the sport about to start — with « DERNIÈRE SORTIE »,
/// « Vélo » and « Ce matin · 25,4 km · 1 h 08 » laid over it. An outing that changed
/// sport shows the sport done longest and names them all; its route, its
/// portions and their glyphs are in its detail, which a tap opens in a sheet
/// of its own (#1312).
struct LastOutingCard: View {
    let outing: WorkoutSummary
    var onOpen: () -> Void

    @Dependency(\.date) private var date
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        Button(action: onOpen) {
            SportPanorama(outing.panoramaSport) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(outing.isOuting ? "Dernière sortie" : "Dernière séance")
                        .sectionEyebrow(tint: .white, isHeader: false)
                    Text(outing.activityLabel)
                        .font(FouleeFont.largeTitle)
                    Text(figures)
                        .tabularFont(.headline, weight: .semibold)
                }
                // One line each, shrunk to fit, at the usual sizes. At the
                // accessibility sizes they wrap at full size and the card
                // grows: shrunk to 60 %, they were cut all the same.
                .lineLimit(typeSize.isAccessibilitySize ? nil : 1)
                .minimumScaleFactor(typeSize.isAccessibilitySize ? 1 : 0.6)
                .multilineTextAlignment(.leading)
            }
        }
        .buttonStyle(.pressable)
        // The button is one element for VoiceOver: what it draws is read as
        // its label and value, not as separate texts.
        .accessibilityLabel(outing.isOuting ? "Dernière sortie" : "Dernière séance")
        .accessibilityValue(spoken)
        .accessibilityHint("Ouvre son détail")
    }

    /// « Ce matin · 25,4 km · 1 h 08 »: when (#1473), so an outing three
    /// weeks old does not pass for this morning's, the sport's first figure
    /// (#905), then the time.
    private var figures: String {
        ([OutingMoment.text(of: outing.startedAt, now: date.now)]
            + SessionFigures.headline(of: outing).prefix(1).map(\.text)
            + [durationText(minutes: minutes)])
            .joined(separator: " · ")
    }

    /// « Vélo, ce matin, 25,4 kilomètres, 1 heure et 8 minutes ».
    private var spoken: String {
        ([outing.activityLabel, OutingMoment.text(of: outing.startedAt, now: date.now)]
            + SessionFigures.headline(of: outing).prefix(1).map(\.spokenValue)
            + [spokenDurationText(minutes: minutes)])
            .joined(separator: ", ")
    }

    private var minutes: Int { Int((outing.durationSeconds / 60).rounded()) }
}
