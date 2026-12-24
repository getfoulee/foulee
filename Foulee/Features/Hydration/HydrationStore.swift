import AppIntents
import Dependencies
import FouleeIntents
import FouleeDomain
import Observation
import WidgetKit

/// Today's water intake, backed by Apple Health (`dietaryWater`). The app never
/// asks for a typed amount: each "J'ai bu" logs one glass. Kept separate from
/// `TodayStore` so the hydration card refreshes independently.
@Observable
final class HydrationStore {
    @ObservationIgnored @Dependency(\.healthWater) private var healthWater
    @ObservationIgnored @Dependency(\.healthMetrics) private var healthMetrics
    @ObservationIgnored @Dependency(\.date) private var date

    private(set) var intakeML = 0

    /// Set when the last "J'ai bu" write failed — cleared on the next success.
    /// Drives the card's failure banner so a dropped glass is never silent.
    private(set) var lastError: FailureNotice?

    /// The user explicitly denied writing `dietaryWater` in Santé. Refreshed
    /// alongside the intake; drives the "Autorise l'eau dans Santé" banner.
    private(set) var writeDenied = false

    /// The Hydratation sheet is up (#1308): its own toast confirms the glass,
    /// so the home's, hidden under it, leaves the confirmation alone.
    var isDetailShown = false

    /// Bumped on every refresh. A read that started earlier but finishes later
    /// (a slow HealthKit query) must NOT overwrite a newer value — otherwise a
    /// glass logged on the watch, or a fresh "J'ai bu" tap, gets clobbered by
    /// the refresh that fires when the app returns to the foreground. Only the
    /// most recent refresh is allowed to commit.
    @ObservationIgnored private var refreshGeneration = 0
    @ObservationIgnored private var observerTask: Task<Void, Never>?
    /// The day `intakeML` was read on, `nil` before the first read that
    /// answered: a failed read keeps the intake only within that day.
    @ObservationIgnored private var intakeDay: Date?

    /// Refresh whenever `dietaryWater` changes in Health — including water that
    /// synced in from the watch — so the card reflects the other device without
    /// the user reopening the app. Idempotent; safe to call on appear.
    func startObserving() {
        guard observerTask == nil else { return }
        let changes = healthWater.observeWaterChanges()
        observerTask = Task { [weak self] in
            for await _ in changes {
                // Gone with the screen (#783): the stream ends here.
                guard let self else { return }
                await refresh()
            }
        }
    }

    func refresh() async {
        refreshGeneration += 1
        let generation = refreshGeneration
        async let deniedCheck = healthWater.waterWriteDenied()
        let value = try? await healthWater.todayWaterML()
        let denied = await deniedCheck
        guard generation == refreshGeneration else { return }
        writeDenied = denied
        let today = Calendar.current.startOfDay(for: date.now)
        // A failed read is no new intake, not an empty day (#1557): the card
        // keeps what it read today and the widget keeps its own value. Only
        // an intake read on another day goes: it is not today's.
        guard let value else {
            if intakeDay != today { intakeML = 0 }
            return
        }
        intakeML = value
        intakeDay = today
        // Keep the hydration widget's ring in sync with what the app shows.
        SharedStore.updateWater(intakeML: value)
    }

    /// Called when the user turns hydration on: prompt for Health access (so
    /// `dietaryWater` can be written/read), then load today's intake.
    func enable() async {
        _ = try? await healthMetrics.requestAuthorization()
        await refresh()
    }

    /// Log one glass to Health, then re-read so the card reflects it. Surfaces
    /// the same confirmation toast as the notification action — with its
    /// « Annuler » — and shifts the reminder grid so the next one lands a full
    /// interval after this glass. A denied authorization or a failed save
    /// raises the card's banner instead of silently dropping the glass.
    func logGlass(ml: Int) async {
        guard !(await healthWater.waterWriteDenied()) else {
            writeDenied = true
            return
        }
        writeDenied = false
        let sample: UUID
        do {
            sample = try await healthWater.logWater(ml)
            lastError = nil
        } catch {
            lastError = FailureNotice(.logWater, error: error)
            return
        }
        // Same reason as the home button's outing (issue #608): the glass
        // logged here is the habit Siri should suggest.
        _ = try? await LogWaterIntent().donate()
        await refresh()
        // The water only (#787).
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.hydration)
        let previous = await HydrationReminderScheduler().recordDrinkAndReschedule()
        HydrationNotification.confirm(
            kind: "drank",
            amount: ml,
            undo: HydrationNotification.Undo(sample: sample, milliliters: ml, previousDrinkAt: previous)
        )
    }

    /// Take a glass back (issue #354): delete the sample it wrote, then put
    /// the reminder grid back where it was before it. `false` when Santé
    /// refused — the glass is still there, and the toast says so.
    func undo(_ glass: HydrationNotification.Undo) async -> Bool {
        guard await delete(glass.sample) else { return false }
        await HydrationReminderScheduler().restoreDrinkAndReschedule(previous: glass.previousDrinkAt)
        return true
    }

    /// Delete a glass from « Verre par verre » (#1308). Only one Foulée wrote:
    /// another app's water is never touched. `false` when it is not Foulée's
    /// or Santé refused.
    func delete(_ glass: WaterSample) async -> Bool {
        guard glass.isOwn else { return false }
        return await delete(glass.id)
    }

    private func delete(_ sample: UUID) async -> Bool {
        do {
            try await healthWater.deleteWater(sample)
        } catch {
            return false
        }
        await refresh()
        // The water only (#787).
        WidgetCenter.shared.reloadTimelines(ofKind: WidgetKind.hydration)
        return true
    }
}
