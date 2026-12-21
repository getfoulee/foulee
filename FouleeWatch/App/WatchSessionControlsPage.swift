import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// One page, one job: pause or stop the session (issues #274, #384).
///
/// It carries a clock too, at two thirds the size of the one next door. Not
/// decoration — a page whose only content is a destructive button gives no clue
/// which session it would end. Keeping the elapsed time in view keeps the two
/// pages continuous.
///
/// Laid out as the Exercice app lays its own out (ADR 0008): left of
/// « Séance », two round buttons side by side, « Arrêter » first and « Pause »
/// beside it, each named underneath, « Verrouiller » under them (#1326), and
/// for a walk or a run « Garder » under the lock (#1329). A
/// wearer who knows the Exercice app reaches for the same place on the same
/// page.
struct WatchSessionControlsPage: View {
    let metrics: WatchWorkoutMetrics
    var isSaving = false
    var onTogglePause: () -> Void = {}
    /// « Suivant » of a triathlon (#754).
    var onNextStage: () -> Void = {}
    /// The rest between sets, chosen here (#876).
    var onChooseRest: (RestDuration) -> Void = { _ in }
    /// The next step of an interval plan (#880).
    var onNextInterval: () -> Void = {}
    /// A routine's « Passer l'exercice » and « Ajouter une série » (#884).
    var onSkipExercise: () -> Void = {}
    var onAddSet: () -> Void = {}
    /// The screen locked against rain, sweat and sleeves (#1326).
    var onLock: () -> Void = {}
    /// « Garder : Course » and « Détection auto » (#1329).
    var onKeepSport: () -> Void = {}
    var onDetectSport: () -> Void = {}
    var onStop: () -> Void
    /// « Annuler la séance » (#1047), while nothing of the session is saved
    /// yet; `nil` greys it, with the reason (#1332).
    var onDiscard: (() -> Void)?

    @State private var isChoosingRest = false
    @State private var isConfirmingDiscard = false

    var body: some View {
        ScrollView {
            VStack(spacing: 10) {
                WatchSessionClock(metrics: metrics, size: 22)
                    .foregroundStyle(.secondary)

                HStack(alignment: .top, spacing: 16) {
                    WatchControlButton(
                        title: "Arrêter",
                        systemImage: FouleeIcon.close,
                        tint: FouleeColor.stop,
                        role: .destructive,
                        action: onStop
                    )
                    WatchControlButton(
                        title: metrics.isPaused ? "Reprendre" : "Pause",
                        systemImage: metrics.isPaused ? FouleeIcon.play : FouleeIcon.pause,
                        tint: metrics.isPaused ? FouleeColor.resume : FouleeColor.pausing,
                        action: onTogglePause
                    )
                }
                // A second tap while the outing saves would read as « it did
                // not work » (issue #380): the store ignores it, and so does this.
                .disabled(isSaving)

                // Under the two, as the Exercice app's lock (#1326): three
                // round buttons do not fit side by side on a 40 mm. The crown
                // unlocks it.
                WatchControlButton(
                    title: "Verrouiller",
                    systemImage: FouleeIcon.lock,
                    tint: FouleeColor.onward,
                    action: onLock
                )
                .accessibilityHint(Text("Tourne la couronne pour déverrouiller"))
                .disabled(isSaving)

                // A walk or a run (#1329): the wearer overrides the detection
                // for the rest of the outing, or hands it back.
                if let gait = metrics.gaitDetection {
                    gaitControl(gait)
                        .disabled(isSaving)
                }

                // A triathlon's next stage (#754), named: « Transition 1 »,
                // « Vélo »… Under the two, the Exercice app's « Suivant ».
                if let next = metrics.triathlon?.stage.next {
                    WatchControlButton(
                        title: "Suivant : \(next.label)",
                        systemImage: FouleeIcon.skip,
                        tint: FouleeColor.onward,
                        action: onNextStage
                    )
                    .disabled(isSaving)
                }

                // An interval plan's next step (#880), whatever its goal.
                if let step = metrics.intervals?.step {
                    WatchControlButton(
                        title: "Étape suivante",
                        systemImage: FouleeIcon.skip,
                        tint: step.kind.tint,
                        action: onNextInterval
                    )
                    .disabled(isSaving)
                }

                // A routine under way (#884): change it as the session goes.
                if metrics.strength?.planned != nil {
                    HStack(alignment: .top, spacing: 16) {
                        WatchControlButton(
                            title: "Passer l'exercice",
                            systemImage: FouleeIcon.next,
                            tint: SessionActivity.strength.tint,
                            action: onSkipExercise
                        )
                        WatchControlButton(
                            title: "Ajouter une série",
                            systemImage: FouleeIcon.add,
                            tint: SessionActivity.strength.tint,
                            action: onAddSet
                        )
                    }
                    .disabled(isSaving)
                }

                // A strength session's rest (#876), kept for the next one.
                if let rest = metrics.strength?.rest {
                    WatchControlButton(
                        title: "Repos : \(rest.label())",
                        systemImage: FouleeIcon.timer,
                        tint: SessionActivity.strength.tint,
                        action: { isChoosingRest = true }
                    )
                    .disabled(isSaving)
                }

                // Last, under everything else (#1047): a sport tapped by
                // mistake leaves no workout behind. Once a part is saved it
                // stays, greyed with the reason, rather than vanish (#1332).
                Button("Annuler la séance", systemImage: FouleeIcon.delete, role: .destructive) {
                    isConfirmingDiscard = true
                }
                .disabled(isSaving || onDiscard == nil)
                .padding(.top, 6)
                if onDiscard == nil && !isSaving {
                    Text("Une partie est déjà dans Santé")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 8)
        }
        .confirmationDialog("Annuler la séance ?", isPresented: $isConfirmingDiscard, titleVisibility: .visible) {
            Button("Annuler la séance", role: .destructive) { onDiscard?() }
            Button("Continuer la séance", role: .cancel) {}
        } message: {
            Text("Rien ne sera enregistré dans Santé.")
        }
        .sheet(isPresented: $isChoosingRest) {
            if let rest = metrics.strength?.rest {
                WatchRestPicker(current: rest) { chosen in
                    onChooseRest(chosen)
                    isChoosingRest = false
                }
            }
        }
        .sessionPage("Contrôles")
    }

    @ViewBuilder
    private func gaitControl(_ gait: GaitDetection) -> some View {
        switch gait {
        case .automatic(let recording):
            WatchControlButton(
                title: "Garder : \(recording.label)",
                systemImage: recording.icon,
                tint: recording.tint,
                action: onKeepSport
            )
            .accessibilityHint(Text("Plus de changement de sport jusqu'à la fin"))
        case .kept:
            WatchControlButton(
                title: "Détection auto",
                systemImage: FouleeIcon.swap,
                tint: FouleeColor.onward,
                action: onDetectSport
            )
            .accessibilityHint(Text("Ta montre suit de nouveau ton allure"))
        }
    }
}

/// A round control with its name underneath, the shape of the Exercice app's
/// own (ADR 0008). Shared by the wrist's session and the phone's.
///
/// The button is named for VoiceOver and the caption hidden from it, so the
/// control reads once, as « Arrêter », and a UI test finds it by that name.
struct WatchControlButton: View {
    var title: LocalizedStringResource
    var systemImage: String
    var tint: Color
    var role: ButtonRole?
    var action: () -> Void

    var body: some View {
        VStack(spacing: 4) {
            Button(role: role, action: action) {
                Image(systemName: systemImage)
                    .font(.title3.weight(.bold))
                    .frame(width: 52, height: 52)
            }
            .buttonBorderShape(.circle)
            .tint(tint)
            .accessibilityLabel(Text(title))
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity)
    }
}

/// Shown over the session from the tap on « Arrêter » until the summary
/// (issue #380): ending the workout and writing it, route included, to Santé
/// takes a few seconds, and a screen that does not move in the meantime reads
/// as a tap that was missed.
///
/// « Annuler la séance » shows « Annulation… » alone (#1324): « Ta sortie part
/// dans Santé » right after « Rien ne sera enregistré » said the opposite.
struct WatchSavingView: View {
    /// The sport being saved, for its word (#1023).
    var activity: SessionActivity
    var isDiscarding = false

    var body: some View {
        VStack(spacing: 8) {
            ProgressView()
            Text(isDiscarding ? "Annulation…" : "Enregistrement…")
                .font(.headline)
            if !isDiscarding {
                Text(activity.sport.descriptor.isOuting ? "Ta sortie part dans Santé" : "Ta séance part dans Santé")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.85))
        .accessibilityElement(children: .combine)
    }
}
