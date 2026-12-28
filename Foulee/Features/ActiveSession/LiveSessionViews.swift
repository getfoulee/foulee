import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The sport under way, above the duration (#1418): its figure and its name
/// in its colour, in capitals.
struct LiveSportLabel: View {
    let activity: SessionActivity

    var body: some View {
        Label {
            Text(activity.label)
                .textCase(.uppercase)
                .kerning(1.4)
        } icon: {
            Image(systemName: activity.icon)
        }
        .font(FouleeFont.headline)
        .foregroundStyle(activity.labelTint)
    }
}

/// The two figures the sport puts first, side by side under the duration
/// (#1418), a rule between them; one alone, centred, in a gym.
struct LiveMainFigures: View {
    let figures: [LiveFigure]
    var scale: CGFloat = 1

    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(figures.enumerated()), id: \.offset) { index, figure in
                if index > 0 {
                    Rectangle()
                        .fill(FouleeColor.hairline)
                        .frame(width: 1)
                        .padding(.vertical, 4)
                }
                column(figure)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func column(_ figure: LiveFigure) -> some View {
        VStack(spacing: 2) {
            Text(figure.value)
                .scaledNumericFont(size: (figure.isPlaceholder ? 26 : 40) * scale, weight: .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            // Two lines rather than a caption run into the rule at the
            // larger text sizes (#1422), broken after the dot: « Allure · »
            // over « min/km », never « · km » alone. As many as it takes at
            // the accessibility sizes, where two cut « Allure moyenne ».
            Text(figure.caption.replacingOccurrences(of: " · ", with: "\u{00A0}· "))
                .font(FouleeFont.callout)
                .foregroundStyle(FouleeColor.secondaryText)
                .multilineTextAlignment(.center)
                .lineLimit(typeSize.isAccessibilitySize ? nil : 2)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(figure.caption)
        .accessibilityValue(figure.spoken)
    }
}

/// The other figures the sport measures, quieter, on one line (#1418); two
/// per line at the accessibility sizes, rather than « descen… » (#1422). A
/// grid that follows the text size, not `ViewThatFits`, which the
/// accessibility audit reads as text that neither grows nor fits (#1444).
struct LiveSecondaryFigures: View {
    let figures: [LiveFigure]

    var body: some View {
        AdaptiveGrid(columns: max(figures.count, 1), accessibilityColumns: 2, spacing: 12) {
            ForEach(Array(figures.enumerated()), id: \.offset) { _, figure in
                cell(figure)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func cell(_ figure: LiveFigure) -> some View {
        VStack(spacing: 0) {
            Text(figure.value)
                .tabularFont(.headline, weight: .bold)
            Text(figure.caption)
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        // Wraps in its column rather than being cut.
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(figure.spoken)
    }
}

/// The day's minutes goal, one line (#1418): « Objectif atteint » in Soleil
/// once there, the minutes left before it. It counts the day, not the outing
/// alone (#1311): the minutes already made today come first.
struct LiveGoalStatus: View {
    let goal: FinishedOutingGoal

    var body: some View {
        Group {
            if goal.minutesLeft > 0 {
                Text("\(goal.minutesLeft) min avant ton objectif")
                    .font(FouleeFont.callout)
                    .foregroundStyle(FouleeColor.secondaryText)
            } else {
                Label("Objectif atteint", systemImage: FouleeIcon.check)
                    .font(FouleeFont.headline)
                    .foregroundStyle(FouleeColor.goalReached)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Objectif de minutes")
        .accessibilityValue(goal.minutesLeft > 0 ? "\(goal.minutesLeft) minutes avant ton objectif" : "Objectif atteint")
    }
}

/// The route in a 210 pt card under the figures (#1211, #1418), in the
/// sport's colour, with « Agrandir » for the whole map. A route mirrored
/// from the wrist comes as one stroke per portion, with its changes of sport.
struct LiveRoutePreview: View {
    let strokes: [RouteLine.Stroke]
    var changes: [RouteLine.Change] = []
    var onExpand: () -> Void

    var body: some View {
        SessionRouteMap(strokes: strokes, changes: changes)
            .frame(height: 210)
            .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Button(action: onExpand) {
                    Text("Agrandir")
                        .font(FouleeFont.footnote.weight(.semibold))
                        // The accent on text, readable on the material (#1337).
                        .foregroundStyle(FouleeColor.accentText)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(.regularMaterial, in: Capsule())
                        // The capsule stays small; the finger gets 44 pt
                        // around it (#1422: the audit's hit region).
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(2)
            }
    }
}

/// In a gym, where there is no route (#1230): what a watch adds — the heart
/// rate and its zones.
struct LiveWatchHint: View {
    var body: some View {
        Label("Avec une montre : fréquence cardiaque et zones", systemImage: FouleeIcon.heart)
            .font(FouleeFont.footnote)
            .foregroundStyle(FouleeColor.secondaryText)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .fouleeGlass()
    }
}
