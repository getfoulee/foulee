import Foundation

/// When an outing took place, the way one says it (#1208): « Ce matin »,
/// « Hier soir », « Lundi », then the date.
nonisolated public enum OutingMoment {
    public static func text(of date: Date, now: Date, calendar: Calendar = .current, locale: Locale = .app) -> String {
        let hour = calendar.component(.hour, from: date)
        let part = hour < 12 ? 0 : hour < 18 ? 1 : 2
        if calendar.isDate(date, inSameDayAs: now) {
            return [
                kitText("Ce matin", locale: locale), kitText("Cet après-midi", locale: locale), kitText("Ce soir", locale: locale)
            ][part]
        }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(date, inSameDayAs: yesterday) {
            return [
                kitText("Hier matin", locale: locale), kitText("Hier après-midi", locale: locale), kitText("Hier soir", locale: locale)
            ][part]
        }
        if let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)).day,
           days < 7 {
            return date.formatted(.dateTime.weekday(.wide).locale(locale)).capitalized(with: locale)
        }
        return date.formatted(.dateTime.day().month(.wide).locale(locale))
    }
}
