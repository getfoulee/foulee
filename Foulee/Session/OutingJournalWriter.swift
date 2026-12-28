import Dependencies
import FouleeDomain
import Foundation

/// Writes the iPhone's outing to disk while it runs (#1572), for
/// `ActiveSessionStore`: a kill then loses `OutingJournal.writeInterval` of
/// distance, climb and route at most, and a finished outing Santé refused
/// waits on disk until Santé has it.
///
/// Every write is made where it is called, a few hundred bytes at a time: a
/// write left to a background task could land after the outing was put away,
/// and bring it back at the next launch.
final class OutingJournalWriter {
    @Dependency(\.outingJournal) private var journal

    @Dependency(\.date) private var date

    /// The outing this process is writing; `nil` between outings.
    private var underway: OutingJournal.Underway?
    /// The fixes since the last write.
    private var fixes: [LocationFix] = []

    /// A fresh outing starts: the one a kill left on disk, if any, is kept
    /// as a finished outing first.
    func began(_ session: SessionRecord) {
        endLeftOuting()
        journal?.forgetUnderway()
        open(session)
    }

    /// The outing iOS kept running is taken back (#729): `session` with the
    /// totals and the route written before the kill, when the journal is that
    /// outing's; `session` as it is and no route otherwise.
    func takenBack(_ session: SessionRecord) -> (session: SessionRecord, route: [Coordinate]) {
        guard let journal, let kept = journal.underway(), kept.continues(startedAt: session.startedAt) else {
            began(session)
            return (session, [])
        }
        // Written at « Arrêter » and killed before Santé answered: the outing
        // is under way again, and is saved once, at its new end.
        journal.forgetUnsaved(startedAt: kept.session.startedAt)
        underway = kept
        fixes = []
        return (kept.session, journal.route(of: kept.id).map(\.coordinate))
    }

    /// Writes `session` now: at a pause, a resume, and once taken back.
    func keep(_ session: SessionRecord, isPaused: Bool) {
        guard var underway else { return }
        underway.note(session, isPaused: isPaused, at: date.now)
        self.underway = underway
        journal?.keep(underway)
        journal?.keepRoute(fixes, of: underway.id)
        fixes = []
    }

    /// Writes the running `session` when the last write is `writeInterval` old.
    func keepIfDue(_ session: SessionRecord) {
        guard let underway else { return }
        // A clock set back must not hold the writes until it catches up.
        guard !(0..<OutingJournal.writeInterval).contains(date.now.timeIntervalSince(underway.writtenAt)) else { return }
        keep(session, isPaused: false)
    }

    /// A fix of the outing under way, written with the next write.
    func fix(_ fix: LocationFix) {
        guard underway != nil else { return }
        fixes.append(fix)
    }

    /// « Arrêter »: the finished outing waits on disk until Santé has it,
    /// with its route up to the last fix.
    func ended(_ record: SessionRecord) {
        if let underway { journal?.keepRoute(fixes, of: underway.id) }
        fixes = []
        journal?.keepUnsaved(record, routeOf: underway?.id)
    }

    /// The route Santé is given with `record`.
    func route(of record: SessionRecord) async -> [LocationFix] {
        await journal?.unsavedRoute(startedAt: record.startedAt) ?? []
    }

    /// Santé has `record`: nothing of it stays on disk.
    func saved(_ record: SessionRecord) {
        journal?.forgetUnsaved(startedAt: record.startedAt)
        if let underway, underway.continues(startedAt: record.startedAt) { putAway() }
    }

    /// The outing is cancelled or its end screen left: nothing of it stays
    /// on disk. Leaving the end screen of an outing Santé refused is
    /// « Abandonner », so that outing is not saved at the next launch either.
    func putAway() {
        if let underway { journal?.forgetUnsaved(startedAt: underway.session.startedAt) }
        underway = nil
        fixes = []
        journal?.forgetUnderway()
    }

    /// The finished outings Santé does not have, oldest first, the one a
    /// kill left under way included. Not this process's own, which its end
    /// screen saves.
    func unsaved() -> [SessionRecord] {
        endLeftOuting()
        return (journal?.unsaved() ?? []).filter { underway?.continues(startedAt: $0.startedAt) != true }
    }

    private func open(_ session: SessionRecord) {
        guard let journal else { return }
        let underway = OutingJournal.Underway(id: UUID(), session: session, writtenAt: date.now)
        self.underway = underway
        fixes = []
        journal.keep(underway)
    }

    /// The outing a kill left on disk, with no session to take it back, ends
    /// where it was last written. Never the outing this process is writing.
    private func endLeftOuting() {
        guard underway == nil, let journal, let left = journal.underway() else { return }
        let isKept = journal.unsaved().contains { left.continues(startedAt: $0.startedAt) }
        if !isKept, let ended = left.ended { journal.keepUnsaved(ended, routeOf: left.id) }
        journal.forgetUnderway()
    }
}

/// Where the outing is written: the app's own container. `nil` in a test or
/// a preview that is not about it, which then writes nothing.
nonisolated enum OutingJournalKey: DependencyKey {
    static let liveValue: OutingJournal? = OutingJournal(
        directory: URL.applicationSupportDirectory.appending(path: "OutingJournal", directoryHint: .isDirectory)
    )
    static let testValue: OutingJournal? = nil
    static let previewValue: OutingJournal? = nil
}

nonisolated extension DependencyValues {
    var outingJournal: OutingJournal? {
        get { self[OutingJournalKey.self] }
        set { self[OutingJournalKey.self] = newValue }
    }
}
