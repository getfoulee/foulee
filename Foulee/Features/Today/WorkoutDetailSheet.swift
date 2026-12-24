import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Detail view for a single workout — pushed onto `RecapScreen`'s
/// NavigationStack via `NavigationLink(value:)`. Sheet-on-sheet was
/// painful to animate (iOS 26 has to composite two stacked sheet
/// containers per frame); a native push is hardware-accelerated and
/// matches what Apple Santé does for the same drill-down. From the home and
/// the end of an outing it is the root of its own sheet (`OutingDetailScreen`,
/// #1312), so closing it comes back where it was opened.
///
/// Pulls HR samples + step count from HealthKit for the workout's exact
/// window, derives pace from the summary. A Garmin outing Santé doesn't have
/// yet (#479) shows its summary alone.
struct WorkoutDetailSheet: View {
    let summary: WorkoutSummary
    /// What the outing can be merged with, from the Bilan (issue #552).
    var merging: OutingMergeOptions?
    /// Called once the session is deleted (#1048): the Bilan reads again.
    var onDeleted: () -> Void = {}
    /// Closes the sheet when the detail is its root (#1465): from the home or
    /// the end of a session. `nil` when pushed in the Bilan, which goes back.
    var onClose: (() -> Void)?

    @Dependency(\.healthWorkouts) private var healthWorkouts
    @Environment(\.dismiss) private var dismiss
    @State private var isConfirmingDelete = false
    @State private var deletions = 0

    @State private var detail: WorkoutDetail?
    @State private var isLoading = true
    /// Santé could not be read: said under the banner, with « Réessayer ».
    @State private var readFailure: FailureNotice?
    /// The session could not be deleted: said over its button.
    @State private var deleteFailure: FailureNotice?
    /// Reads asked with « Réessayer ».
    @State private var retries = 0
    @State private var isSharing = false
    /// What the watch counted beyond Santé (#881): the sets and the interval
    /// steps, which the figures and the sets section both read.
    @State private var sessionDetails: [SessionDetail] = []
    /// The map and each kilometre's time (#1213), worked out from the route
    /// once it lands (#1340): a redraw never walks it again.
    @State private var routeDrawing: WorkoutDetailRouteMap.Drawing?
    @State private var kilometres: RouteKilometres?

    var body: some View {
        // No background here on purpose: the sheet it sits in, the Bilan's
        // or its own, already provides the opaque `SheetBackground` via
        // `.presentationBackground`. Drawing a second
        // full-screen gradient here just doubled the work each frame.
        //
        // No system bar (#1465): the session's banner is the title, and the
        // round buttons sit in the corners as on every other sheet.
        content
            .toolbar(.hidden, for: .navigationBar)
            .overlay(alignment: .topLeading) { backButton }
            .overlay(alignment: .topTrailing) { cornerButtons }
            .sheet(isPresented: $isSharing) {
                SessionShareSheet(
                    summary: shown.summary,
                    figures: SessionFigures.share(of: shown.summary, details: sessionDetails),
                    route: shown.route
                ) { isSharing = false }
            }
            .task(id: retries) {
                let wait = FluidityInterval("Session detail")
                // Kept on this iPhone: no reason to wait for Santé to show them.
                sessionDetails = SessionDetailStore.details(of: summary.outingLegs)
                // At once (#1042, ADR 0026): the HealthKit queries run off the
                // main actor, so they do not hold up the push; the summary is
                // drawn meanwhile.
                await load()
                wait.end()
            }
    }

    /// Pushed in the Bilan: back to it.
    @ViewBuilder private var backButton: some View {
        if onClose == nil {
            SheetRoundButton(systemImage: FouleeIcon.back, accessibilityLabel: "Retour") { dismiss() }
                .padding(20)
        }
    }

    /// One session as a picture (#1052), and the « × » when the detail is
    /// its sheet's root.
    private var cornerButtons: some View {
        HStack(spacing: 12) {
            SheetRoundButton(systemImage: FouleeIcon.share, accessibilityLabel: "Partager") { isSharing = true }
            if let onClose {
                SheetRoundButton(systemImage: FouleeIcon.close, accessibilityLabel: "Fermer", action: onClose)
            }
        }
        .padding(20)
    }

    /// The read detail, or the summary alone until it lands (#913): the hero
    /// and the figures are known at once, so they are drawn at once.
    private var shown: WorkoutDetail {
        detail ?? WorkoutDetail(summary: summary, heartRateSamples: [], stepsCount: 0)
    }

    private var content: some View {
        let detail = shown
        return ScrollView {
            FouleeGlassGroup {
                VStack(spacing: 16) {
                    hero(detail: detail)
                    // Right under the banner, where it is seen, and never
                    // while the read it offers is under way.
                    if let readFailure, !isLoading {
                        readFailureNotice(readFailure)
                    }
                    // The sets or the efforts first (#903): for a gym
                    // session they are the session.
                    WorkoutDetailSets(details: $sessionDetails, expectsSets: expectsSets(detail.summary))
                    // A map only for a sport that has a route (#904).
                    if let routeDrawing, detail.summary.activity.sport?.descriptor.tracksRoute ?? true {
                        WorkoutDetailRouteMap(drawing: routeDrawing)
                    } else if isLoading, summary.activity.sport?.descriptor.tracksRoute == true {
                        WorkoutDetailPlaceholder(height: 240)
                    }
                    if detail.summary.legs.count > 1 {
                        WorkoutDetailOuting(summary: detail.summary)
                    }
                    // Each kilometre's time, dated by the route (#1213).
                    if let kilometres {
                        WorkoutDetailKilometres(kilometres: kilometres)
                    }
                    if !detail.heartRateSamples.isEmpty {
                        heartRateSection(detail: detail)
                    } else if isLoading {
                        WorkoutDetailPlaceholder(height: 180)
                    }
                    metricsGrid(detail: detail)
                    if let merging, !merging.isEmpty {
                        WorkoutDetailMerge(summary: summary, options: merging)
                    }
                    source(of: detail.summary)
                    if summary.isDeletable {
                        // Apart from « Ouvrir Santé »: a finger aiming at one
                        // never lands on the other.
                        VStack(spacing: 8) {
                            if let deleteFailure {
                                FailureNoticeView(notice: deleteFailure, alignment: .center)
                                    .padding(.horizontal, 32)
                            }
                            deleteButton
                        }
                        .padding(.top, 20)
                    }
                }
                .screenColumn()
                // Clear of the corner buttons.
                .padding(.top, 76)
                .padding(.bottom, 16)
            }
        }
    }

    private func expectsSets(_ summary: WorkoutSummary) -> Bool {
        summary.activity.sport?.descriptor.capabilities.contains(.sets) ?? false
    }

    /// What Santé did not give, and « Réessayer » to read it again.
    private func readFailureNotice(_ notice: FailureNotice) -> some View {
        VStack(spacing: 12) {
            FailureNoticeView(notice: notice, alignment: .center)
            SecondaryButton(title: "Réessayer") { retries += 1 }
        }
        .frame(maxWidth: .infinity)
        .padding(18)
        .fouleeGlass()
    }

    private func hero(detail: WorkoutDetail) -> some View {
        WorkoutDetailHero(detail: detail, figures: SessionFigures.headline(of: detail.summary, details: sessionDetails))
    }

    private func heartRateSection(detail: WorkoutDetail) -> some View {
        WorkoutDetailHeartRate(detail: detail)
    }

    /// The figures the sport decides (#902): no « 0,0 km » under a strength
    /// session, a speed for a ride, a pace per 100 m for a swim. Only those
    /// the hero has not already said (#1312).
    @ViewBuilder
    private func metricsGrid(detail: WorkoutDetail) -> some View {
        // No step count until Santé has answered, rather than « 0 pas ».
        let figures = SessionFigures.remaining(
            of: detail.summary,
            details: sessionDetails,
            steps: self.detail?.stepsCount,
            maxSpeedKmh: detail.maxSpeedKmh
        )
        if !figures.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Text("Statistiques")
                    .sectionEyebrow()
                AdaptiveGrid(columns: 2, accessibilityColumns: 1, spacing: 12) {
                    ForEach(figures) { figure in
                        MetricTile(
                            title: figure.title,
                            value: figure.value,
                            icon: figure.kind.icon,
                            tint: figure.kind.tint,
                            shape: .card,
                            size: .medium,
                            speech: .spoken(label: figure.spokenTitle, value: figure.spokenValue)
                        )
                        .padding(14)
                        .fouleeGlass(cornerRadius: FouleeRadius.inner)
                    }
                }
            }
        }
    }

    /// Santé has the workout, except a Garmin outing Garmin Connect hasn't
    /// written there yet (#479): no link to an empty page then, but why.
    @ViewBuilder
    private func source(of summary: WorkoutSummary) -> some View {
        if GarminPendingOutings.isPending(summary) {
            Text("Garmin Connect l'ajoutera à Santé à sa prochaine synchronisation.")
                .font(FouleeFont.footnote)
                .foregroundStyle(FouleeColor.secondaryText)
                .multilineTextAlignment(.center)
        } else {
            healthAppLink
        }
    }

    /// « Supprimer la séance » (#1048), for a session Foulée wrote only.
    private var deleteButton: some View {
        Button(role: .destructive) {
            isConfirmingDelete = true
        } label: {
            Label("Supprimer la séance", systemImage: FouleeIcon.delete)
                .font(FouleeFont.footnote.weight(.semibold))
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .foregroundStyle(FouleeColor.danger)
        .sensoryFeedback(FouleeHaptic.success, trigger: deletions)
        .confirmationDialog("Supprimer la séance ?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
            Button("Supprimer", role: .destructive) { Task { await delete() } }
            Button("Garder", role: .cancel) {}
        } message: {
            Text("Elle disparaît de Santé et du Bilan, avec ses séries.")
        }
    }

    private func delete() async {
        do {
            try await healthWorkouts.deleteWorkouts(summary.workoutIDs)
        } catch {
            deleteFailure = FailureNotice(.delete, error: error)
            return
        }
        SessionDetailStore.remove(summary.outingLegs)
        deletions += 1
        onDeleted()
        dismiss()
    }

    private var healthAppLink: some View {
        Button {
            UIApplication.shared.open(AppLinks.health)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: FouleeIcon.heart)
                Text("Ouvrir Santé")
            }
            .font(FouleeFont.footnote.weight(.semibold))
            .foregroundStyle(FouleeColor.accentMid)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }

    private func load() async {
        isLoading = true
        readFailure = nil
        defer { isLoading = false }
        do {
            let read = try await healthWorkouts.workoutDetail(summary)
            kilometres = await Self.kilometres(of: read.route)
            routeDrawing = read.route.isEmpty
                ? nil
                : WorkoutDetailRouteMap.Drawing(route: read.route, legs: RouteSegment.sources(of: read.summary))
            detail = read
        } catch {
            readFailure = FailureNotice(.read, error: error)
            detail = nil
        }
    }

    /// Walks every fix of the route, off the main actor (ADR 0006).
    @concurrent
    nonisolated private static func kilometres(of route: [RouteSegment]) async -> RouteKilometres? {
        RouteKilometres.of(route)
    }
}

private struct WorkoutDetailPreview: View {
    init() {
        prepareDependencies { $0.healthWorkouts = .previewValue }
    }
    var body: some View {
        let summary = WorkoutSummary(
            id: UUID(),
            startedAt: Date().addingTimeInterval(-2 * 60 * 60),
            endedAt: Date().addingTimeInterval(-2 * 60 * 60 + 24 * 60),
            durationSeconds: 24 * 60,
            distanceKm: 1.8,
            activeCalories: 142,
            sourceName: "Apple Watch de Matthieu"
        )
        return NavigationStack {
            WorkoutDetailSheet(summary: summary)
        }
    }
}

#Preview { WorkoutDetailPreview() }
