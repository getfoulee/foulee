import Testing
@testable import FouleeWatch

@Suite("Spoken lines")
struct SpokenLinesTests {
    @Test("A single line gives the sound back when it ends")
    func singleLine() {
        var lines = SpokenLines()
        lines.begin()
        let last = lines.end()
        #expect(last)
    }

    @Test("Two lines close together keep the music lowered until the second ends")
    func twoLines() {
        var lines = SpokenLines()
        lines.begin()
        lines.begin()
        let first = lines.end()
        let second = lines.end()
        #expect(!first)
        #expect(second)
    }

    @Test("A stray end never counts below zero")
    func strayEnd() {
        var lines = SpokenLines()
        _ = lines.end()
        lines.begin()
        let last = lines.end()
        #expect(last)
    }
}
