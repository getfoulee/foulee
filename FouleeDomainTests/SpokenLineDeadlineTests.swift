import FouleeDomain
import Testing

@Suite("Spoken line deadline")
struct SpokenLineDeadlineTests {
    @Test("A line may take its own length and a margin to be played out")
    func lengthAndMargin() {
        let deadline = SpokenLineDeadline.playback(frames: 66_150, sampleRate: 22_050)
        #expect(deadline == .seconds(3) + SpokenLineDeadline.margin)
    }

    @Test("A line with no sound or no rate still ends after the margin")
    func emptyLine() {
        #expect(SpokenLineDeadline.playback(frames: 0, sampleRate: 22_050) == SpokenLineDeadline.margin)
        #expect(SpokenLineDeadline.playback(frames: 1_000, sampleRate: 0) == SpokenLineDeadline.margin)
    }
}
