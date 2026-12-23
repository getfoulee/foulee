import Foundation
import Testing
@testable import FouleeDomain

/// A system call that never answers no longer holds its caller (issue #972).
@Suite("Deadline")
struct DeadlineTests {
    private struct Refused: Error, Equatable {}

    /// A wait that never returns, with no clock behind it.
    private static let never: @Sendable () async -> Void = {
        let silence = AsyncStream<Never> { _ in }
        for await _ in silence {}
    }

    @Test("A call that answers gives its result")
    func answers() async throws {
        let value = try await Deadline.run({ 42 }, expiringAfter: Self.never)
        #expect(value == 42)
    }

    @Test("A call that fails gives its own error")
    func fails() async {
        await #expect(throws: Refused()) {
            try await Deadline.run({ () async throws -> Int in throw Refused() }, expiringAfter: Self.never)
        }
    }

    @Test("A call that never answers expires with the deadline")
    func expires() async {
        await #expect(throws: Deadline.Expired()) {
            try await Deadline.run({ () async -> Int in
                await Self.never()
                return 0
            }, expiringAfter: {})
        }
    }

    @Test("The expiry reads in each language")
    func message() {
        #expect(kitText("Pas de réponse à temps.", locale: Locale(identifier: "en_US")) == "No answer in time.")
    }
}
