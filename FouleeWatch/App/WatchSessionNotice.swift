import FouleeDesignSystem
import FouleeDomain
import SwiftUI
import WatchKit

/// What the session tells on its own, without a tap (#1332): nothing about
/// the outing changes or ends without a word.
nonisolated enum WatchSessionNotice: Equatable, Sendable {
    /// The session outlived the app and was picked up again.
    case resumed
    /// The battery reached `BatteryReading.lowLevel`: the outing will end at
    /// `criticalLevel`.
    case lowBattery(isOuting: Bool)

    var text: String {
        switch self {
        case .resumed: String(localized: "Séance reprise")
        case .lowBattery(let isOuting): SpokenCue.lowBattery(isOuting: isOuting)
        }
    }

    var systemImage: String {
        switch self {
        case .resumed: FouleeIcon.play
        case .lowBattery: FouleeIcon.warning
        }
    }

    /// Felt as it comes: a pick-up is no new start (`.start` was said when
    /// the session first began), a low battery is a warning.
    var haptic: WKHapticType {
        switch self {
        case .resumed: .success
        case .lowBattery: .notification
        }
    }
}

/// The notice, over every page for `shownFor`, felt and, for the battery,
/// said aloud when the iPhone's announcements are on (VoiceOver otherwise).
/// The first page of a session plays its start haptic here too: a session
/// picked up plays the notice's instead, never both.
struct WatchSessionNoticeModifier: ViewModifier {
    let notice: WatchSessionNotice?
    @State private var shown: WatchSessionNotice?

    static let shownFor: Duration = .seconds(5)

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .top) {
                if let shown {
                    banner(shown)
                        .onTapGesture { self.shown = nil }
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .animation(.easeOut(duration: 0.25), value: shown)
            .onAppear {
                // The session is on (#912), or picked up (#1332).
                WKInterfaceDevice.current().play(notice?.haptic ?? .start)
            }
            .task(id: notice) {
                guard let notice else { return }
                shown = notice
                if case .lowBattery = notice {
                    WKInterfaceDevice.current().play(notice.haptic)
                    if WatchSpeech.isEnabled {
                        await WatchSpeech.say(notice.text)
                    } else {
                        AccessibilityNotification.Announcement(notice.text).post()
                    }
                }
                try? await Task.sleep(for: Self.shownFor)
                guard !Task.isCancelled else { return }
                shown = nil
            }
    }

    private func banner(_ notice: WatchSessionNotice) -> some View {
        Label(notice.text, systemImage: notice.systemImage)
            .font(.caption2.weight(.semibold))
            .foregroundStyle(notice == .resumed ? FouleeColor.resume : FouleeColor.attention)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.regularMaterial, in: .rect(cornerRadius: FouleeRadius.chip))
            .padding(.horizontal, 4)
    }
}

extension View {
    /// Show and feel what the session tells on its own (#1332).
    func sessionNotice(_ notice: WatchSessionNotice?) -> some View {
        modifier(WatchSessionNoticeModifier(notice: notice))
    }
}
