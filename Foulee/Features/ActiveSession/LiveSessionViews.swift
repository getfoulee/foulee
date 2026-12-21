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
            Text(figure.caption)
                .font(FouleeFont.callout)
                .foregroundStyle(FouleeColor.secondaryText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(figure.caption)
        .accessibilityValue(figure.spoken)
    }
}

/// The other figures the sport measures, quieter, on one line (#1418).
struct LiveSecondaryFigures: View {
    let figures: [LiveFigure]

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 24) {
            ForEach(Array(figures.enumerated()), id: \.offset) { _, figure in
                VStack(spacing: 0) {
                    Text(figure.value)
                        .tabularFont(.headline, weight: .bold)
                    Text(figure.caption)
                        .font(FouleeFont.footnote)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
                .lineLimit(1)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(figure.spoken)
            }
        }
        .frame(maxWidth: .infinity)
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
/// sport's colour, with « Agrandir » for the whole map.
struct LiveRoutePreview: View {
    let route: [Coordinate]
    let tint: Color
    var onExpand: () -> Void

    var body: some View {
        SessionRouteMap(strokes: SessionRouteMap.strokes(route: route, tint: tint))
            .frame(height: 210)
            .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.hero, style: .continuous))
            .overlay(alignment: .topTrailing) {
                Button("Agrandir", action: onExpand)
                    .font(FouleeFont.footnote.weight(.semibold))
                    // The accent on text, readable on the material (#1337).
                    .tint(ReadablePalette.purpleText)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(.regularMaterial, in: Capsule())
                    .padding(10)
            }
    }
}

/// « Arrêter » held about a second (#1211): a red ring fills around the
/// button, and a quick tap ends nothing. VoiceOver keeps a direct action.
/// Its label says it at rest, « Maintiens pour arrêter », and a quick tap
/// answers with a light tap and a word (#1311).
struct HoldToStopButton: View {
    var action: () -> Void

    @State private var progress: CGFloat = 0
    @State private var isHolding = false
    @State private var pressedAt: Date?
    /// Counts the quick taps: each one vibrates and shows the hint again.
    @State private var quickTaps = 0
    @State private var showsHint = false

    private static let holdDuration: Double = 1

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .fill(.ultraThinMaterial)
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(FouleeColor.danger, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                    .padding(2)
                Image(systemName: FouleeIcon.stop)
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundStyle(FouleeColor.danger)
            }
            .frame(width: 62, height: 62)
            .shadow(color: .black.opacity(0.15), radius: 8, y: 6)
            .onLongPressGesture(minimumDuration: Self.holdDuration) {
                progress = 0
                action()
            } onPressingChanged: { pressing in
                isHolding = pressing
                noteQuickTap(pressing: pressing)
                withAnimation(pressing ? .linear(duration: Self.holdDuration) : .easeOut(duration: 0.2)) {
                    progress = pressing ? 1 : 0
                }
            }
            .sensoryFeedback(.impact(weight: .light), trigger: isHolding)
            .sensoryFeedback(.impact(weight: .light), trigger: quickTaps)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Arrêter")
            .accessibilityHint("Maintiens appuyé pour arrêter")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(.default, action)
            Text(label)
                .font(FouleeFont.headline)
                .foregroundStyle(showsHint ? FouleeColor.ink : FouleeColor.secondaryText)
                .cappedTextSize()
                .accessibilityHidden(true)
        }
        .task(id: quickTaps) {
            guard quickTaps > 0 else { return }
            showsHint = true
            try? await Task.sleep(for: .seconds(2))
            showsHint = false
        }
    }

    private var label: LocalizedStringResource {
        if isHolding { return "Maintiens" }
        return showsHint ? "Maintiens 1 seconde" : "Maintiens pour arrêter"
    }

    /// A press let go before the ring is full stopped nothing: say how.
    private func noteQuickTap(pressing: Bool) {
        guard !pressing else {
            pressedAt = .now
            return
        }
        defer { pressedAt = nil }
        guard let pressedAt, Date.now.timeIntervalSince(pressedAt) < Self.holdDuration else { return }
        quickTaps += 1
    }
}

/// The outing's control row: « Arrêter » held, and « Pause » or « Reprendre »
/// beside it. The phone's own outing and one followed from a watch share it
/// (#1306), so a brushed tap ends neither. `isPaused` is `nil` where the
/// outing cannot be paused from here (a Garmin): the stop button stands alone.
struct LiveSessionControls: View {
    var isPaused: Bool?
    var onStop: () -> Void
    var onTogglePause: () -> Void

    var body: some View {
        // Bottom-aligned, so « Arrêter » and « Pause » share a line under
        // buttons of two sizes.
        HStack(alignment: .bottom, spacing: 28) {
            // Held about a second, so a brushed tap ends nothing (#1211).
            HoldToStopButton(action: onStop)
            if let isPaused {
                pauseButton(isPaused: isPaused)
            }
        }
    }

    private func pauseButton(isPaused: Bool) -> some View {
        let icon = isPaused ? FouleeIcon.play : FouleeIcon.pause
        let label: LocalizedStringResource = isPaused ? "Reprendre" : "Pause"
        return RoundActionButton(label: label, systemImage: icon, role: .pause, size: .large, showsCaption: true, action: onTogglePause)
            // Capped like a tab bar's labels, with the system's large content
            // viewer past it: « Reprendre » pushed the controls off screen.
            .cappedTextSize()
            .accessibilityShowsLargeContentViewer {
                Label { Text(label) } icon: { Image(systemName: icon) }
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
