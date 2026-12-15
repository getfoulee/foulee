import FouleeDomain
import FouleeHealth

/// The watch's announcements (#1051, #1143), said by the shared
/// `SpokenAnnouncer`: only when the iPhone's « Annoncer les kilomètres et les
/// étapes » is on.
enum WatchSpeech {
    /// Whether the announcements are on, from the iPhone's settings.
    static var isEnabled: Bool { WatchSyncStore.read()?.announcesKilometres == true }

    static func say(_ text: String) async {
        guard isEnabled else { return }
        await SpokenAnnouncer.shared.say(text)
    }
}
