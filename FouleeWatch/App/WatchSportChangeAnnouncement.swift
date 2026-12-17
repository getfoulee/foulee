import FouleeDomain
import SwiftUI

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
}
