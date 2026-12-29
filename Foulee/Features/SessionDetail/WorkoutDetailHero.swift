import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The top of `WorkoutDetailSheet` (#245, #1213, #1420): the session's banner
/// — its sport, its duration and when, as at the end of the session — then
/// its headline figures and its average heart rate in the Bilan's row, and
/// the app and the device that recorded it. The figures first, the full grid staying at the
/// bottom.
struct WorkoutDetailHero: View {
    let detail: WorkoutDetail
    /// `SessionFigures.headline`.
    let figures: [SessionFigure]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            SessionBanner(summary: detail.summary, title: detail.summary.activityLabel)
            if !figures.isEmpty || detail.averageHeartRate != nil {
                FigureColumns {
                    ForEach(figures) { FigureColumn($0) }
                    // Only when it was measured: no « -- bpm ».
                    if let bpm = detail.averageHeartRate {
                        FigureColumn(
                            value: "\(bpm)",
                            caption: Text("bpm moy."),
                            spokenCaption: Text("Fréquence cardiaque moyenne"),
                            spokenValue: String(localized: "\(bpm) battements par minute")
                        )
                    }
                }
                .padding(.horizontal, 4)
            }
            if !detail.summary.recordedByText.isEmpty {
                Text(detail.summary.recordedByText)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .padding(.horizontal, 4)
            }
        }
        .accessibilityElement(children: .contain)
    }
}
