import FouleeDomain
import Foundation
import Observation
@preconcurrency import WatchConnectivity

/// The phone's session in flight, as the wrist shows it (issue #342).
///
/// Fed by `WatchSyncReceiver` — live messages while the phone is reachable,
/// the application context otherwise — and able to send the phone a command.
/// A singleton because the state lands in the receiver, which has no screen,
/// while the screen that shows it may not exist yet.
@Observable
final class WatchPhoneSession {
    static let shared = WatchPhoneSession()

    /// Past this without news, a session under way is taken for gone: the
    /// phone app was killed, or the phone left with its owner. The phone
    /// retells it every 3 s while it can reach the wrist, so a minute of
    /// silence frees the watch's home for its own start (#1008).
    static let staleAfter: TimeInterval = 60
    /// A pause is told once, when it starts: its silence is no sign of a
    /// phone gone, and « Masquer » is there to let it go.
    static let pausedStaleAfter: TimeInterval = 15 * 60
    /// Past this without news, the phone is quiet: « Masquer » is offered.
    static let quietAfter: TimeInterval = 10

    /// The newest state the phone sent, whatever its age.
    private(set) var snapshot: SessionSnapshot?
    /// A command is on its way to the phone.
    private(set) var isSending = false
    /// Why the last command was not carried out.
    private(set) var errorMessage: String?

    /// How many sessions shown on the wrist the phone said were over since
    /// launch: the home says each end once. A phone gone silent is not one.
    private(set) var endings = 0

    /// When the session hidden with « Masquer » was last told; it comes back
    /// with the phone's next word.
    private var hiddenAt: Date?

    @ObservationIgnored private let sender: PhoneCommandSender

    init(sender: PhoneCommandSender = .live) {
        self.sender = sender
    }

    /// What the phone said. Newest wins: a context and a live message can
    /// carry the same session in either order. `nil` — no session — always
    /// wins, so a session the phone let go of never lingers here. `now` is
    /// when the word arrived: it tells whether the session was still shown.
    func receive(_ snapshot: SessionSnapshot?, at now: Date) {
        // Still on screen when the phone says it is over: the end is told.
        let wasShown = shown(at: now) != nil
        guard let snapshot else {
            if wasShown { endings += 1 }
            self.snapshot = nil
            return
        }
        if let current = self.snapshot, current.sentAt > snapshot.sentAt { return }
        if snapshot.isEnded, wasShown { endings += 1 }
        // The iPhone leaves the route out while it has not grown.
        self.snapshot = snapshot.keepingRoute(of: self.snapshot)
    }

    /// The session to show, if any: not ended, not gone stale, and not
    /// hidden since the phone last spoke.
    func shown(at now: Date) -> SessionSnapshot? {
        guard let snapshot, snapshot.phase != .ended,
              hiddenAt.map({ snapshot.sentAt > $0 }) ?? true,
              now.timeIntervalSince(snapshot.sentAt) <= (snapshot.phase == .paused ? Self.pausedStaleAfter : Self.staleAfter)
        else { return nil }
        return snapshot
    }

    /// Whether the session shown has gone quiet at `now`: « Masquer » then
    /// lets the wrist go back to its home (#1008).
    func isQuiet(at now: Date) -> Bool {
        shown(at: now).map { now.timeIntervalSince($0.sentAt) > Self.quietAfter } ?? false
    }

    /// « Masquer »: the session shown leaves the wrist until the phone tells
    /// it again.
    func hide() {
        hiddenAt = snapshot?.sentAt
        errorMessage = nil
    }

    /// Ask the phone to pause, resume or stop. The screen changes when the
    /// phone says the session did, not when the button is tapped.
    func send(_ command: PhoneSessionCommand) async {
        guard !isSending else { return }
        isSending = true
        errorMessage = nil
        defer { isSending = false }
        do {
            if try await sender.send(command) == false {
                errorMessage = String(localized: "La séance de l'iPhone est déjà terminée.")
            }
        } catch {
            FouleeLog.session.error(
                "commande iPhone impossible : \(error.localizedDescription, privacy: .public)"
            )
            errorMessage = String(localized: "iPhone injoignable. Rapproche-le de ta montre.")
        }
    }
}

/// Sending the phone a command, as one injectable closure (issue #342).
///
/// `WCSession.sendMessage` wakes the iPhone app in the background. Nothing
/// about it runs in a simulator — hence the seam.
nonisolated struct PhoneCommandSender: Sendable {
    /// Whether the phone carried the command out. Throws when it cannot be
    /// reached.
    var send: @Sendable (PhoneSessionCommand) async throws -> Bool

    static let live = PhoneCommandSender { command in
        try await withCheckedThrowingContinuation { continuation in
            WCSession.default.sendMessage(
                [PhoneSessionKey.command: command.rawValue],
                replyHandler: { reply in
                    continuation.resume(returning: reply[PhoneSessionKey.done] as? Bool ?? false)
                },
                errorHandler: { continuation.resume(throwing: $0) }
            )
        }
    }
}
