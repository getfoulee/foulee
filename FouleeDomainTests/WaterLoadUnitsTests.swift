import Foundation
import Testing
@testable import FouleeDomain

/// Water in fluid ounces and loads in pounds where the region counts in
/// them (#1673): what is entered is stored in millilitres and kilograms, and
/// reads back as exactly what was entered.
@Suite("Water and load units")
struct WaterLoadUnitsTests {
    private let french = Locale(identifier: "fr_FR")
    private let american = Locale(identifier: "en_US")
    private let british = Locale(identifier: "en_GB")

    // MARK: - Water

    @Test("The day's water reads in litres or in whole fluid ounces")
    func hydration() {
        #expect(hydrationText(intakeML: 900, goalML: 2_000, units: .metric, locale: french) == "0,9 / 2,0 L")
        #expect(hydrationText(intakeML: 900, goalML: 2_000, units: .uk, locale: british) == "0.9 / 2.0 L")
        // 30.4 fl oz of 67.6 fl oz.
        #expect(hydrationText(intakeML: 900, goalML: 2_000, units: .us, locale: american) == "30 / 68 fl oz")
        #expect(volumeValue(millilitres: 1_500, units: .metric, locale: french) == "1,5")
        #expect(volumeValue(millilitres: 1_500, units: .us, locale: american) == "51")
        #expect(volumeText(millilitres: 1_500, units: .us, locale: american) == "51 fl oz")
    }

    @Test("VoiceOver hears the same unit as the screen")
    func spokenHydration() {
        #expect(plain(spokenHydrationText(intakeML: 900, goalML: 2_000, locale: french)) == "0,9 litre sur 2,0 litres")
        #expect(spokenHydrationText(intakeML: 900, goalML: 2_000, locale: american) == "30 fluid ounces of 68 fluid ounces")
        #expect(plain(spokenHydrationText(intakeML: 900, goalML: 2_000, locale: british)) == "0.9 litres of 2.0 litres")
        #expect(spokenLitresText(1_500, locale: american) == "51 fluid ounces")
        #expect(spokenMillilitresText(250, locale: american) == "8 fluid ounces")
        #expect(spokenMillilitresText(250, locale: french) == "250 millilitres")
    }

    @Test("Every whole fluid ounce is stored as millilitres that read back as it")
    func ouncesRoundTrip() {
        for ounces in 0...400 {
            #expect(VolumeUnit.fluidOunces(millilitres: VolumeUnit.millilitres(fluidOunces: ounces)) == ounces)
        }
    }

    @Test("The goal moves by 200 ml, or by 8 fl oz, inside what is stored")
    func goalScale() {
        let litres = HydrationMath.goalScale(units: .metric)
        #expect(litres.range == 1_000...4_000)
        #expect(litres.step == 200)
        #expect(litres.entered(millilitres: 2_000) == 2_000)
        #expect(litres.millilitres(entered: 2_200) == 2_200)
        #expect(HydrationMath.goalScale(units: .uk) == litres)

        let ounces = HydrationMath.goalScale(units: .us)
        #expect(ounces.range == 40...128)
        #expect(ounces.step == 8)
        for entered in stride(from: 40, through: 128, by: 8) {
            let stored = ounces.millilitres(entered: entered)
            #expect(HydrationMath.goalRange.contains(stored), "\(entered) fl oz")
            #expect(ounces.entered(millilitres: stored) == entered, "\(entered) fl oz")
            #expect(volumeText(millilitres: stored, units: .us, locale: american) == "\(entered) fl oz")
        }
        // A goal set in litres reads in ounces, inside the slider's bounds.
        #expect(ounces.entered(millilitres: 2_000) == 68)
        #expect(ounces.entered(millilitres: 1_000) == 40)
        #expect(ounces.entered(millilitres: 4_000) == 128)
    }

    @Test("A glass moves by 50 ml, or by 2 fl oz from 4 to 16")
    func glassSizes() {
        #expect(HydrationMath.glassSize(after: 250, increasing: true, units: .metric) == 300)
        #expect(HydrationMath.glassSize(after: 250, increasing: true, units: .uk) == 300)
        var stored = VolumeUnit.millilitres(fluidOunces: 4)
        #expect(HydrationMath.glassSize(after: stored, increasing: false, units: .us) == nil)
        for ounces in stride(from: 6, through: 16, by: 2) {
            let next = HydrationMath.glassSize(after: stored, increasing: true, units: .us)
            #expect(next.map(VolumeUnit.fluidOunces(millilitres:)) == ounces)
            #expect(next.map { HydrationMath.glassRange.contains($0) } == true)
            #expect(next.map { servingText(millilitres: $0, units: .us, locale: american) } == "\(ounces) fl oz")
            stored = next ?? stored
        }
        #expect(HydrationMath.glassSize(after: stored, increasing: true, units: .us) == nil)
        #expect(HydrationMath.glassSize(after: stored, increasing: false, units: .us).map(VolumeUnit.fluidOunces(millilitres:)) == 14)
        // A glass set in millilitres (250 ml, 8.5 fl oz) joins the ounces.
        #expect(HydrationMath.glassSize(after: 250, increasing: true, units: .us).map(VolumeUnit.fluidOunces(millilitres:)) == 10)
        #expect(HydrationMath.glassSize(after: 250, increasing: false, units: .us).map(VolumeUnit.fluidOunces(millilitres:)) == 6)
    }

    @Test("The quick amounts are whole fluid ounces around the glass")
    func servings() {
        let glass = VolumeUnit.millilitres(fluidOunces: 8)
        let presets = HydrationServing.presets(glassML: glass, units: .us)
        #expect(presets.map { servingText(millilitres: $0.milliliters, units: .us, locale: american) }
            == ["5 fl oz", "8 fl oz", "13 fl oz", "17 fl oz"])
        // The first three are stored as the millilitres of their ounces.
        for serving in presets.prefix(3) {
            let ounces = VolumeUnit.fluidOunces(millilitres: serving.milliliters)
            #expect(VolumeUnit.millilitres(fluidOunces: ounces) == serving.milliliters)
        }
        #expect(HydrationServing.presets(glassML: 250, units: .metric).map(\.milliliters) == [150, 250, 400, 500])
    }

    // MARK: - Loads

    @Test("In kilograms the scale is what the steppers always used")
    func kilogramScale() {
        let scale = LoadScale(units: .metric)
        #expect(scale.range == 0...500)
        #expect(scale.steps == [0.5, 1, 2.5, 5])
        #expect(scale.step(for: .barbell) == 2.5)
        #expect(scale.step(for: .dumbbell) == 0.5)
        #expect(scale.step(for: nil, else: 2.5) == 2.5)
        #expect(scale.emptyWeightStep == 0.5)
        #expect(scale.defaultLoad(for: .barbell) == 20)
        #expect(scale.defaultLoad(for: .bodyweight) == nil)
        #expect(scale.fallbackLoad == 20)
        #expect(scale.entered(kilograms: 22.5) == 22.5)
        #expect(scale.kilograms(entered: 22.5) == 22.5)
        // Never moved to another grid.
        #expect(scale.kilograms(stepped: 23.5, by: 2.5) == 23.5)
        #expect(LoadScale(units: .uk) == scale)
    }

    @Test("In pounds the steps are round pounds and a bar weighs 45 lb")
    func poundScale() {
        let scale = LoadScale(units: .us)
        #expect(scale.range == 0...1_100)
        #expect(scale.steps == [1, 2.5, 5, 10])
        #expect(scale.step(for: .barbell) == 5)
        #expect(scale.step(for: .machine) == 5)
        #expect(scale.step(for: .dumbbell) == 2.5)
        #expect(scale.step(for: nil, else: 2.5) == 5)
        #expect(scale.step(for: nil, else: 0.5) == 2.5)
        #expect(scale.emptyWeightStep == 1)
        #expect(scale.defaultLoad(for: .barbell).map(scale.entered(kilograms:)) == 45)
        #expect(scale.defaultLoad(for: .dumbbell).map(scale.entered(kilograms:)) == 20)
        #expect(scale.defaultLoad(for: .bodyweight) == nil)
        #expect(scale.entered(kilograms: scale.fallbackLoad) == 45)
        // The heaviest load entered fits what is stored.
        #expect(scale.kilograms(entered: 1_100) <= StrengthEntry.loadRange.upperBound)
    }

    @Test("Every half pound is stored as kilograms that read back as it")
    func poundsRoundTrip() {
        let scale = LoadScale(units: .us)
        for halves in 0...2_200 {
            let entered = Double(halves) / 2
            let stored = scale.kilograms(entered: entered)
            #expect(scale.entered(kilograms: stored) == entered, "\(entered) lb")
        }
        // Each step of the crown and of the steppers, across the range.
        for step in scale.steps + [scale.emptyWeightStep] {
            for entered in stride(from: 0, through: 1_100, by: step) {
                let stored = scale.kilograms(stepped: entered, by: step)
                #expect(scale.entered(kilograms: stored) == entered, "\(entered) lb by \(step)")
            }
        }
        #expect(loadText(kilograms: scale.kilograms(entered: 45), units: .us, locale: american) == "45\u{00A0}lb")
        #expect(loadText(kilograms: scale.kilograms(entered: 132.5), units: .us, locale: american) == "132.5\u{00A0}lb")
    }

    @Test("A load entered in kilograms joins the pounds' grid at the first press")
    func joinsTheGrid() {
        let scale = LoadScale(units: .us)
        // 20 kg reads 44 lb; one press up by 5 leaves the stepper at 49.
        #expect(scale.entered(kilograms: 20) == 44)
        #expect(scale.entered(kilograms: scale.kilograms(stepped: 49, by: 5)) == 50)
        #expect(scale.entered(kilograms: scale.kilograms(stepped: 39, by: 5)) == 40)
        #expect(scale.entered(kilograms: scale.kilograms(stepped: 1_104, by: 5)) == 1_100)
    }

    @Test("The strength board's target and a session's volume are in pounds")
    func boardAndVolume() throws {
        var status = StrengthStatus(sets: 2, rest: RestDuration(seconds: 90))
        status.reps = 10
        status.loadKilograms = 40
        let board = status.board(locale: american)
        // 88.2 lb.
        #expect(board.target == "10\u{00A0}×\u{00A0}88")
        #expect(board.targetCaption == "lb target")
        #expect(status.board(locale: french).targetCaption == "kg visés")
        #expect(status.board(locale: british).targetCaption == "kg target")

        // 1 160 kg: 2 557 lb.
        let sets = [(10, 40.0), (10, 40.0), (8, 45.0)].map {
            StrengthSet(reps: $0.0, loadKilograms: $0.1, start: .distantPast, end: .distantPast)
        }
        let volume = try #require(SessionFigures.strength(sets, locale: american).first { $0.kind == .volume })
        #expect(volume.value == "2,557\u{00A0}lb")
        #expect(plain(volume.spokenValue) == "2,557 pounds")
        let metric = try #require(SessionFigures.strength(sets, locale: french).first { $0.kind == .volume })
        #expect(metric.value == "1\u{202F}160\u{00A0}kg")
    }

    @Test("Siri says the glass in the region's unit")
    func waterLogDialog() {
        #expect(WaterLogOutcome.logged(milliliters: 250).dialog == "Verre noté : +250 ml")
    }
}
