import FouleeDomain
import Testing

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

    @Test("A line begun after the last one ended keeps the sound")
    func newLineNotIdle() {
        var lines = SpokenLines()
        #expect(lines.isIdle)
        lines.begin()
        _ = lines.end()
        #expect(lines.isIdle)
        lines.begin()
        #expect(!lines.isIdle)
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
