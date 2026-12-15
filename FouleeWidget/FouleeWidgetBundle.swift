import SwiftUI
import WidgetKit

@main
struct FouleeWidgetBundle: WidgetBundle {
    var body: some Widget {
        StreakWidget()
        TodayProgressWidget()
        DayWidget()
        StatWidget()
        HydrationWidget()
        StartOutingControl()
        LogWaterControl()
    }
}
