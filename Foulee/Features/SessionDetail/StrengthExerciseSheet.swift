import Charts
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// One exercise over time (#885): the heaviest load and the estimated
/// one-rep max of each session, and the total lifted.
struct StrengthExerciseSheet: View {
    let name: String
    let history: [ExerciseSession]
    var onClose: () -> Void

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SheetHeader(eyebrow: "Progression", title: LocalizedStringResource(stringLiteral: name))
                if let best = history.compactMap(\.maxLoadKilograms).max() {
                    figures(best: best)
                }
                GlassSection("Charge maximale") {
                    chart
                }
                GlassSection("Total soulevé par séance") {
                    ForEach(history.reversed(), id: \.date) { session in
                        LabeledContent {
                            Text(loadText(kilograms: session.volumeKilograms))
                                .tabularFont(.body)
                        } label: {
                            Text(session.date, format: .dateTime.day().month().year().locale(.app))
                        }
                        .font(FouleeFont.body)
                        .accessibilityElement(children: .combine)
                    }
                }
            }
            .screenColumn()
            .padding(.top, 28)
            .padding(.bottom, 20)
        }
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
        .presentationBackground { Wallpaper() }
    }

    private func figures(best: Double) -> some View {
        HStack(spacing: 12) {
            MetricTile(
                title: String(localized: "Record"),
                value: loadText(kilograms: best),
                icon: FouleeIcon.record,
                tint: ActivityPalette.training,
                shape: .card,
                size: .large,
                speech: .spoken(label: String(localized: "Record"), value: spokenLoadText(kilograms: best))
            )
            if let max = history.compactMap(\.estimatedOneRepMax).max() {
                MetricTile(
                    title: String(localized: "Max estimé (1 répétition)"),
                    value: loadText(kilograms: max.rounded()),
                    icon: FouleeIcon.target,
                    tint: ActivityPalette.training,
                    shape: .card,
                    size: .large,
                    speech: .spoken(
                        label: String(localized: "Une répétition maximale estimée"),
                        value: spokenLoadText(kilograms: max.rounded())
                    )
                )
            }
        }
    }

    /// The sessions with a load: one alone would draw a lone point (#1341).
    private var loaded: [ExerciseSession] { history.filter { $0.maxLoadKilograms != nil } }

    @ViewBuilder
    private var chart: some View {
        if loaded.count < 2 {
            EmptyState(systemImage: FouleeIcon.record, title: Text("Encore une séance pour voir ta progression"))
        } else {
            loadChart
        }
    }

    private var loadChart: some View {
        Chart(loaded, id: \.date) { session in
            // Plotted in the unit the loads are written in.
            let load = LoadScale().entered(kilograms: session.maxLoadKilograms ?? 0)
            LineMark(x: .value("Date", session.date), y: .value("Charge", load))
                .foregroundStyle(ActivityPalette.training)
            PointMark(x: .value("Date", session.date), y: .value("Charge", load))
                .foregroundStyle(ActivityPalette.training)
        }
        .frame(height: 180)
        .accessibilityLabel(Text("Charge maximale par séance"))
        .accessibilityValue(Text(
            history.compactMap { $0.maxLoadKilograms.map { spokenLoadText(kilograms: $0) } }.joined(separator: ", ")
        ))
    }
}
