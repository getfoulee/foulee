import Charts
import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Per-metric stats, opened by tapping a card on the Today screen. A segmented
/// control switches the chart between Jour (hourly bars), Semaine and Mois
/// (daily bars) and Année (monthly bars). Presented as a sheet.
struct MetricStatsScreen: View {
    let metric: MetricID
    /// Daily goal for steps/minutes (draws a reference line); nil otherwise.
    var dailyGoal: Double?
    /// « Voir le bilan » under the minutes (#1316): the Bilan of the range on
    /// screen, opened once this sheet is gone.
    var onSummary: ((RecapPeriod.Kind) -> Void)?
    var onClose: () -> Void

    @State private var store: MetricStatsStore
    @State private var selectedDate: Date?

    init(
        metric: MetricID,
        dailyGoal: Double?,
        onSummary: ((RecapPeriod.Kind) -> Void)? = nil,
        onClose: @escaping () -> Void
    ) {
        self.metric = metric
        self.dailyGoal = dailyGoal
        self.onSummary = onSummary
        self.onClose = onClose
        _store = State(initialValue: MetricStatsStore(metric: metric))
    }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            SheetBackground()
            ScrollView {
                FouleeGlassGroup {
                    VStack(spacing: 16) {
                        header
                        rangePicker
                        chartCard
                        if !store.isEmpty {
                            summaryCard
                        }
                        // The minutes are what the Bilan tells (#1316).
                        if metric == .minutes, let onSummary {
                            SecondaryButton(title: "Voir le Bilan", systemIcon: FouleeIcon.sparkle) {
                                onSummary(store.range.recapKind)
                            }
                        }
                    }
                    .screenColumn()
                    .padding(.top, 24)
                    .padding(.bottom, 40)
                }
            }
            SheetCloseButton(action: onClose)
        }
        .task(id: store.range) { await store.load() }
        .refreshable { await store.load() }
    }

    /// The icon above the titles at the accessibility sizes: beside it,
    /// « STATISTIQUES » broke into syllables.
    private var header: some View {
        AdaptiveStack(stacked: VStackLayout(alignment: .leading, spacing: 8), regular: HStackLayout(spacing: 12)) {
            Image(systemName: metric.glyph)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(metric.tint)
                .frame(width: 46, height: 46)
                .background(metric.tint.opacity(0.16), in: RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text("Statistiques")
                    .sectionEyebrow(isHeader: false)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(metric.fullTitle)
                    .font(FouleeFont.largeTitle)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.trailing, 48) // clear of the close button
    }

    private var rangePicker: some View {
        Picker("Période", selection: $store.range) {
            ForEach(MetricRange.allCases) { range in
                Text(range.label)
                    .tag(range)
            }
        }
        .periodPickerStyle()
    }

    private var chartCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(chartTitle)
                .font(FouleeFont.headline)
            // An indicator only for the very first read: afterwards the chart
            // in place stays until the next one replaces it (#918).
            if store.isLoading, !store.hasChart {
                ProgressView()
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else if let failure = store.lastError, store.isEmpty {
                // A read that failed is not an empty period: say so, in
                // place of « Pas encore de données ».
                FailureNoticeView(notice: failure, alignment: .center)
                    .frame(maxWidth: .infinity, minHeight: 200)
            } else if store.isEmpty {
                emptyChart
            } else {
                chart.frame(height: 200)
                    .motionAnimation(.snappy, value: store.bars)
                // The chart in place is the last read that worked.
                if let failure = store.lastError {
                    FailureNoticeView(notice: failure)
                }
            }
        }
        .padding(18)
        .fouleeGlass()
    }

    private var chartUnit: Calendar.Component {
        switch store.shownRange {
        case .today: .hour
        case .week, .month: .day
        case .year: .month
        }
    }

    /// The bar under the finger while scrubbing.
    private var selectedPoint: MetricPoint? {
        selectedDate.flatMap { store.bars.bucket(containing: $0) }
    }

    private var chart: some View {
        // Looked up once per pass, not once per bar.
        let selected = selectedPoint
        return Chart {
            ForEach(store.bars) { point in
                BarMark(
                    x: .value("Temps", point.date, unit: chartUnit),
                    y: .value(metric.fullTitle, point.value)
                )
                .foregroundStyle(barStyle(for: point.value))
                .opacity(selected == nil || selected?.id == point.id ? 1 : 0.4)
                .cornerRadius(3)
                .accessibilityLabel(Text(point.date, format: spokenDateFormat))
                .accessibilityValue(metric.formattedWithUnit(point.value))
            }
            if let selected {
                RuleMark(x: .value("Temps", selected.date, unit: chartUnit))
                    .foregroundStyle(metric.tint.opacity(0.55))
                    .lineStyle(StrokeStyle(lineWidth: 1.5))
                    .annotation(
                        position: .top,
                        spacing: 6,
                        overflowResolution: .init(x: .fit(to: .chart), y: .fit(to: .chart))
                    ) {
                        callout(selected)
                    }
            }
        }
        .chartXSelection(value: $selectedDate)
        // ~25% headroom above the tallest bar so the scrub tooltip floats in
        // free space instead of clipping the chart's top edge.
        .chartYScale(domain: 0...yMax)
        .modifier(ChartSpan(span: store.chartSpan))
        .chartXAxis {
            AxisMarks(values: xAxisValues) { _ in
                AxisGridLine()
                // A month's initial sits under its bar, not on its first day.
                AxisValueLabel(format: xAxisFormat, centered: store.shownRange == .year ? true : nil)
            }
        }
        .chartYAxis {
            // Minutes read as durations on the axis too (#370): « 2 h », not
            // « 120 ». The other metrics keep the chart's own labels.
            AxisMarks(position: .leading) { value in
                AxisGridLine()
                AxisTick()
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(metric.axisText(amount))
                    }
                }
            }
            // The daily goal as a tinted reference line on the Y axis: it sits
            // behind the bars (like the chart's own grid lines) with an
            // "Objectif" label on the trailing edge — no line slashing over
            // the bars, no floating callout.
            if let goalLine {
                AxisMarks(position: .trailing, values: [goalLine]) {
                    AxisGridLine().foregroundStyle(metric.tint.opacity(0.45))
                    AxisValueLabel {
                        Text("Objectif")
                            .font(FouleeFont.caption)
                            .foregroundStyle(metric.labelTint)
                    }
                }
            }
        }
        // Light tick each time the scrub lands on a different bar.
        .sensoryFeedback(.selection, trigger: selected?.id)
        // Past it, the Y figures and « Objectif » took the plot's width; the
        // summary below states the figures at full size.
        .cappedTextSize()
    }

    /// The daily goal to mark on the Y axis (steps/minutes, daily bars only:
    /// an hour or a month's total does not compare with it).
    private var goalLine: Double? {
        switch store.shownRange {
        case .today, .year: nil
        case .week, .month: dailyGoal
        }
    }

    private var yMax: Double {
        let dataMax = store.bars.map(\.value).max() ?? 0
        let top = max(dataMax, goalLine ?? 0)
        return top > 0 ? top * 1.25 : 1
    }

    /// Tooltip shown above the scrubbed bar: a solid Encre bubble, the
    /// redesign's dark card (#1417), its text in the palette's dark-mode
    /// shades. Opaque so it stays unmistakable in both themes, and readable
    /// whatever the bar's colour — white on Piste was only 3:1.
    private func callout(_ point: MetricPoint) -> some View {
        VStack(spacing: 1) {
            Text(point.date, format: calloutFormat)
                .font(FouleeFont.caption.weight(.semibold))
                .foregroundStyle(FouleeColor.secondaryText)
            Text(metric.formattedWithUnit(point.value))
                .scaledNumericFont(size: 15, weight: .semibold)
                .foregroundStyle(FouleeColor.ink)
        }
        .environment(\.colorScheme, .dark)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(FouleeColor.inkSurface, in: RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous))
        .shadow(color: FouleeColor.inkSurface.opacity(0.3), radius: 8, y: 3)
        .fixedSize()
    }

    private func barStyle(for value: Double) -> AnyShapeStyle {
        // Below-goal daily bars are muted so goal-met days stand out; the
        // hours, the months and goal-less metrics use the metric's tint
        // throughout.
        if let goalLine, value < goalLine {
            return AnyShapeStyle(FouleeColor.muted)
        }
        return AnyShapeStyle(metric.tint.gradient)
    }

    private var chartTitle: LocalizedStringResource {
        switch store.shownRange {
        case .today: "\(metric.fullTitle) par heure"
        case .week, .month: "\(metric.fullTitle) par jour"
        case .year: "\(metric.fullTitle) par mois"
        }
    }

    /// Side by side, or stacked once text reaches the accessibility sizes:
    /// three figures in a row ran into each other there (issue #408).
    private var summaryCard: some View {
        FigureRow {
            ForEach(summaryItems.indices, id: \.self) { index in
                summaryCell(label: summaryItems[index].label, value: summaryItems[index].value)
            }
        }
        .padding(18)
        .fouleeGlass()
    }

    private var summaryItems: [(label: LocalizedStringResource, value: String)] {
        switch store.shownRange {
        case .today:
            [("Total", metric.formattedWithUnit(store.total)),
             ("Meilleure heure", metric.formattedWithUnit(store.best))]
        case .week, .month, .year:
            [("Total", metric.formattedWithUnit(store.total)),
             ("Moyenne / jour", metric.formattedWithUnit(store.average)),
             ("Meilleur jour", metric.formattedWithUnit(store.best))]
        }
    }

    private func summaryCell(label: LocalizedStringResource, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .scaledNumericFont(size: 20, weight: .semibold)
                .minimumScaleFactor(0.7)
                .lineLimit(1)
            Text(label)
                .font(FouleeFont.caption)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label))
        .accessibilityValue(value)
    }
}

/// The screen's small pieces, apart from its body so the type stays within
/// its length budget.
private extension MetricStatsScreen {
    /// Says why the chart is empty and what to try (#369), rather than a bare
    /// « Aucune donnée ».
    var emptyChart: some View {
        EmptyState(
            systemImage: metric.glyph,
            title: Text("Pas encore de données"),
            message: store.shownRange == .today
                ? Text("Rien n'est encore enregistré aujourd'hui. Choisis une autre période pour voir tes jours passés.")
                : Text(verbatim: DegradedState.noData.message)
        ) {
            // A past period with nothing in it is the one hint of a refused
            // read: HealthKit never says so (issue #611). Today is just early.
            if store.shownRange != .today, let remedy = DegradedState.noData.remedy {
                RemedyButton(remedy: remedy)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 200)
    }

    var calloutFormat: Date.FormatStyle {
        switch store.shownRange {
        case .today: .dateTime.hour().locale(.app)
        case .week, .month: .dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(.app)
        case .year: .dateTime.month(.wide).year().locale(.app)
        }
    }

    /// A bar's name for VoiceOver: its hour, its day or its month in full.
    var spokenDateFormat: Date.FormatStyle {
        switch store.shownRange {
        case .today: .dateTime.hour().locale(.app)
        case .week, .month: .dateTime.weekday(.wide).day().month(.wide).locale(.app)
        case .year: .dateTime.month(.wide).year().locale(.app)
        }
    }

    var xAxisFormat: Date.FormatStyle {
        switch store.shownRange {
        case .today: .dateTime.hour().locale(.app)
        case .week: .dateTime.weekday(.narrow).locale(.app)
        case .month: .dateTime.day().month(.narrow).locale(.app)
        case .year: .dateTime.month(.narrow).locale(.app)
        }
    }

    /// One mark per month for the year's twelve bars, about six otherwise.
    var xAxisValues: AxisMarkValues {
        store.shownRange == .year ? .stride(by: .month) : .automatic(desiredCount: 6)
    }
}

/// Stretches the X axis to `span` when there is one; the chart fits its
/// bars otherwise.
private struct ChartSpan: ViewModifier {
    let span: ClosedRange<Date>?

    func body(content: Content) -> some View {
        if let span {
            content.chartXScale(domain: span)
        } else {
            content
        }
    }
}

private struct MetricStatsPreview: View {
    init() { prepareDependencies { $0.healthMetrics = .previewValue } }
    var body: some View {
        MetricStatsScreen(metric: .steps, dailyGoal: Double(DailyGoals.Defaults.steps), onClose: {})
    }
}

#Preview { MetricStatsPreview() }
