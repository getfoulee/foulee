import Foundation

nonisolated public extension TimeInterval {
    /// Elapsed walk time as `mm:ss`, promoting to `h:mm:ss` once the walk
    /// passes the hour. Shared by the iPhone + Watch active-walk and recap
    /// screens and the Live Activity so they all read identically.
    var walkClockText: String {
        let totalSeconds = Int(self)
        let hours = totalSeconds / 3_600
        let minutes = (totalSeconds % 3_600) / 60
        let seconds = totalSeconds % 60
        return hours > 0
            ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
            : String(format: "%02d:%02d", minutes, seconds)
    }
}

nonisolated public extension TimeInterval {
    /// This duration spent covering `km`, as a pace — « 6'10"/km » (issue
    /// #276).
    ///
    /// Nothing new is measured: a leg already carries its distance and its two
    /// dates, and pace is the division of one by the other. It is here rather
    /// than on the segment so the watch and the phone would state a pace the
    /// same way, the way they already agree on `walkClockText`.
    ///
    /// `nil` rather than a number below 50 m. A leg can be as short as 15 s
    /// (`GaitTracking.minimumLegDuration`), and over twenty paces the
    /// division amplifies a GPS-less distance estimate into a figure that looks
    /// precise and is not. Absent says « too short to say »; « 3'02"/km » on a
    /// stroll says something false.
    func paceText(overKm km: Double) -> String? {
        guard let secondsPerKm = secondsPerKm(overKm: km) else { return nil }
        return FouleeDomain.paceText(secondsPerKm: secondsPerKm, roundedTo: 1)
    }

    /// This duration over `km` as a pace in seconds a kilometre, `nil` where
    /// `paceText(overKm:)` has nothing honest to say.
    func secondsPerKm(overKm km: Double) -> TimeInterval? {
        guard km >= 0.05, self > 0 else { return nil }
        let secondsPerKm = self / km
        // A pace this slow is a pause someone forgot to end, not a pace.
        guard secondsPerKm < 99 * 60 else { return nil }
        return secondsPerKm
    }

    /// The same pace as VoiceOver says it, `nil` where `paceText(overKm:)` is.
    func spokenPaceText(overKm km: Double) -> String? {
        guard paceText(overKm: km) != nil else { return nil }
        return FouleeDomain.spokenPaceText(secondsPerKm: self / km)
    }
}

/// « 5'25"/km » from a pace already in seconds per kilometre, rounded to
/// `step` seconds (issue #300).
///
/// Distinct from `paceText(overKm:)`, which divides a whole stretch and can
/// afford the second it lands on. This one states a *live* figure, so it is
/// quantised: the rounding is not a convenience, it is the screen declining to
/// claim a resolution the measurement does not have.
///
/// A free function like `litres`, because there is no natural receiver — the
/// argument is already the answer, only unformatted.
nonisolated func paceText(secondsPerKm: TimeInterval, roundedTo step: TimeInterval) -> String {
    let rounded = paceSeconds(secondsPerKm, roundedTo: step)
    return String(format: "%d'%02d\"/km", rounded / 60, rounded % 60)
}

/// The whole seconds a pace is stated in: the nearest `step`, a half going
/// up, so 5'29"5 reads 5'30" and 59"5 rolls to the next minute.
///
/// The one rounding of a pace. The written and the spoken forms both go
/// through it, on the watch and on the iPhone, so the same outing never reads
/// « 5'29" » on one screen and « 5'30" » on another, and VoiceOver says the
/// figure that is written.
nonisolated func paceSeconds(_ seconds: TimeInterval, roundedTo step: TimeInterval = 1) -> Int {
    guard seconds.isFinite, step > 0 else { return 0 }
    return max(Int((seconds / step).rounded() * step), 0)
}

/// A pace as VoiceOver says it: « 5 minutes et 30 secondes par kilomètre ».
/// « 5'30"/km » is read out symbol by symbol (issue #596).
nonisolated public func spokenPaceText(secondsPerKm: TimeInterval, locale: Locale = .app) -> String {
    let seconds = TimeInterval(paceSeconds(secondsPerKm))
    return kitText("\(spokenDurationText(seconds: seconds, locale: locale)) par kilomètre", locale: locale)
}

/// « 95 pas/min » — steps per minute over `elapsed`, or `nil` when the stretch
/// is too short to divide (issue #302).
///
/// **Rounded to five.** Over a short stretch the step counter's own
/// quantisation is worth a dozen or so steps a minute on its own, so a figure
/// stated to the step would be showing that quantisation and calling it
/// cadence. Nothing under ten seconds is stated at all.
///
/// HealthKit has nothing to offer here: the only identifier carrying the word
/// is `cyclingCadence`. Dividing the step count is not a fallback — it is the
/// only road.
nonisolated public func cadenceText(steps: Int, over elapsed: TimeInterval) -> String? {
    stepsPerSecond(steps: steps, over: elapsed).flatMap(cadenceText(stepsPerSecond:))
}

/// « 165 pas/min » from a cadence already measured — the pedometer's live one
/// (issue #331) — or `nil` for no rhythm at all. Rounded to five like the
/// average: the pedometer is a better source, not a finer one.
nonisolated public func cadenceText(stepsPerSecond: Double) -> String? {
    // A **non-breaking** space: « 165 » stranded at the end of a line with
    // « pas/min » on the next reads as badly as the « pa/s » of issue #261. The
    // line still wraps on a 40 mm — it just wraps before the number rather than
    // between the number and what it counts.
    guard let cadence = roundedCadence(stepsPerSecond: stepsPerSecond) else { return nil }
    return kitText("\(cadence)\u{00A0}pas/min")
}

/// The cadence as VoiceOver says it: « 165 pas par minute », `nil` where
/// `cadenceText(steps:over:)` is. « pas/min » is read out symbol by symbol
/// (issue #600).
nonisolated func spokenCadenceText(steps: Int, over elapsed: TimeInterval, locale: Locale = .app) -> String? {
    stepsPerSecond(steps: steps, over: elapsed).flatMap { spokenCadenceText(stepsPerSecond: $0, locale: locale) }
}

/// `spokenCadenceText(steps:over:)` from a cadence already measured.
nonisolated func spokenCadenceText(stepsPerSecond: Double, locale: Locale = .app) -> String? {
    guard let cadence = roundedCadence(stepsPerSecond: stepsPerSecond) else { return nil }
    return kitText("\(cadence) pas par minute", locale: locale)
}

/// The average cadence over `elapsed`, rounded to five like its text: the
/// figure the watch's board shows on its own (#1228).
nonisolated func cadencePerMinute(steps: Int, over elapsed: TimeInterval) -> Int? {
    stepsPerSecond(steps: steps, over: elapsed).flatMap(roundedCadence(stepsPerSecond:))
}

/// A cadence already measured — the pedometer's live one — rounded to five
/// like the average (#1328).
nonisolated func cadencePerMinute(stepsPerSecond: Double) -> Int? {
    roundedCadence(stepsPerSecond: stepsPerSecond)
}

/// `nil` for a stretch too short to divide: nothing under ten seconds.
nonisolated private func stepsPerSecond(steps: Int, over elapsed: TimeInterval) -> Double? {
    guard elapsed >= 10, steps > 0 else { return nil }
    return Double(steps) / elapsed
}

/// Rounded to five, or `nil` for no rhythm at all. Finite first: the figure
/// comes straight from the system, and `Int(_:)` on an infinity or a NaN is a
/// crash, not a rounding (issue #338).
nonisolated private func roundedCadence(stepsPerSecond: Double) -> Int? {
    guard stepsPerSecond.isFinite, stepsPerSecond > 0 else { return nil }
    return Int((stepsPerSecond * 60 / 5).rounded()) * 5
}

nonisolated public extension Double {
    /// A km distance in `locale`'s numerals and no unit, e.g. `1,23`.
    func kmValue(fractionDigits: Int = 2, locale: Locale = .app) -> String {
        decimalText(fractionDigits: fractionDigits, locale: locale)
    }

    /// A km distance in `locale`'s numerals and the `km` unit, e.g. `1,23 km`.
    /// `fractionDigits` defaults to 2; live screens that update every second
    /// pass `1` to keep the trailing digit calm.
    func kmText(fractionDigits: Int = 2, locale: Locale = .app) -> String {
        "\(kmValue(fractionDigits: fractionDigits, locale: locale)) km"
    }
}

/// « 24 km/h » from a speed given as seconds per kilometre (#749): a ride's
/// speed, to the kilometre per hour, which is all a wrist claims honestly.
nonisolated func speedText(secondsPerKm: TimeInterval) -> String {
    kitText("\(Int((3_600 / secondsPerKm).rounded()))\u{00A0}km/h")
}

/// The same speed as VoiceOver says it: « 24 kilomètres par heure ».
nonisolated public func spokenSpeedText(secondsPerKm: TimeInterval) -> String {
    kitText("\(Int((3_600 / secondsPerKm).rounded())) kilomètres par heure")
}

nonisolated public extension TimeInterval {
    /// « 24 km/h » over a whole stretch, `nil` where `paceText(overKm:)` is.
    func speedText(overKm km: Double) -> String? {
        guard paceText(overKm: km) != nil else { return nil }
        return FouleeDomain.speedText(secondsPerKm: self / km)
    }
}

/// « 2'05"/100 m » from a pace in seconds per kilometre (#752): a swim's,
/// rounded to `step` seconds a 100 metres.
nonisolated func pacePer100mText(secondsPerKm: TimeInterval, roundedTo step: TimeInterval = 1) -> String {
    let rounded = paceSeconds(secondsPerKm / 10, roundedTo: step)
    return String(format: "%d'%02d\"/100\u{00A0}m", rounded / 60, rounded % 60)
}

/// The same pace as VoiceOver says it: « 2 minutes et 5 secondes aux 100 mètres ».
nonisolated func spokenPacePer100mText(secondsPerKm: TimeInterval, locale: Locale = .app) -> String {
    let seconds = TimeInterval(paceSeconds(secondsPerKm / 10))
    return kitText("\(spokenDurationText(seconds: seconds, locale: locale)) aux 100 mètres", locale: locale)
}
