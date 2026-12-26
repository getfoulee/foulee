import Foundation

/// The onboarding screens, in order.
///
/// The flow is linear with no back navigation, so "which screen" is only a
/// rank — but until #221 that rank lived as four independent literals: a
/// `default:` catch-all in the flow's switch, a `min(step + 1, 2)` clamp, the
/// indicator's `total = 3`, and one `step:` number per screen. Nothing tied
/// them together, and the catch-all was the dangerous one: it rendered the
/// permissions screen for *every* index above 1, so adding a fourth screen
/// would have produced a ghost screen at runtime instead of a compile error.
///
/// One enum removes all four. The switch over it is exhaustive (a new case
/// fails the build until it has a screen), the clamp becomes "there is no
/// next case", and the indicator counts `allCases` instead of hardcoding a
/// total. Adding or reordering a step is now a single edit here.
nonisolated enum OnboardingStep: Int, CaseIterable {
    case welcome
    case activity
    case goal
    case permissions

    /// The next screen, or self on the last one — the flow only ever moves
    /// forward, and the final screen finishes instead of advancing.
    var next: OnboardingStep {
        OnboardingStep(rawValue: rawValue + 1) ?? self
    }

    /// The steps the indicator counts. The welcome is a cover with no
    /// indicator, so the first one seen is step 1.
    static let numbered = allCases.filter { $0 != .welcome }

    /// The step's rank among `numbered`, from 1.
    var number: Int {
        (Self.numbered.firstIndex(of: self) ?? 0) + 1
    }
}

/// Where the flow stands, and when it last moved.
///
/// A second « Continuer » that follows the first at once lands on the next
/// screen's button, drawn at the same place, and would skip a screen the flow
/// has no way back to. An advance that close to the previous one is ignored.
nonisolated struct OnboardingProgress: Equatable, Sendable {
    /// Longer than the transition between two screens (0.25 s), shorter than
    /// the time it takes to read one.
    static let minimumInterval: TimeInterval = 0.4

    private(set) var step = OnboardingStep.welcome
    private var lastAdvance: Date?

    /// Whether a tap at `date` is meant for the screen it lands on, rather
    /// than the second half of a double tap on the one before. A clock set
    /// back or standing still never holds the flow: only a short positive
    /// interval counts as a double tap. The capture mode's clock stands still
    /// (`ScreenshotClock`), and its journey walks every screen.
    func acceptsTap(at date: Date) -> Bool {
        guard let lastAdvance else { return true }
        let elapsed = date.timeIntervalSince(lastAdvance)
        return elapsed <= 0 || elapsed >= Self.minimumInterval
    }

    /// Moves to the next step, unless the previous move is too recent.
    mutating func advance(at date: Date) {
        guard acceptsTap(at: date) else { return }
        step = step.next
        lastAdvance = date
    }
}
