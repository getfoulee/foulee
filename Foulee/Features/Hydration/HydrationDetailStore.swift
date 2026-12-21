import Dependencies
import FouleeDomain
import Foundation
import Observation

/// Loads the Hydratation screen (issue #355): today's glasses one by one, and
/// the week so far. The intake itself stays `HydrationStore`'s, shared
/// with the home card; this one only adds what the screen alone shows.
@Observable
final class HydrationDetailStore {
    /// Today's glasses, newest first: the one just drunk is the one looked
    /// for (issue #361).
    private(set) var samples: [WaterSample] = []
    private(set) var history: HydrationHistory?
    private(set) var lastError: FailureNotice?

    @ObservationIgnored
    @Dependency(\.healthWater) private var healthWater

    @ObservationIgnored
    @Dependency(\.date) private var date

    func load(goalML: Int) async {
        do {
            async let samples = healthWater.waterToday()
            async let series = healthWater.waterSeries(HydrationHistory.window)
            let (today, days) = try await (samples, series)
            self.samples = today.sorted { $0.date > $1.date }
            history = HydrationHistory.make(series: days, goalML: goalML, now: date.now)
            lastError = nil
        } catch {
            lastError = FailureNotice(.read, error: error)
        }
    }
}
