import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The « Séance » page of a walk or a run (#1176, maquette
/// `docs/design/seance-montre`): what is in colour speaks of the sport, what is
/// in white speaks of the session.
///
/// At the top, the sport under way with its own time, pace and kilometres,
/// counted over the whole outing so they never restart at a change of sport
/// (#250). Below a rule, the session: its duration, kilometres (the cadence
/// when the kilometres are at the top), calories and a heart that beats at
/// the measured rate. The pace is said once, up there; the
/// line « Course · 5:32 » and the tiles it doubled are gone.
///
/// The session's duration stays a `Text(timerInterval:)` (#458), and so does
/// the sport's: the system runs both between batches.
struct WatchPaceBoard: View {
    let metrics: WatchWorkoutMetrics
    /// What the top shows for this sport (#1228).
    let board: WatchBoard
    /// The kilometre just run, shown in place of the session for 8 s (#1180).
    var kilometre: KilometreSplit?
    var onCloseKilometre: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var sportFigureSize: CGFloat { WatchBoardSize.sportFigure }
    private var sessionFigureSize: CGFloat { WatchBoardSize.sessionFigure }
    private var captionSize: CGFloat { WatchBoardSize.caption }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            sport
            Divider()
            // The kilometre takes the session's place at the same height, so
            // the curve below never moves (#1180).
            session
                .opacity(kilometre == nil ? 1 : 0)
                .overlay(alignment: .topLeading) {
                    if let kilometre {
                        WatchKilometreDetail(split: kilometre, figureSize: sessionFigureSize, captionSize: captionSize)
                            .onTapGesture(perform: onCloseKilometre)
                            .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: 6)))
                    }
                }
                .animation(.easeOut(duration: 0.35), value: kilometre)
            if showsCurve {
                WatchHeartRateCurve(
                    readings: metrics.heartRateTrace,
                    bands: metrics.heartRateZoneBands,
                    zone: metrics.heartRateZone
                )
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// On a 40 or 41 mm, an interval plan's countdown above the board needs
    /// the room the curve would take (#1328).
    private var showsCurve: Bool { !(WatchBoardSize.isCompact && metrics.intervals != nil) }

    // MARK: - The sport

    private var sport: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            HStack(alignment: .firstTextBaseline) {
                figure(board.leading, alignment: .leading)
                Spacer(minLength: 4)
                figure(board.trailing, alignment: .trailing)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenTop)
    }

    /// « Course, 12 minutes et 40 secondes, allure …, 1,84 kilomètre ».
    private var spokenTop: String {
        var parts = [board.header]
        if board.showsSportClock { parts.append(spokenDurationText(seconds: metrics.activityElapsed(at: .now))) }
        return (parts + [board.leading.spoken, board.trailing.spoken]).joined(separator: ", ")
    }

    /// « COURSE · 12:40 » in the sport's colour, or « En pause » while the
    /// clocks stand still (#384).
    @ViewBuilder private var header: some View {
        Group {
            if metrics.isPaused {
                Text("En pause")
                    .foregroundStyle(FouleeColor.pausing)
            } else {
                HStack(spacing: 0) {
                    Text(verbatim: board.header)
                    if board.showsSportClock {
                        Text(verbatim: " · ")
                        sportClock
                    }
                }
                .foregroundStyle(metrics.activity.tint)
            }
        }
        .sectionEyebrow(wristSize: captionSize)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    @ViewBuilder private var sportClock: some View {
        switch metrics.activityClockReading {
        case .running(let since):
            Text(timerInterval: since...since.addingTimeInterval(WatchWorkoutMetrics.clockSpan), countsDown: false)
        case .stopped(let elapsed):
            Text(elapsed.walkClockText)
        }
    }

    private func figure(_ figure: WatchBoard.Figure, alignment: HorizontalAlignment) -> some View {
        VStack(alignment: alignment, spacing: 0) {
            Group {
                switch figure.value {
                case .text(let value): Text(value)
                case .sessionClock: WatchSessionClockText(metrics: metrics)
                }
            }
            .scaledNumericFont(size: sportFigureSize, weight: .semibold)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            Text(figure.unit)
                .scaledSystemFont(size: captionSize)
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - The session

    private var session: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Séance")
                .sectionEyebrow(wristSize: captionSize)
                .accessibilityAddTraits(.isHeader)
            switch board.session {
            case .heartRateOnly:
                heartRate
            case .full, .stepCadence:
                HStack(alignment: .firstTextBaseline) {
                    WatchSessionClock(metrics: metrics, size: sessionFigureSize)
                    Spacer(minLength: 4)
                    besideClock
                }
                HStack(alignment: .firstTextBaseline) {
                    sessionFigure(
                        "\(metrics.activeCalories)",
                        unit: MetricID.calories.unit,
                        tint: MetricPalette.calories,
                        spoken: MetricID.calories.spokenText(Double(metrics.activeCalories))
                    )
                    Spacer(minLength: 4)
                    heartRate
                }
            }
        }
    }

    /// Beside the session's clock: its distance, or the cadence of a walk or
    /// a run alone, whose kilometres are at the top.
    @ViewBuilder private var besideClock: some View {
        switch board.session {
        case .full(let distanceUnit?):
            distance(unit: distanceUnit)
        case .stepCadence(let cadence):
            if case .text(let value) = cadence.value {
                sessionFigure(value, unit: cadence.unit, tint: MetricPalette.steps, spoken: cadence.spoken)
            }
        case .full(nil), .heartRateOnly:
            EmptyView()
        }
    }

    /// The session's distance: kilometres or miles, as `unit` says, or
    /// metres in a pool, which is measured in them.
    @ViewBuilder private func distance(unit: String) -> some View {
        if unit == "m" {
            let meters = Int(metrics.distanceMeters.rounded())
            sessionFigure("\(meters)", unit: unit, tint: MetricPalette.distance, spoken: String(localized: "\(meters) mètres"))
        } else {
            sessionFigure(
                distanceValue(km: metrics.distanceKm),
                unit: unit,
                tint: MetricPalette.distance,
                spoken: spokenDistanceText(km: metrics.distanceKm)
            )
        }
    }

    private func sessionFigure(_ value: String, unit: String, tint: Color, spoken: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            Text(value)
                .scaledNumericFont(size: sessionFigureSize, weight: .semibold)
            Text(unit)
                .scaledSystemFont(size: captionSize + 1, weight: .semibold)
                .foregroundStyle(tint)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spoken)
    }

    private var heartRate: some View {
        HStack(alignment: .firstTextBaseline, spacing: 4) {
            WatchBeatingHeart(bpm: metrics.heartRate)
                .scaledSystemFont(size: captionSize + 2)
            Text(metrics.heartRate.map { "\($0)" } ?? "—")
                .scaledNumericFont(size: sessionFigureSize, weight: .semibold)
            if metrics.heartRateIsExternal { WatchSensorMark(size: captionSize - 2) }
        }
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(metrics.spokenHeartRate)
    }
}

/// Beside a heart rate a strap or an armband measures (#1220); VoiceOver says
/// it with the figure.
struct WatchSensorMark: View {
    let size: CGFloat

    var body: some View {
        Image(systemName: FouleeIcon.sensor)
            .scaledSystemFont(size: size)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
    }
}

/// A heart that beats at the measured rate (#1176): one pulse every
/// `60 / bpm` s, up to 1.25 then 1.12. Still with « Réduire les animations »,
/// on the dimmed screen, or without a reading.
struct WatchBeatingHeart: View {
    let bpm: Int?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var isDimmed

    var body: some View {
        if let bpm, bpm > 0, !reduceMotion, !isDimmed {
            TimelineView(.periodic(from: .now, by: 60 / Double(bpm))) { context in
                heart.keyframeAnimator(initialValue: 1.0, trigger: context.date) { content, scale in
                    content.scaleEffect(scale)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(1.25, duration: 0.1)
                        CubicKeyframe(1.0, duration: 0.1)
                        CubicKeyframe(1.12, duration: 0.08)
                        CubicKeyframe(1.0, duration: 0.14)
                    }
                }
            }
        } else {
            heart
        }
    }

    private var heart: some View {
        Image(systemName: FouleeIcon.heart)
            .foregroundStyle(MetricPalette.heartRate)
            .accessibilityHidden(true)
    }
}
