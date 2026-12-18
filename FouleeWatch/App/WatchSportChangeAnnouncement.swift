import FouleeDomain
import SwiftUI
import WatchKit

/// A change of sport said by its name (#1323): « Course », « Marche », in the
/// earphones when the iPhone's « Annoncer les kilomètres et les étapes » is
/// on, otherwise to VoiceOver. The haptic and the border tell the eyes and the
/// wrist; with the wrist down and AirPods in, only a voice tells the ears.
///
/// One voice, never both: VoiceOver and the announcer would talk over each
/// other. A change undone within `SportChangeAnnouncement.settle` is not said:
/// the next change cancels the wait.
struct WatchSportChangeAnnouncementModifier: ViewModifier {
    let activity: SessionActivity
    /// The sport last said, the one the session opened with at first.
    @State private var lastSaid: SessionActivity?

    func body(content: Content) -> some View {
        content
            .task(id: activity) {
                guard let said = lastSaid else {
                    lastSaid = activity
                    return
                }
                try? await Task.sleep(for: SportChangeAnnouncement.settle)
                guard !Task.isCancelled,
                      let text = SportChangeAnnouncement.text(current: activity, lastSaid: said) else { return }
                lastSaid = activity
                if WatchSpeech.isEnabled {
                    await WatchSpeech.say(text)
                } else {
                    AccessibilityNotification.Announcement(text).post()
                }
            }
    }
}

extension View {
    /// Say each settled change of `activity` (#1323).
    func sportChangeAnnouncement(_ activity: SessionActivity) -> some View {
        modifier(WatchSportChangeAnnouncementModifier(activity: activity))
    }

    /// Confirm each « Garder » and « Détection auto » (#1329).
    func gaitDetectionAnnouncement(_ gait: GaitDetection?) -> some View {
        modifier(WatchGaitDetectionAnnouncementModifier(gait: gait))
    }
}

/// « Garder » and « Détection auto » confirmed by a tap on the wrist and in
/// words (#1329): « Course gardée », « Détection auto ». The wearer swipes
/// back to the figures at once, so the confirmation has to reach them off
/// Contrôles. The same single voice as a change of sport.
struct WatchGaitDetectionAnnouncementModifier: ViewModifier {
    let gait: GaitDetection?

    func body(content: Content) -> some View {
        content
            .onChange(of: gait?.isKept) { old, new in
                // Only a choice: the control appearing at the start says nothing.
                guard let old, let new, old != new, let gait else { return }
                Task { await WatchHaptics.shared.play(.success) }
                let text = switch gait {
                case .kept(let activity): String(localized: "\(activity.label) gardée")
                case .automatic: String(localized: "Détection auto")
                }
                guard WatchSpeech.isEnabled else { return AccessibilityNotification.Announcement(text).post() }
                Task { await WatchSpeech.say(text) }
            }
    }
}
