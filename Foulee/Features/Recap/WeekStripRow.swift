import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The home's seven days (#1415): « Lun » over a circle per day. A kept day
/// is filled in ink with a check, today in Piste with its date, a day to come
/// outlined; a missed day sits on a faint fill and a rest day on a dashed
/// outline, so no state rests on colour alone.
struct WeekStripRow: View {
    let strip: WeekStrip

    var body: some View {
        HStack(spacing: 6) {
            ForEach(strip.days) { day in
                VStack(spacing: 8) {
                    WeekdayLabel(date: day.date)
                        .font(FouleeFont.footnote.weight(.semibold))
                        .foregroundStyle(day.isToday ? FouleeColor.ink : FouleeColor.secondaryText)
                    WeekDayCircle(day: day)
                        .frame(maxWidth: 44)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

/// « Lun » over a day's column, its initial « L » at the accessibility sizes,
/// where the column no longer holds three letters (#1444): whole at every
/// size, never shrunk until cut. The home's week and the Bilan's share it.
struct WeekdayLabel: View {
    let date: Date
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        Text(dynamicTypeSize.isAccessibilitySize ? date.weekdayInitial : date.weekdayShortText)
    }
}

private struct WeekDayCircle: View {
    let day: WeekStrip.Day

    private var number: Int { Calendar.iso8601Monday.component(.day, from: day.date) }

    var body: some View {
        ZStack {
            switch day.state {
            case .kept:
                Circle().fill(FouleeColor.ink)
                Image(systemName: FouleeIcon.check)
                    .font(FouleeFont.headline.weight(.bold))
                    .foregroundStyle(FouleeColor.background)
            case .today:
                Circle().fill(FouleeColor.action)
                figure.foregroundStyle(FouleeColor.onAction)
            case .missed:
                Circle().fill(FouleeColor.subtleFill)
                figure.foregroundStyle(FouleeColor.secondaryText)
            case .rest:
                Circle().strokeBorder(FouleeColor.muted, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
                figure.foregroundStyle(FouleeColor.secondaryText)
            case .upcoming:
                Circle().strokeBorder(FouleeColor.hairline, lineWidth: 1.5)
                figure.foregroundStyle(FouleeColor.ink)
            }
        }
        // Today kept: its ring in Piste still says which day it is.
        .overlay {
            if day.isToday, day.state == .kept {
                Circle().strokeBorder(FouleeColor.action, lineWidth: 2.5).padding(-4)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var figure: some View {
        Text(verbatim: "\(number)")
            .tabularFont(.headline, weight: .semibold)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}
