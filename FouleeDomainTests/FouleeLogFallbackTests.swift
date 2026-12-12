import FouleeDomain
import Testing

/// A fallback that leaves a line in the log (#1014).
@Suite("Logged fallback")
struct FouleeLogFallbackTests {
    private struct Refused: Error {}

    @Test("The value when the step succeeds")
    func value() async {
        let value = await FouleeLog.session.fallback("lecture") { 42 }
        #expect(value == 42)
    }

    @Test("Nothing when it fails, and the caller goes on")
    func failure() async {
        let value: Int? = await FouleeLog.session.fallback("lecture") { throw Refused() }
        #expect(value == nil)
    }
}
