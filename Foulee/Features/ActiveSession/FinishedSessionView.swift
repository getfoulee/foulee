import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The end of an outing (#1212, #1420): the banner the detail opens with —
/// the sport over its illustration, the duration, the hours — then the
/// route, three figures, the day's goal and the streak, the outing's best
/// (#531), and « Voir le détail », « OK » and « Partager ».
///
/// A failed save keeps the outing (#1448), as the watch does: no
/// celebration and no goal, « Réessayer » as the main button, and « OK »
/// asks before the outing is dropped. « Voir le détail » waits for Santé,
/// which the detail reads.
struct FinishedSessionView: View {
    let session: SessionRecord
    let route: [Coordinate]
    let goal: FinishedOutingGoal?
    let highlight: SessionHighlight?
    let lastError: FailureNotice?
    /// Santé is writing the outing: « OK » and « Réessayer » wait.
    var isSaving = false
    var onSeeDetail: () -> Void
    var onRetry: () -> Void = {}
    var onFinish: () -> Void

    @State private var isSharing = false
    @State private var isConfirmingDrop = false
    @State private var hasAppeared = false
    @State private var segmentID = UUID()
    /// The map's drawing, built when the route lands and not at each redraw:
    /// the arrival's animation redraws this screen several times.
    @State private var routeDrawing: WorkoutDetailRouteMap.Drawing?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 16) {
                    header
                    if let routeDrawing {
                        WorkoutDetailRouteMap(drawing: routeDrawing, height: 190)
                    }
                    figures
                    if let goal, lastError == nil { FinishedGoalCard(goal: goal, isOuting: session.activity.sport.descriptor.isOuting) }
                    if let highlight { highlightCard(highlight) }
                    if let lastError {
                        FailureNoticeView(notice: lastError)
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
        .onChange(of: route.count, initial: true) {
            routeDrawing = session.activity.sport.descriptor.tracksRoute && route.count > 1
                ? WorkoutDetailRouteMap.Drawing(route: [segment], legs: [session.summary])
                : nil
        }
        .confirmationDialog(dropTitle, isPresented: $isConfirmingDrop, titleVisibility: .visible) {
            Button("Abandonner", role: .destructive, action: onFinish)
            Button("Réessayer", action: onRetry)
        } message: {
            Text("Elle ne sera pas dans Santé.")
        }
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

    /// The Bilan's banner for this session (#1420), with the end's check in
    /// the illustration's sky.
    private var header: some View {
        SessionBanner(summary: session.summary, title: session.finishedTitle) {
            // Nothing to celebrate while Santé does not have it.
            if lastError == nil { celebration }
        }
    }

    private var celebration: some View {
        ZStack {
                CelebrationBurst()
                Image(systemName: FouleeIcon.check)
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(FouleeColor.panoramaShade.opacity(0.55), in: Circle())
                    .symbolEffect(.bounce, value: hasAppeared && !reduceMotion)
            }
            .padding(8)
            .accessibilityHidden(true)
    }

    /// The first three figures the sport decides (#1018), in the Bilan's row:
    /// the duration is the banner's.
    @ViewBuilder private var figures: some View {
        let figures = session.finishedFigures().prefix(3)
        if !figures.isEmpty {
            FigureColumns {
                ForEach(figures) { FigureColumn($0) }
            }
            .padding(.horizontal, 4)
        }
    }

    private func highlightCard(_ highlight: SessionHighlight) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(highlight.title)
                .font(FouleeFont.headline)
            Text(highlight.body)
                .font(FouleeFont.callout)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .fouleeGlass()
        .accessibilityElement(children: .combine)
        .motionTransition(.opacity.combined(with: .scale(scale: 0.95)))
    }

    private var isOuting: Bool { session.activity.sport.descriptor.isOuting }

    private var dropTitle: LocalizedStringResource {
        isOuting ? "Abandonner cette sortie ?" : "Abandonner cette séance ?"
    }

    /// Side by side; at the accessibility sizes the main action on the whole
    /// width, the other two under it (#1459), as every other redesigned
    /// screen stacks its actions.
    private var actions: some View {
        Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(spacing: 10) {
                    mainAction
                    HStack(spacing: 10) {
                        otherAction
                        shareButton
                    }
                }
            } else {
                HStack(spacing: 10) {
                    otherAction
                    mainAction
                    shareButton
                }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
        .screenColumn(gutter: 0)
    }

    /// « OK », or « Réessayer » once saving failed.
    @ViewBuilder private var mainAction: some View {
        if lastError != nil {
            PrimaryButton(title: "Réessayer", isLoading: isSaving, action: onRetry)
        } else {
            PrimaryButton(title: "OK", action: onFinish)
                .disabled(isSaving)
        }
    }

    /// « Voir le détail », or « Abandonner » once saving failed: the word of
    /// the confirmation it opens.
    @ViewBuilder private var otherAction: some View {
        if lastError != nil {
            SecondaryButton(title: "Abandonner") { isConfirmingDrop = true }
                .disabled(isSaving)
        } else {
            SecondaryButton(title: "Voir le détail", action: onSeeDetail)
                .disabled(isSaving)
        }
    }

    private var shareButton: some View {
        RoundActionButton(label: "Partager", systemImage: FouleeIcon.share, size: .regular) { isSharing = true }
    }
}

/// « Objectif du jour atteint », the minutes ring, « 44 / 30 min d'activité,
/// dont 32 min pour cette sortie » and the streak; or the minutes still to go.
/// « séance » rather than « sortie » for a gym, a pool or yoga (#1297).
private struct FinishedGoalCard: View {
    let goal: FinishedOutingGoal
    let isOuting: Bool

    @Environment(\.colorScheme) private var colorScheme

    /// A goal reached is Soleil where Soleil reads, on a dark card; on Ivoire
    /// it stays in the minutes' Piste, which keeps the 3:1 a ring needs.
    private var reachedTint: Color {
        colorScheme == .dark ? FouleeColor.goalReached : FouleeColor.minutes
    }

    var body: some View {
        HStack(spacing: 16) {
            ProgressRing(
                progress: goal.progress,
                lineWidth: 8,
                // The minutes in Piste, as the live screen draws them (ADR 0038, D1).
                gradient: goal.isReached ? LinearGradient(colors: [reachedTint], startPoint: .top, endPoint: .bottom)
                    : FouleeColor.activityGradient
            ) {
                if goal.isReached {
                    Image(systemName: FouleeIcon.check)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(reachedTint)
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
                    .foregroundStyle(FouleeColor.secondaryText)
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
        .fouleeGlass()
        .accessibilityElement(children: .combine)
    }
}
