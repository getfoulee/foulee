import FouleeDomain

extension ActiveSessionStore {
    /// Whether this outing is the first to draw a route, the position never
    /// asked (#1314): its screen says why before iOS asks, the one sheet left
    /// at the moment of leaving.
    func needsLocationNotice(for activity: SessionActivity) async -> Bool {
        guard case .idle = state, activity.sport.descriptor.tracksRoute else { return false }
        return await location.access() == .notDetermined
    }

    /// Raises the permission sheets a session needs before its clock starts,
    /// never over a session already running (#1082): the location for a sport
    /// that draws its route, at the first such outing (#757), announced by
    /// `needsLocationNotice`. « Mouvements et forme » and the weight are asked
    /// at the onboarding since #1314; an install that went through it before is
    /// asked here. Each sheet appears only while it was never answered; a
    /// refusal still lets the session start. The weight in Santé is read for
    /// the calorie estimate (#1030).
    func askPermissions(for activity: SessionActivity) async {
        if motionActivity.access() == .notDetermined {
            _ = await motionActivity.requestAccess()
        }
        if activity.sport.descriptor.tracksRoute, await location.access() == .notDetermined {
            _ = await location.requestWhenInUse()
        }
        bodyMassKg = await healthMetrics.latestBodyMassKg()
    }
}
