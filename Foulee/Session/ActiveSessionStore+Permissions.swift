import FouleeDomain

extension ActiveSessionStore {
    /// Raises the permission sheets a session needs before its clock starts,
    /// never over a session already running (#1082): « Mouvements et forme »
    /// for the steps, and the location for a sport that draws its route — at
    /// the first such outing, as before (#757). Each sheet appears only while
    /// it was never answered; a refusal still lets the session start. The
    /// weight in Santé comes last, read for the calorie estimate (#1030).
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
