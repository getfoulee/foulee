import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// One day of a recap as a ring (issue #346): the minutes against the goal,
/// in the green of the home's activity ring and the streak calendar's inner
/// ring — the same day reads the same everywhere.
///
/// A rest day with nothing done is a dashed outline, never an empty ring: it
/// was not missed.
struct RecapDayRing: View {
    let day: Recap.Day
    let goalMinutes: Int
    var lineWidth: CGFloat = 4
    /// `false` draws the ring empty, so the reveal can fill it.
    var isRevealed = true

    private var progress: Double {
        guard isRevealed, goalMinutes > 0 else { return 0 }
        return min(Double(day.minutes) / Double(goalMinutes), 1)
    }

    private var metGoal: Bool { day.minutes >= goalMinutes && day.minutes > 0 }

    var body: some View {
        ZStack {
            if day.isPlanned || day.minutes > 0 {
                GoalRing(progress: progress, lineWidth: lineWidth, arc: FouleeColor.activityGradient, track: FouleeColor.track)
                if metGoal, isRevealed {
                    Circle()
                        .fill(FouleeColor.success.opacity(0.16))
                        .padding(lineWidth * 1.5)
                }
            } else {
                Circle()
                    .strokeBorder(FouleeColor.muted, style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            }
        }
        .padding(lineWidth / 2)
        .aspectRatio(1, contentMode: .fit)
    }
}

/// A day of the week still to come (issue #363): a pale track, neither done
/// nor missed — shared by the Bilan, its home card and the water week.
struct UpcomingDayRing: View {
    var lineWidth: CGFloat = 4

    var body: some View {
        Circle()
            .stroke(FouleeColor.faint, lineWidth: lineWidth)
            .padding(lineWidth / 2)
            .aspectRatio(1, contentMode: .fit)
            .accessibilityHidden(true)
    }
}

/// « ↑ 12 % » — the change from the period before, or nothing when there was
/// nothing before. An arrow as well as a colour, so the sign never rests on
/// colour alone. Green is for a rise only: « = » and a drop are grey.
struct RecapChangeChip: View {
    let old: Double
    let new: Double

    var body: some View {
        if let change = Recap.change(from: old, to: new) {
            let percent = Int((change * 100).rounded())
            let isUp = percent > 0
            let tint = isUp ? FouleeColor.success : FouleeColor.secondaryText
            Label {
                Text(verbatim: percent == 0 ? "=" : abs(percent).percentText())
            } icon: {
                Image(systemName: percent == 0 ? "equal" : (isUp ? FouleeIcon.up : FouleeIcon.down))
            }
            .font(FouleeFont.caption.weight(.bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(tint.opacity(0.14), in: Capsule())
            .accessibilityLabel(
                percent == 0
                    ? Text("Stable")
                    : isUp ? Text("En hausse de \(abs(percent).percentText())") : Text("En baisse de \(abs(percent).percentText())")
            )
        }
    }
}

/// The period day by day (issues #346, #350, #363, #1416): the week's seven
/// bars, Monday first, each day's minutes above its bar; a calendar of rings
/// for the month. Each day lived is a button that picks it, so the Bilan can
/// show its outings.
///
/// A day lived without minutes keeps a flat mark and a « 0 » (« – » for a
/// rest day); a day still to come has the mark alone, without a figure.
struct RecapDaysView: View {
    let recap: Recap
    @Binding var selection: Date?
    var isRevealed = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The tallest bar's height, which the busiest day reaches.
    @ScaledMetric(relativeTo: .body) private var chartHeight: CGFloat = 100

    var body: some View {
        switch recap.period.kind {
        case .week: week
        case .month: month
        }
    }

    private var week: some View {
        let busiest = max(recap.days.map(\.minutes).max() ?? 0, 1)
        return HStack(alignment: .bottom, spacing: 6) {
            ForEach(Array(recap.days.enumerated()), id: \.element.id) { index, day in
                let isSelected = day.date == selection
                dayButton(day) {
                    weekColumn(day.date, isSelected: isSelected) {
                        Text(dayFigure(day))
                            .tabularFont(.subheadline, weight: day.minutes > 0 ? .bold : .regular)
                            .foregroundStyle(day.minutes > 0 ? FouleeColor.ink : FouleeColor.secondaryText)
                        bar(day, busiest: busiest, isSelected: isSelected)
                            .motionAnimation(.easeOut(duration: 0.6).delay(Double(index) * 0.05), value: isRevealed)
                    }
                }
            }
            ForEach(recap.period.daysToCome(), id: \.self) { date in
                weekColumn(date, isSelected: false) {
                    flatMark(FouleeColor.faint)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(date.dayText) : à venir")
            }
        }
    }

    /// The figure above a bar: its minutes, « 0 » on a day short of any,
    /// « – » on a rest day.
    private func dayFigure(_ day: Recap.Day) -> String {
        day.minutes > 0 || day.isPlanned ? "\(day.minutes)" : "–"
    }

    /// A column of the week: what stands above the line, the weekday below.
    private func weekColumn<Content: View>(_ date: Date, isSelected: Bool, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 8) {
            VStack(spacing: 6) { content() }
                .frame(height: chartHeight + 28, alignment: .bottom)
            Text(date.weekdayShortText)
                .fixedSize()
                .font(isSelected ? FouleeFont.subheadline.weight(.bold) : FouleeFont.subheadline)
                .foregroundStyle(isSelected ? FouleeColor.ink : FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .contentShape(.rect)
    }

    /// The day's minutes against the busiest day's: Piste for the day picked,
    /// Lilas for the others; a flat mark without minutes.
    @ViewBuilder
    private func bar(_ day: Recap.Day, busiest: Int, isSelected: Bool) -> some View {
        if day.minutes > 0 {
            let height = isRevealed ? max(chartHeight * CGFloat(day.minutes) / CGFloat(busiest), 8) : 8
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isSelected ? FouleeColor.minutes : FouleeColor.accentMid)
                .frame(width: 26, height: height)
        } else {
            flatMark(FouleeColor.muted)
        }
    }

    private func flatMark(_ color: Color) -> some View {
        Capsule()
            .fill(color)
            .frame(width: 26, height: 3)
    }

    private var month: some View {
        let leading = recap.days.first.map { Self.mondayOffset(of: $0.date) } ?? 0
        return ColumnsLayout(columns: 7, spacing: 6) {
            // Keyed by weekday, not by position: the blanks below are keyed by
            // position, and two children of a grid can't share an id.
            ForEach(Weekday.allCases, id: \.self) { weekday in
                Text(weekday.shortLabel)
                    .font(FouleeFont.caption.weight(.semibold))
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            ForEach(0..<leading, id: \.self) { _ in Color.clear.aspectRatio(1, contentMode: .fit) }
            ForEach(Array(recap.days.enumerated()), id: \.element.id) { index, day in
                let isSelected = day.date == selection
                dayButton(day) {
                    RecapDayRing(day: day, goalMinutes: recap.goalMinutes, lineWidth: 3, isRevealed: isRevealed)
                        .overlay {
                            Text("\(index + 1)")
                                .monthDayNumber()
                                .foregroundStyle(isSelected ? FouleeColor.accentText : FouleeColor.secondaryText)
                        }
                        .background {
                            Circle().fill(isSelected ? FouleeColor.accentMid.opacity(0.16) : .clear)
                        }
                        .motionAnimation(.easeOut(duration: 0.6).delay(Double(index) * 0.012), value: isRevealed)
                }
            }
            // The rest of a month in progress (issue #444), like the week's.
            ForEach(Array(recap.period.daysToCome().enumerated()), id: \.element) { offset, date in
                UpcomingDayRing(lineWidth: 3)
                    .overlay {
                        // The pale ring says the day is to come; its number
                        // stays readable (#1444).
                        Text("\(recap.days.count + offset + 1)")
                            .monthDayNumber()
                            .foregroundStyle(FouleeColor.secondaryText)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(date.dayText) : à venir")
            }
        }
    }

    private func dayButton<Content: View>(_ day: Recap.Day, @ViewBuilder label: () -> Content) -> some View {
        Button {
            withAnimation(reduceMotion ? nil : .snappy) { selection = day.date }
        } label: {
            label().contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(Text(accessibilityText(for: day)))
        .accessibilityHint("Affiche les séances de ce jour")
        .accessibilityAddTraits(day.date == selection ? .isSelected : [])
    }

    private func accessibilityText(for day: Recap.Day) -> LocalizedStringResource {
        let date = day.date.dayText
        guard day.isPlanned || day.minutes > 0 else { return "\(date) : jour de repos" }
        guard day.minutes >= recap.goalMinutes, day.minutes > 0 else { return "\(date) : \(day.minutes) minutes" }
        return "\(date) : \(day.minutes) minutes, objectif atteint"
    }

    /// Columns before the 1st in a Monday-first grid.
    private static func mondayOffset(of date: Date) -> Int {
        (Calendar.iso8601Monday.component(.weekday, from: date) + 5) % 7
    }

}

private extension Text {
    /// A day's number inside its ring in the month (#1444): the smallest text
    /// style, so it follows the text size, held at XXXL where the ring stops
    /// holding it.
    func monthDayNumber() -> some View {
        font(FouleeFont.caption2.weight(.semibold))
            .fixedSize()
    }
}
