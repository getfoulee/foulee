import Foundation

/// Which voice says an announcement (#1675).
///
/// The app's locale is the device's region in the language of the screens:
/// English in France is « en-FR », which no voice is named after. Asked for
/// it, the system answers no voice at all, and the line is said by the
/// device's default one, a French voice reading English words.
nonisolated public enum SpokenVoice {
    /// The language tag of the voice to ask for, among the `available` ones
    /// (« en-US », « fr-FR »…), or `nil` for the system's default voice:
    ///
    /// 1. the locale's own tag, when a voice carries it;
    /// 2. a voice of the same language: the first of the person's `preferred`
    ///    languages that has one (« en-GB » for someone who lists it), then
    ///    the language's most common region (« en-US »), then any of them;
    /// 3. `nil`: no voice speaks the language, the system chooses.
    public static func language(for locale: Locale, preferred: [String], available: [String]) -> String? {
        let voices = available.map { (tag: $0, language: Locale.Language(identifier: $0)) }
        let wanted = Locale.Language(identifier: locale.identifier(.bcp47))
        if let exact = voices.first(where: { $0.language.isSame(as: wanted) }) { return exact.tag }
        let sameLanguage = voices.filter { $0.language.languageCode == wanted.languageCode }
        guard !sameLanguage.isEmpty else { return nil }
        let regions = preferred.map(Locale.Language.init(identifier:)).filter { $0.languageCode == wanted.languageCode }
            + [Locale.Language(identifier: wanted.languageCode?.identifier ?? "")]
        for candidate in regions {
            let region = candidate.region ?? Locale.Language(identifier: candidate.maximalIdentifier).region
            if let voice = sameLanguage.first(where: { $0.language.region == region }) { return voice.tag }
        }
        return sameLanguage.map(\.tag).min()
    }
}

nonisolated private extension Locale.Language {
    /// The same language, script apart, in the same region.
    func isSame(as other: Locale.Language) -> Bool {
        languageCode == other.languageCode && region == other.region
    }
}
