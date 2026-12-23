import Foundation

/// A call that failed, told as what did not happen and what to do about it
/// (issue #1301), on the model of `DegradedState`.
///
/// The system's own sentence (« The operation couldn't be completed ») never
/// reaches a screen on its own: it stays as `detail`, printed small under the
/// message for a bug report. The message is picked from a closed list, by the
/// step that failed and by what the error says went wrong.
nonisolated public struct FailureNotice: Hashable, Sendable {
    /// What Foulée was doing.
    public enum Step: Hashable, Sendable, CaseIterable {
        /// Reading a page that has no pull to refresh: a session's detail,
        /// the water history.
        case read
        /// Reading a page the user can pull down to read again.
        case refresh
        /// Opening a session.
        case start
        /// Changing sport mid-outing: the leg in flight could not close, so
        /// the outing goes on with the sport it had.
        case changeSport
        /// Measuring an outing that carries on: a leg that could not open.
        case record
        /// Writing the session to Santé.
        case save
        /// Writing a glass of water to Santé (#1449).
        case logWater
        /// Deleting a session from Santé.
        case delete
    }

    /// What went wrong, in the terms a remedy needs.
    public enum Cause: Hashable, Sendable, CaseIterable {
        /// Santé refused, or was never asked.
        case denied
        /// The device is locked: Santé's store cannot be opened.
        case locked
        /// Santé did not answer before the deadline (`Deadline.Expired`).
        case timedOut
        /// Santé is not there, or is restricted, on this device.
        case unavailable
        case other
    }

    public let step: Step
    public let cause: Cause
    /// « sortie » outdoors, « séance » elsewhere (ADR 0030).
    public let isOuting: Bool
    /// The system's reason, for a bug report: never shown alone.
    public let detail: String?

    public init(_ step: Step, cause: Cause, isOuting: Bool = false, detail: String? = nil) {
        self.step = step
        self.cause = cause
        self.isOuting = isOuting
        self.detail = detail
    }

    /// The notice for `error`, its own sentence kept as the detail.
    public init(_ step: Step, error: any Error, isOuting: Bool = false) {
        self.init(step, cause: Cause(error), isOuting: isOuting, detail: error.localizedDescription)
    }

    /// What did not happen, then what to do: the text of a screen with room
    /// for one sentence.
    public var message: String { "\(problem) \(remedyText)" }

    /// The detail, when it says something the message does not.
    public var shownDetail: String? {
        guard let detail, !detail.isEmpty, detail != message, detail != problem else { return nil }
        return detail
    }

    /// Where the fix lives, for a screen that can open it. A refusal is fixed
    /// in Santé; so is a save or a deletion that Santé would not do.
    public var remedy: DegradedState.Remedy? {
        switch (step, cause) {
        case (_, .denied), (.save, _), (.logWater, _), (.delete, _): .openHealth
        default: nil
        }
    }

    /// What did not happen.
    public var problem: String {
        switch step {
        case .read: kitText("Santé n'a pas répondu.")
        case .refresh: kitText("Santé ne répond pas.")
        case .start:
            if isOuting { kitText("La sortie n'a pas démarré.") } else { kitText("La séance n'a pas démarré.") }
        case .changeSport: kitText("Le sport n'a pas changé.")
        case .record: kitText("La mesure s'est arrêtée.")
        case .save:
            if isOuting { kitText("Sortie non enregistrée dans Santé.") } else { kitText("Séance non enregistrée dans Santé.") }
        case .logWater: kitText("Verre non enregistré dans Santé.")
        case .delete: kitText("Santé n'a pas supprimé la séance.")
        }
    }

    /// What to do: alone under a title that already says what did not happen.
    public var remedyText: String {
        switch (step, cause) {
        case (.read, .denied), (.refresh, .denied):
            kitText("Vérifie que Foulée peut lire tes données dans Santé.")
        case (.save, .denied), (.save, .timedOut), (.save, .other),
             (.logWater, .denied), (.logWater, .timedOut), (.logWater, .other):
            kitText("Vérifie que Foulée peut écrire dans Santé.")
        case (_, .denied):
            kitText("Vérifie que Foulée peut écrire dans Santé, puis réessaie.")
        case (_, .locked):
            Self.unlockText
        case (_, .unavailable):
            Self.restartText
        case (.read, _):
            kitText("Ferme et rouvre cette page pour réessayer.")
        case (.refresh, _):
            kitText("Tire vers le bas pour réessayer.")
        case (.start, _), (.changeSport, _):
            kitText("Réessaie dans un moment.")
        case (.record, _):
            if isOuting {
                kitText("Arrête la sortie pour garder ce qui est mesuré.")
            } else {
                kitText("Arrête la séance pour garder ce qui est mesuré.")
            }
        case (.delete, _):
            kitText("Réessaie, ou supprime-la depuis Santé.")
        }
    }

    /// The device the message is read on.
    private static var unlockText: String {
        #if os(watchOS)
        kitText("Déverrouille ta montre, puis réessaie.")
        #else
        kitText("Déverrouille ton iPhone, puis réessaie.")
        #endif
    }

    private static var restartText: String {
        #if os(watchOS)
        kitText("Redémarre ta montre, puis réessaie.")
        #else
        kitText("Redémarre ton iPhone, puis réessaie.")
        #endif
    }
}

nonisolated public extension FailureNotice.Cause {
    /// HealthKit's error codes, read from the domain rather than `HKError` so
    /// the choice stays testable on macOS.
    init(_ error: any Error) {
        if error is Deadline.Expired {
            self = .timedOut
            return
        }
        let error = error as NSError
        guard error.domain == Self.healthKitDomain else {
            self = .other
            return
        }
        switch error.code {
        // errorHealthDataUnavailable, errorHealthDataRestricted
        case 1, 2: self = .unavailable
        // errorAuthorizationDenied, errorAuthorizationNotDetermined
        case 4, 5: self = .denied
        // errorDatabaseInaccessible: the device is locked.
        case 6: self = .locked
        default: self = .other
        }
    }

    /// `HKErrorDomain`.
    static let healthKitDomain = "com.apple.healthkit"
}
