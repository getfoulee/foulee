import FouleeDomain
import Foundation
import Testing
@testable import Foulee

/// The editor of a session's sets drops nothing without asking (#1729).
@Suite("Strength sets editor")
struct StrengthSetsEditorTests {
    @Test("« Annuler » goes through the editors' confirmation, and asks nothing while nothing changed")
    func cancelConfirms() throws {
        let start = Date(timeIntervalSince1970: 1_760_961_600)
        let set = StrengthSet(reps: 10, start: start, end: start.addingTimeInterval(30))
        let detail = SessionDetail(
            leg: OutingLeg(outingID: UUID(), index: 0), start: start, strength: StrengthSession(sets: [set])
        )
        var cancelled = false
        let editor = StrengthSetsEditor(detail: detail, onSave: { _ in }, onCancel: { cancelled = true })

        let cancel = try #require(ViewTreeProbe.first(EditorCancel.self, in: editor.body))
        #expect(!cancel.hasUnsavedChanges)
        cancel.action()
        #expect(cancelled)
    }
}
