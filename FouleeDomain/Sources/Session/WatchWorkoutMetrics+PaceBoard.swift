import Foundation

/// The « Séance » page of a walk or a run (#1176, ADR 0008): the sport under
/// way at the top, its time and kilometres counted over the whole outing; the
/// session below.
nonisolated public extension WatchWorkoutMetrics {
    /// Whether the page takes the walk-and-run layout: a sport with a pace,
    /// and nothing that brings its own figures (a strength set, a pool).
    var showsPaceBoard: Bool {
        activity.sport.descriptor.speedDisplay == .pace && strength == nil && pool == nil
    }

    /// The sport's own clock, over every leg of it: run by the system between
    /// batches like the session's (#458), standing still while paused.
    var activityClockReading: ClockReading {
        guard let timerBasis else { return .stopped(activityTotals.elapsed) }
        return .running(since: timerBasis.addingTimeInterval(elapsed - activityTotals.elapsed))
    }

    /// The sport's time at `now`, read off the same basis as the screen.
    func activityElapsed(at now: Date) -> TimeInterval {
        switch activityClockReading {
        case .running(let since): max(0, now.timeIntervalSince(since))
        case .stopped(let elapsed): elapsed
        }
    }

    /// The top of the page as VoiceOver says it: « Course, 12 minutes et
    /// 40 secondes, allure 5 minutes et 32 secondes par kilomètre,
    /// 1,84 kilomètre ».
    func paceBoardSpokenText(at now: Date, locale: Locale = .app) -> String {
        var parts = [activity.label, spokenDurationText(seconds: activityElapsed(at: now), locale: locale)]
        if let pace = recentPaceSecondsPerKm {
            parts.append(kitText("allure \(spokenPaceText(secondsPerKm: pace, locale: locale))", locale: locale))
        }
        parts.append(MetricID.distance.spokenText(activityTotals.distanceKm, locale: locale))
        return parts.joined(separator: ", ")
    }
}
