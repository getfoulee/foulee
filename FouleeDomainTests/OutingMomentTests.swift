import FouleeDomain
import Foundation
import Testing

@Suite("Outing moment")
struct OutingMomentTests {
    private let french = Locale(identifier: "fr_FR")
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris") ?? .current
        return calendar
    }

    private func date(_ day: Int, _ hour: Int) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour)) ?? .distantPast
    }

    @Test("Today and yesterday by the part of the day")
    func recent() {
        let now = date(15, 20)
        #expect(OutingMoment.text(of: date(15, 8), now: now, calendar: calendar, locale: french) == "Ce matin")
        #expect(OutingMoment.text(of: date(15, 19), now: now, calendar: calendar, locale: french) == "Ce soir")
        #expect(OutingMoment.text(of: date(14, 14), now: now, calendar: calendar, locale: french) == "Hier après-midi")
    }

    @Test("This week by its day, then the date")
    func older() {
        let now = date(15, 20)
        #expect(OutingMoment.text(of: date(12, 9), now: now, calendar: calendar, locale: french) == "Samedi")
        #expect(OutingMoment.text(of: date(1, 9), now: now, calendar: calendar, locale: french).contains("décembre"))
    }
}
