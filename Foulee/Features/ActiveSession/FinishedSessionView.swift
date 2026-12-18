import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The end of an outing (#1212, maquette `docs/design/iphone`, « Fin de
/// sortie »): the sport and its hours, the route, four figures, the day's goal
/// and the streak, the outing's best (#531), then « Voir le détail »,
/// « Terminer » and « Partager ».
struct FinishedSessionView: View {
    let session: SessionRecord
    let route: [Coordinate]
    let goal: FinishedOutingGoal?
    let highlight: SessionHighlight?
    let lastError: String?
    var onSeeDetail: () -> Void
    var onFinish: () -> Void

    @State private var isSharing = false
    @State private var hasAppeared = false
    @State private var segmentID = UUID()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var tint: Color { session.activity.tint }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if session.activity.sport.descriptor.tracksRoute, route.count > 1 {
                        WorkoutDetailRouteMap(drawing: .init(route: [segment], legs: [session.summary]), height: 190)
                    }
                    figures
                    if let goal { FinishedGoalCard(goal: goal, isOuting: session.activity.sport.descriptor.isOuting) }
                    if let highlight { highlightCard(highlight) }
                    if let lastError {
                        Text(lastError)
                            .font(FouleeFont.footnote)
                            .foregroundStyle(FouleeColor.danger)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .screenColumn(gutter: 0)
            }
            .scrollBounceBehavior(.basedOnSize)
            actions
        }
        .padding(.top, 44)
        .padding(.bottom, 24)
        .motionAnimation(.snappy, value: highlight)
        .onAppear { hasAppeared = true }
        .sheet(isPresented: $isSharing) {
            SessionShareSheet(
                summary: session.summary,
                figures: SessionFigures.share(of: session.summary),
                route: [segment]
            ) { isSharing = false }
        }
    }

    private var segment: RouteSegment {
        RouteSegment(id: segmentID, activity: RecordedActivity(sport: session.activity.sport), coordinates: route)
    }

    private var header: some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text(hoursLine)
                    .font(FouleeFont.footnote.weight(.semibold))
                    .textCase(.uppercase)
                    .tracking(0.8)
                    .foregroundStyle(tint)
                Text(session.finishedTitle)
                    .font(FouleeFont.largeTitle)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 8)
            ZStack {
                CelebrationBurst()
                Image(systemName: FouleeIcon.check)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundStyle(FouleeColor.accentGradient)
                    .symbolEffect(.bounce, value: hasAppeared && !reduceMotion)
            }
            .accessibilityHidden(true)
        }
    }

    /// « Course · 12:10 – 12:42 ».
    private var hoursLine: String {
        let end = session.endedAt ?? session.startedAt.addingTimeInterval(session.elapsed)
        return "\(session.activity.label) · \(session.startedAt.clockText) – \(end.clockText)"
    }

    /// The duration, then the first three figures the sport decides (#1018).
    private var figures: some View {
        FigureRow(spacing: 8, ruleHeight: 28) {
            tile(
                value: session.elapsed.walkClockText,
                caption: String(localized: "durée"),
                spoken: String(localized: "Durée : \(spokenDurationText(seconds: session.elapsed))")
            )
            ForEach(session.finishedFigures().prefix(3)) { figure in
                tile(value: figure.value, caption: figure.title, spoken: "\(figure.spokenTitle) : \(figure.spokenValue)")
            }
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 8)
        .fouleeGlass(cornerRadius: 22)
    }

    private func tile(value: String, caption: String, spoken: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .scaledNumericFont(size: 22, weight: .bold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(caption)
                .font(FouleeFont.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private func highlightCard(_ highlight: SessionHighlight) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(highlight.title)
                .font(FouleeFont.headline)
            Text(highlight.body)
                .font(FouleeFont.callout)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fouleeGlass(cornerRadius: 22)
        .accessibilityElement(children: .combine)
        .motionTransition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    private var actions: some View {
        HStack(spacing: 10) {
            SecondaryButton(title: "Voir le détail", action: onSeeDetail)
            PrimaryButton(title: "Terminer", action: onFinish)
            Button { isSharing = true } label: {
                Image(systemName: FouleeIcon.share)
                    .font(.system(size: 20, weight: .semibold))
                    .frame(width: 54, height: 54)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .buttonStyle(.pressable)
            .accessibilityLabel("Partager")
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .screenColumn(gutter: 0)
    }
}

/// « Objectif du jour atteint », the minutes ring, « 44 / 30 min d'activité,
/// dont 32 min pour cette sortie » and the streak; or the minutes still to go.
/// « séance » rather than « sortie » for a gym, a pool or yoga (#1297).
private struct FinishedGoalCard: View {
    let goal: FinishedOutingGoal
    let isOuting: Bool

    var body: some View {
        HStack(spacing: 16) {
            ProgressRing(
                progress: goal.progress,
                lineWidth: 8,
                gradient: goal.isReached ? LinearGradient(colors: [FouleeColor.success], startPoint: .top, endPoint: .bottom)
                    : FouleeColor.accentGradient
            ) {
                if goal.isReached {
                    Image(systemName: FouleeIcon.check)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(FouleeColor.success)
                }
            }
            .frame(width: 64, height: 64)
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(goal.isReached ? "Objectif du jour atteint" : "Encore \(goal.minutesLeft) min pour ton objectif")
                    .font(FouleeFont.headline)
                Text(isOuting
                    ? "\(goal.totalMinutes) / \(goal.day.goal) min d'activité, dont \(goal.outingMinutes) min pour cette sortie"
                    : "\(goal.totalMinutes) / \(goal.day.goal) min d'activité, dont \(goal.outingMinutes) min pour cette séance")
                    .font(FouleeFont.callout)
                    .foregroundStyle(.secondary)
                if goal.streak > 0 {
                    Label {
                        Text("\(goal.streak) jours d'affilée")
                            .font(FouleeFont.callout.weight(.semibold))
                    } icon: {
                        Image(systemName: FouleeIcon.flame)
                            .foregroundStyle(FouleeColor.streakGradient)
                    }
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(18)
        .fouleeGlass(cornerRadius: 22)
        .accessibilityElement(children: .combine)
    }
}
