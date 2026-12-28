import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Faire une pause » under the streak (#753): how long, in one menu, and no
/// reason asked. While it runs, until when, and « Reprendre ».
struct StreakPauseRow: View {
    let preferences: UserPreferences
    /// Today's goal is reached: a pause then starts tomorrow.
    let isGoalMet: Bool

    @Dependency(\.date) private var date

    private var current: StreakPause? { preferences.streakPauses.current(at: date.now) }

    var body: some View {
        AdaptiveStack(
            stacked: VStackLayout(alignment: .leading, spacing: 10),
            regular: HStackLayout(alignment: .center, spacing: 12)
        ) {
            VStack(alignment: .leading, spacing: 2) {
                if let current {
                    Label(title(of: current), systemImage: FouleeIcon.pause)
                        .font(FouleeFont.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    caption("Tes jours d'affilée t'attendent. Ton prochain objectif atteint met fin à la pause.")
                } else {
                    Text("Malade, en voyage ?")
                        .font(FouleeFont.headline)
                        .fixedSize(horizontal: false, vertical: true)
                    caption("En pause, tes jours d'affilée ne montent pas et ne se cassent pas.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            if current != nil {
                Button { preferences.streakPauses = preferences.streakPauses.resumed(at: date.now) } label: {
                    ActionPillLabel(title: "Reprendre", style: .secondary, size: .compact)
                }
                .buttonStyle(.pressable)
            } else {
                Menu {
                    ForEach(lengths, id: \.self) { length in
                        Button(length.label) { start(length) }
                    }
                } label: {
                    ActionPillLabel(title: "Faire une pause", style: .secondary, size: .compact)
                }
                .buttonStyle(.pressable)
            }
        }
        .foregroundStyle(FouleeColor.ink)
        .padding(16)
        .fouleeGlass()
        .sensoryFeedback(.selection, trigger: preferences.streakPauses)
    }

    /// « Aujourd'hui » pauses nothing once today's goal is reached.
    private var lengths: [StreakPause.Length] {
        StreakPause.Length.allCases.filter { !isGoalMet || $0 != .today }
    }

    private func start(_ length: StreakPause.Length) {
        preferences.streakPauses.append(StreakPause(length, at: date.now, isGoalMet: isGoalMet))
    }

    private func title(of pause: StreakPause) -> LocalizedStringResource {
        let today = CalendarDay(date.now)
        if pause.firstDay > today { return "En pause dès demain" }
        if pause.isOpenEnded { return "En pause jusqu'à ton retour" }
        if pause.lastDay == today { return "En pause aujourd'hui" }
        return "En pause jusqu'au \(pause.lastDay.start().dayText)"
    }

    private func caption(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(FouleeFont.footnote)
            .foregroundStyle(FouleeColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private extension StreakPause.Length {
    var label: LocalizedStringResource {
        switch self {
        case .today: "Aujourd'hui"
        case .threeDays: "3 jours"
        case .week: "Une semaine"
        case .untilReturn: "Jusqu'à ce que je revienne"
        }
    }
}
