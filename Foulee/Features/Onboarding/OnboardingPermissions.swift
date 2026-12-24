import FouleeDomain
import FouleeHealth

/// What the last onboarding screen still has to ask: Santé and « Mouvements
/// et forme ».
///
/// Asked says the sheet was shown, never that it was granted: HealthKit
/// hides a refused read.
nonisolated struct OnboardingPermissions: Equatable, Sendable {
    /// The finishing button's handle for the UI tests, whatever its title.
    /// `ScreenshotCapture.onboardingFinish` must equal it.
    static let finishIdentifier = "onboarding.finish"

    var healthAsked = false
    var motionAsked = false

    /// Whether the screen's button raises a sheet before it leaves.
    var hasSomethingToAsk: Bool { !healthAsked || !motionAsked }

    /// What the system already knows. After « Réinitialiser » the answers of
    /// the first install still stand and no sheet would show, so the rows say
    /// « Demandé » from the start. A Santé status that cannot be read counts
    /// as not asked: a request that turns out unnecessary shows nothing.
    static func current(
        health: HealthMetricsClient,
        motion: MotionActivityClient
    ) async -> OnboardingPermissions {
        let needsHealth = await FouleeLog.session.fallback("statut Santé à l'installation") {
            try await health.needsSetupAuthorization()
        }
        return OnboardingPermissions(
            healthAsked: needsHealth == false,
            motionAsked: motion.access() != .notDetermined
        )
    }

    /// Raises the sheets not shown yet, Santé first. A Santé sheet that
    /// could not show does not hold the flow: the home asks again at its
    /// launch (`TodayStore.bootstrap`).
    func askRemaining(health: HealthMetricsClient, motion: MotionActivityClient) async {
        if !healthAsked {
            _ = await FouleeLog.session.fallback("autorisation Santé à l'installation") {
                try await health.requestSetupAuthorization()
            }
        }
        if !motionAsked {
            _ = await motion.requestAccess()
        }
    }
}
