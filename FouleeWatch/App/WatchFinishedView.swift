import FouleeDesignSystem
import FouleeDomain
import MapKit
import SwiftUI

/// Post-session summary — quick recap + a button to clear the slate. When the
/// workout could not be saved to Health, says so and offers a retry instead
/// of celebrating a session that never landed.
///
/// **Scrolls**, for the reason the session pages do (issue #241): on a
/// 40 mm wrist, at large text sizes, a bare `VStack` pushed « Réessayer » off
/// the bottom — and on this screen that button is the only way to keep a
/// session that failed to save. The failure line added by issue #256 makes the
/// content taller still, and an error message that costs the user their walk
/// would be a poor trade.
///
/// The main button is pinned below the scroll (ADR 0008), like the home's
/// « Démarrer »: the map and the kilometres made the summary long enough that
/// « OK » came last. After a failed save, « Réessayer » is the pinned one and
/// « Abandonner » closes the scroll: keeping the outing comes first.
///
/// Dropping an unsaved outing asks first (#1324): it used to be one distracted
/// touch on « Terminer » away from gone. The result is felt too, `.success`
/// or `.error` (ADR 0026, D5), once Santé has answered and after each retry.
///
/// It comes as soon as « Arrêter » is touched (#1325), while Santé still
/// saves: a line under « Bravo » says « Enregistrement… », then « Dans
/// Santé », with the days in a row when the iPhone sent them; a failure turns
/// it into « Réessayer ». « OK » waits for Santé, so a failure is never
/// closed unseen.
struct WatchFinishedView: View {
    let metrics: WatchWorkoutMetrics
    /// The whole outing's path, cut by leg (issues #312, #320). Empty when
    /// location was refused or no fix ever came — the recap then simply has no
    /// map.
    var route: [WatchRoutePortion] = []
    var saveFailed: Bool
    /// What to do about a failed save, and what HealthKit actually said
    /// (issues #256, #1301): the title says what did not happen.
    ///
    /// Shown *here*, on the screen where the failure happens. It used to go to
    /// `lastError`, rendered only on the home screen — which `reset()` clears
    /// on the way out, so in practice nobody ever read it. A session died
    /// outdoors on `v1.38` and the one sentence that would have explained why
    /// was produced and thrown away.
    var failure: FailureNotice?
    /// The outing ended itself before the battery could (issue #614).
    var endedOnLowBattery = false
    /// A retry is under way (#1324): the button shows it and takes no tap.
    var isRetrying = false
    /// The first save is under way (#1325): the summary is up, Santé not yet.
    var isSaving = false
    /// Days in a row with the goal met, as the iPhone last sent them (#1325);
    /// 0 when unknown.
    var streak = 0
    var streakIsAtLeast = false
    var onRetry: () -> Void
    var onDone: () -> Void

    @State private var isConfirmingDrop = false
    /// Bumped when a result lands, to play its haptic.
    @State private var resultsFelt = 0

    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: saveFailed ? FouleeIcon.warning : FouleeIcon.done)
                    .font(.system(size: saveFailed ? 32 : 40, weight: .bold))
                    .foregroundStyle(saveFailed ? AnyShapeStyle(FouleeColor.attention) : AnyShapeStyle(Color("AccentColor")))
                    .accessibilityHidden(true)
                // « Sortie » outdoors, « Séance » in a gym or a pool (#1023):
                // this line already wraps to two on the smallest watch.
                Text(saveFailed ? notSavedText : "Bravo")
                    .font(saveFailed ? .caption : .headline)
                    .multilineTextAlignment(.center)
                if !saveFailed {
                    healthStatus
                }
                VStack(spacing: 2) {
                    Text(metrics.elapsed.walkClockText)
                        .scaledNumericFont(size: 22, weight: .semibold)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text(figuresText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(effortText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(summarySpokenText)
                // The SWOLF kept as swimmers know it, with what it means (#1299).
                if metrics.pool != nil, metrics.swolf != nil {
                    Text("SWOLF : tes secondes et tes mouvements par longueur. Plus il est bas, mieux tu nages.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                if let recap = metrics.strength?.recap, !recap.isEmpty {
                    strengthRecap(recap)
                }
                if !metrics.perSport.isEmpty {
                    breakdown
                }
                if WatchRouteLine.isDrawable(route), !saveFailed {
                    map
                }
                if !metrics.splits.isEmpty, !saveFailed {
                    kilometres
                }
                if let reasonText {
                    reason(reasonText)
                }
                if saveFailed, let detail = failure?.shownDetail {
                    Text(verbatim: detail)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .multilineTextAlignment(.center)
                }
                if saveFailed {
                    Button(role: .destructive) {
                        isConfirmingDrop = true
                    } label: {
                        Text("Abandonner")
                            .frame(maxWidth: .infinity)
                    }
                    .disabled(isRetrying)
                    .padding(.top, 10)
                }
            }
            .padding(.horizontal, 8)
        }
        .pinnedAction { primaryButton }
        // The iPhone's words for the same choice. « Réessayer » is the way
        // out that keeps the outing: with the cancel role, watchOS adds no
        // « Annuler » of its own beside it.
        .confirmationDialog(dropTitle, isPresented: $isConfirmingDrop, titleVisibility: .visible) {
            Button("Abandonner", role: .destructive, action: onDone)
            Button("Réessayer", role: .cancel, action: onRetry)
        } message: {
            Text("Elle ne sera pas dans Santé.")
        }
        .onAppear { if !isWaitingOnHealth { resultsFelt += 1 } }
        .onChange(of: isWaitingOnHealth) { wasWaiting, waiting in
            if wasWaiting, !waiting { resultsFelt += 1 }
        }
        .sensoryFeedback(trigger: resultsFelt) { _, _ in
            saveFailed ? FouleeHaptic.error : FouleeHaptic.success
        }
    }

    /// What to print under the summary, if anything.
    ///
    /// A computed property rather than a condition buried in `body`, because
    /// this is the rule worth pinning: the message appears **only** on a
    /// failure. A success that printed a stale error would be worse than one
    /// that printed nothing — and `lastError` outlives the failure that set it,
    /// so the guard is load-bearing, not decorative.
    var reasonText: String? {
        if saveFailed { return failure?.remedyText }
        guard endedOnLowBattery else { return nil }
        return isOuting
            ? String(localized: "Batterie presque vide : ta sortie est arrêtée et enregistrée.")
            : String(localized: "Batterie presque vide : ta séance est arrêtée et enregistrée.")
    }

    /// « sortie » outdoors, « séance » in a gym or a pool (#1023).
    private var isOuting: Bool { metrics.activity.sport.descriptor.isOuting }

    /// The iPhone's question after a failed save (ADR 0029 D9).
    private var dropTitle: LocalizedStringKey {
        isOuting ? "Abandonner cette sortie ?" : "Abandonner cette séance ?"
    }

    private var notSavedText: LocalizedStringKey {
        isOuting ? "Sortie non enregistrée dans Santé" : "Séance non enregistrée dans Santé"
    }

    /// « 3 100 pas · 2,40 km · ↑ 120 m · ↓ 115 m »: the climb and the
    /// descent when the barometer measured them (issues #535, #565).
    ///
    /// Only the figures the sport measures: no « 0 pas » for a ride or yoga,
    /// lengths, metres and the SWOLF for a swim (#751).
    /// « 12 séries », or under a routine « 12 séries sur 13 prévues » (#884).
    static func setsText(_ strength: StrengthStatus) -> String {
        guard let planned = strength.plannedCount else { return String(localized: "\(strength.sets) séries") }
        return String(localized: "\(strength.sets) séries sur \(planned) prévues")
    }

    var figuresText: String {
        let descriptor = metrics.activity.sport.descriptor
        if metrics.pool != nil {
            let swim = [
                String(localized: "\(metrics.laps) longueurs"),
                "\(Int(metrics.distanceMeters.rounded())) m",
                metrics.swolf.map { String(localized: "SWOLF \($0)") }
            ]
            return swim.compactMap { $0 }.joined(separator: " · ")
        }
        var parts: [String] = []
        if let runs = metrics.runs { parts.append(String(localized: "\(runs) descentes")) }
        if let strength = metrics.strength { parts.append(Self.setsText(strength)) }
        if let efforts = metrics.intervals?.effortsDone { parts.append(String(localized: "\(efforts) répétitions")) }
        if descriptor.capabilities.contains(.steps) { parts.append(String(localized: "\(metrics.steps.groupedText()) pas")) }
        if descriptor.measuresDistance { parts.append(metrics.distanceKm.kmText()) }
        if let elevation = Elevation(ascent: metrics.climbMeters, descent: metrics.descentMeters).text {
            parts.append(elevation)
        }
        return parts.joined(separator: " · ")
    }

    /// « 6'10"/km · 210 kcal · 132 bpm moy. » (#1022): how hard, for every
    /// sport, the pace for one told by it.
    var effortText: String {
        [
            metrics.averagePaceText,
            metrics.activeCalories > 0 ? MetricID.calories.formattedWithUnit(Double(metrics.activeCalories)) : nil,
            metrics.averageHeartRate.map { String(localized: "\($0) bpm moy.") }
        ]
        .compactMap { $0 }
        .joined(separator: " · ")
    }

    /// The clock and the figures as VoiceOver says them (issue #600): « 25
    /// minutes et 12 secondes, 3 100 pas, 2,4 kilomètres, 120 mètres de
    /// montée ». « 25:12 » alone is read as a time of day, « ↑ » as an arrow.
    var summarySpokenText: String {
        let descriptor = metrics.activity.sport.descriptor
        if metrics.pool != nil {
            return [
                spokenDurationText(seconds: metrics.elapsed),
                String(localized: "\(metrics.laps) longueurs"),
                String(localized: "\(Int(metrics.distanceMeters.rounded())) mètres"),
                metrics.swolf.map { String(localized: "SWOLF \($0)") }
            ]
            .compactMap { $0 }
            .joined(separator: ", ")
        }
        return [
            spokenDurationText(seconds: metrics.elapsed),
            metrics.runs.map { String(localized: "\($0) descentes") },
            metrics.strength.map(Self.setsText),
            metrics.intervals.map { String(localized: "\($0.effortsDone) répétitions") },
            descriptor.capabilities.contains(.steps) ? MetricID.steps.spokenText(Double(metrics.steps)) : nil,
            descriptor.measuresDistance ? MetricID.distance.spokenText(metrics.distanceKm) : nil,
            Elevation(ascent: metrics.climbMeters, descent: metrics.descentMeters).spokenText,
            metrics.distanceKm > 0 && metrics.averagePaceText != nil
                ? spokenPaceText(secondsPerKm: metrics.elapsed / metrics.distanceKm) : nil,
            metrics.activeCalories > 0 ? MetricID.calories.spokenText(Double(metrics.activeCalories)) : nil,
            metrics.averageHeartRate.map { String(localized: "fréquence cardiaque moyenne \($0) battements par minute") }
        ]
        .compactMap { $0 }
        .joined(separator: ", ")
    }

    /// One line per sport, when the outing changed sport (issue #265).
    ///
    /// A change ends one `HKWorkout` and opens another, so Santé shows a walk
    /// *and* a run — and this is where that is said before the wearer goes
    /// looking. Absent from a single-sport outing: the totals above already say
    /// it, and repeating them would be noise on a screen that has none to
    /// spare.
    private var breakdown: some View {
        VStack(spacing: 2) {
            Divider()
                .padding(.vertical, 2)
            ForEach(metrics.perSport) { sport in
                // One literal, never a `+` concatenation: the image only
                // renders when the whole thing is a single text interpolation.
                Text("\(Image(systemName: sport.activity.icon)) \(sport.text)")
                    .font(.caption2)
                    .monospacedDigit()
                    .multilineTextAlignment(.center)
                    .accessibilityLabel(sport.spokenText)
            }
        }
        .foregroundStyle(.secondary)
    }

    /// The outing from end to end (issue #312).
    ///
    /// **A picture, not a map**: no interaction and no hit testing, because
    /// this screen scrolls and a map would take the drag for itself. The camera
    /// fits the line, not the wearer — the outing is over, the route is the
    /// subject.
    ///
    /// Hidden when the save failed, on the argument the kilometres make below:
    /// nothing may push « Réessayer » further down.
    private var map: some View {
        Map(initialPosition: WatchRouteLine.camera(fitting: route), interactionModes: []) {
            WatchRouteLine(portions: route)
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
        .frame(height: 90)
        .clipShape(RoundedRectangle(cornerRadius: FouleeRadius.chip))
        .allowsHitTesting(false)
        .padding(.top, 4)
        .accessibilityLabel("Carte")
    }

    /// Each kilometre and what it cost (issue #301).
    ///
    /// **Here rather than on the session screen**, and not for want of room:
    /// a list that grows every kilometre has no fixed height, and this screen
    /// already scrolls by design (issue #241). It is also the only screen in
    /// the app no App Store board photographs, so it costs no page, no swipe
    /// and no seed.
    ///
    /// **Hidden when the save failed.** That path already carries an icon, a
    /// two-line title, HealthKit's own message and two buttons, and
    /// « Réessayer » is the only way to keep a sortie that did not land. A list
    /// of kilometres pushing it further down would be splits winning an
    /// argument against the workout itself.
    ///
    /// No sport beside a kilometre: a boundary is a fact of the outing, and one
    /// that straddles a change of sport belongs to neither.
    private var kilometres: some View {
        VStack(spacing: 2) {
            Divider()
                .padding(.vertical, 2)
            ForEach(metrics.splits) { split in
                // mm:ss and never tenths: a boundary is interpolated between
                // two deliveries, so the second it lands on is already the
                // finest thing worth stating.
                Text("km \(split.kilometre) · \(split.duration.walkClockText)")
                    .font(.caption2)
                    .monospacedDigit()
            }
        }
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            metrics.splits
                .map { String(localized: "Kilomètre \($0.kilometre) en \(spokenDurationText(seconds: $0.duration))") }
                .joined(separator: ", ")
        )
    }

    /// What to do, or why the outing ended itself. HealthKit's own sentence
    /// follows a failure, unrephrased, for a report: the only evidence a
    /// wrist can produce, never on its own any more (#1301).
    private func reason(_ message: String) -> some View {
        Text(message)
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .padding(.top, 4)
    }

    /// « Réessayer » after a failed save, « OK » otherwise; « Enregistrement… »
    /// with a spinner while a retry runs (#1324).
    private var primaryButton: some View {
        Button(action: saveFailed ? onRetry : onDone) {
            Group {
                if isRetrying {
                    HStack(spacing: 6) {
                        ProgressView()
                            .frame(width: 18, height: 18)
                        Text("Enregistrement…")
                    }
                } else {
                    Text(saveFailed ? "Réessayer" : "OK")
                }
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .tint(Color("AccentColor"))
        // « OK » waits for Santé (#1325): closed during the save, a failure
        // would leave no « Réessayer ».
        .disabled(isWaitingOnHealth)
        .handGestureShortcut(.primaryAction)
    }
}

extension WatchFinishedView {
    /// Santé has not answered yet, on the first save or a retry.
    fileprivate var isWaitingOnHealth: Bool { isSaving || isRetrying }

    /// « 13 j d'affilée » under « Dans Santé », once saved and when the iPhone
    /// sent the days in a row (#1325).
    var streakText: String? {
        guard !isSaving, !saveFailed, streak > 0 else { return nil }
        return StreakText.inARow(streak, isAtLeast: streakIsAtLeast)
    }

    /// « Enregistrement… » until Santé answers, then « Dans Santé » (#1325).
    fileprivate var healthStatus: some View {
        VStack(spacing: 2) {
            HStack(spacing: 4) {
                if isSaving {
                    ProgressView()
                        .frame(width: 14, height: 14)
                    Text("Enregistrement…")
                } else {
                    Image(systemName: FouleeIcon.heart)
                        .foregroundStyle(MetricPalette.heartRate)
                        .accessibilityHidden(true)
                    Text("Dans Santé")
                }
            }
            .font(.caption2)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(.quaternary, in: Capsule())
            .accessibilityElement(children: .combine)
            if let streakText {
                Text(streakText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .accessibilityLabel(spokenStreakText(days: streak, isAtLeast: streakIsAtLeast))
            }
        }
    }

    /// Each exercise and its sets, in the order done (#997).
    fileprivate func strengthRecap(_ lines: [StrengthRecapLine]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                VStack(alignment: .leading, spacing: 0) {
                    Text(line.name)
                        .font(.footnote.weight(.semibold))
                        .lineLimit(2)
                    Text(line.sets)
                        .font(.footnote)
                        .monospacedDigit()
                        .foregroundStyle(SessionActivity.strength.tint)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(line.name) : \(line.spoken)"))
            }
        }
    }
}
