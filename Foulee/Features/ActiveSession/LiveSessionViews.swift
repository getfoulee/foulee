import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The sport under way, under the duration (#1211, maquette
/// `docs/design/iphone`, « Sortie en cours »): its name in its colour, its lead
/// on the left — the pace on foot, the climb on a hike, the speed on a bike,
/// the estimated calories in a gym (#1230) — and the kilometres on the right
/// for a sport that has them. Without a pace yet, it says why (#1311):
/// « Calcul… » the first minute, « GPS faible » when the fixes stop.
struct LiveSportBlock: View {
    let session: SessionRecord
    /// Over the last few hundred metres; `nil` before.
    let recentPace: TimeInterval?
    /// The outing's elapsed time at its latest GPS fix.
    var lastFixElapsed: TimeInterval?

    private var descriptor: SportDescriptor { session.activity.sport.descriptor }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(session.activity.label)
                .font(FouleeFont.footnote.weight(.semibold))
                .textCase(.uppercase)
                .tracking(0.8)
                .foregroundStyle(session.activity.labelTint)
            HStack(alignment: .firstTextBaseline) {
                figure(lead.value, caption: lead.caption, alignment: .leading, size: lead.isPlaceholder ? 28 : 40)
                Spacer(minLength: 8)
                if descriptor.measuresDistance {
                    figure(session.distanceKm.kmValue(), caption: MetricID.distance.unit, alignment: .trailing)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(session.activity.label)
        .accessibilityValue(spokenValue)
    }

    private var spokenValue: String {
        guard descriptor.measuresDistance else { return lead.spoken }
        return "\(lead.spoken), \(MetricID.distance.spokenText(session.distanceKm))"
    }

    private struct LeadFigure {
        let value: String
        let caption: String
        let spoken: String
        var isPlaceholder = false
    }

    private var gap: LivePaceGap {
        LivePaceGap(elapsed: session.elapsed, sport: descriptor, lastFixElapsed: lastFixElapsed)
    }

    /// The pace or the speed not known yet, and why.
    private func missing(caption: String, computing: String, unknown: String) -> LeadFigure {
        switch gap {
        case .computing:
            LeadFigure(value: String(localized: "Calcul…"), caption: caption, spoken: computing, isPlaceholder: true)
        case .weakGPS:
            LeadFigure(
                value: String(localized: "GPS faible"),
                caption: caption,
                spoken: String(localized: "Signal GPS faible"),
                isPlaceholder: true
            )
        case .unknown:
            LeadFigure(value: "—", caption: caption, spoken: unknown)
        }
    }

    private var lead: LeadFigure {
        switch descriptor.liveBlockLead {
        case .climb:
            let climb = Int(session.elevationGainMeters)
            return LeadFigure(
                value: "↑ \(climb) m",
                caption: String(localized: "montée"),
                spoken: String(localized: "\(climb) mètres de montée")
            )
        case .calories:
            let kcal = session.estimatedCalories
            return LeadFigure(
                value: "\(kcal)",
                caption: String(localized: "kcal estimées"),
                spoken: MetricID.calories.spokenText(Double(kcal))
            )
        case .speed:
            guard let recentPace else {
                return missing(
                    caption: "km/h",
                    computing: String(localized: "Vitesse en cours de calcul"),
                    unknown: String(localized: "Vitesse inconnue")
                )
            }
            return LeadFigure(
                value: "\(Int((3_600 / recentPace).rounded()))",
                caption: "km/h",
                spoken: spokenSpeedText(secondsPerKm: recentPace)
            )
        case .pace:
            guard let recentPace, let pace = recentPace.paceText(overKm: 1) else {
                return missing(
                    caption: String(localized: "allure /km"),
                    computing: String(localized: "Allure en cours de calcul"),
                    unknown: String(localized: "Allure inconnue")
                )
            }
            return LeadFigure(
                value: pace.replacingOccurrences(of: "/km", with: ""),
                caption: String(localized: "allure /km"),
                spoken: spokenPaceText(secondsPerKm: recentPace)
            )
        }
    }

    private func figure(_ value: String, caption: String, alignment: HorizontalAlignment, size: CGFloat = 40) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Text(value)
                .scaledNumericFont(size: size, weight: .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(FouleeFont.footnote)
                .foregroundStyle(.secondary)
        }
    }
}

/// The ring says what it measures (#1211): the time left to the minutes goal
/// in its middle, « Objectif atteint » once there; beside it, the figures the
/// sport decides (#1018). It counts the day, not the outing alone (#1311):
/// the minutes already made today come first, as on the end screen.
struct LiveGoalRing: View {
    let session: SessionRecord
    let goal: FinishedOutingGoal
    var scale: CGFloat = 1

    private var descriptor: SportDescriptor { session.activity.sport.descriptor }
    private var minutesLeft: Int { goal.minutesLeft }

    var body: some View {
        AdaptiveStack(stacked: VStackLayout(spacing: 16), regular: HStackLayout(spacing: 20)) {
            ProgressRing(progress: goal.progress, lineWidth: 12) {
                VStack(spacing: 2) {
                    if minutesLeft > 0 {
                        Text("\(minutesLeft) min")
                            .scaledNumericFont(size: 30 * scale)
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                        Text("avant ton objectif")
                            .font(FouleeFont.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    } else {
                        Image(systemName: FouleeIcon.check)
                            .font(.system(size: 26 * scale, weight: .bold))
                            .foregroundStyle(FouleeColor.success)
                        Text("Objectif atteint")
                            .font(FouleeFont.caption.weight(.semibold))
                            .multilineTextAlignment(.center)
                    }
                }
                .padding(12)
            }
            .frame(width: 150 * scale, height: 150 * scale)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Objectif de minutes")
            .accessibilityValue(minutesLeft > 0 ? "\(minutesLeft) minutes avant ton objectif" : "Objectif atteint")
            Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 14) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    GridRow {
                        ForEach(Array(row.enumerated()), id: \.offset) { _, figure in
                            VStack(alignment: .leading, spacing: 0) {
                                Text(figure.value)
                                    .scaledNumericFont(size: 22, weight: .bold)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.7)
                                Text(figure.caption)
                                    .font(FouleeFont.footnote)
                                    .foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(figure.spoken)
                        }
                    }
                }
            }
        }
    }

    private struct Figure {
        let value: String
        let caption: String
        let spoken: String
    }

    /// Steps on foot, the calories, and the climb and descent where the sport
    /// has them; two by two.
    private var rows: [[Figure]] {
        var figures: [Figure] = []
        if descriptor.liveLead == .steps || descriptor.liveLead == .climb {
            figures.append(Figure(
                value: session.steps.groupedText(),
                caption: String(localized: "pas"),
                spoken: MetricID.steps.spokenText(Double(session.steps))
            ))
        }
        // The block above already leads with them in a gym (#1230).
        if descriptor.liveBlockLead != .calories { figures.append(Figure(
            value: "\(session.estimatedCalories)",
            caption: "kcal",
            spoken: MetricID.calories.spokenText(Double(session.estimatedCalories))
        )) }
        if descriptor.showsElevation {
            let (up, down) = (Int(session.elevationGainMeters), Int(session.elevationLossMeters))
            figures.append(Figure(
                value: "↑ \(up) m",
                caption: String(localized: "montée"),
                spoken: String(localized: "\(up) mètres de montée")
            ))
            figures.append(Figure(
                value: "↓ \(down) m",
                caption: String(localized: "descente"),
                spoken: String(localized: "\(down) mètres de descente")
            ))
        }
        return stride(from: 0, to: figures.count, by: 2).map { Array(figures[$0..<min($0 + 2, figures.count)]) }
    }
}

/// The route in a 150 pt preview (#1211), in the sport's colour, with
/// « Agrandir » for the whole map: the « Carte » button goes.
struct LiveRoutePreview: View {
    let route: [Coordinate]
    let tint: Color
    var onExpand: () -> Void

    var body: some View {
        SessionRouteMap(strokes: SessionRouteMap.strokes(route: route, tint: tint))
            .frame(height: 150)
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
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
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(showsHint ? .primary : .secondary)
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
        return VStack(spacing: 6) {
            Button(action: onTogglePause) {
                Image(systemName: icon)
                    .font(.system(size: 32, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 80, height: 80)
                    .background(FouleeColor.accentGradient, in: Circle())
                    .shadow(color: FouleeColor.accentMid.opacity(0.4), radius: 18, x: 0, y: 6)
            }
            .buttonStyle(.pressable)
            .accessibilityLabel(Text(label))
            // Capped like a tab bar's labels, with the system's large content
            // viewer past it: « Pause » broke in two, and the labels pushed
            // the ring off screen.
            .accessibilityShowsLargeContentViewer {
                Label { Text(label) } icon: { Image(systemName: icon) }
            }
            Text(label)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .cappedTextSize()
                .accessibilityHidden(true)
        }
    }
}

/// In a gym, where there is no route (#1230): what a watch adds — the heart
/// rate and its zones.
struct LiveWatchHint: View {
    var body: some View {
        Label("Avec une montre : fréquence cardiaque et zones", systemImage: FouleeIcon.heart)
            .font(FouleeFont.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .fouleeGlass(cornerRadius: 22)
    }
}
