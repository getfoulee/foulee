import Dependencies
import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// « Programmer sur ta montre » (#756, #1299): a sport, a duration, a day and a time, sent
/// to the watch's Exercice app by WorkoutKit — and the challenges still to
/// come, each removable.
struct ChallengeSheet: View {
    let store: ChallengeStore
    /// Favourites first, only those the Exercice app takes.
    let sports: [SportID]
    var onClose: () -> Void

    @State private var sport: SportID
    @State private var minutes = StreakChallenge.defaultMinutes
    @State private var when: Date
    @State private var scheduledCount = 0
    @Dependency(\.date) private var date

    init(store: ChallengeStore, sports: [SportID], onClose: @escaping () -> Void) {
        @Dependency(\.date) var date
        self.store = store
        self.sports = sports
        self.onClose = onClose
        _sport = State(initialValue: sports.first ?? .walking)
        _when = State(initialValue: StreakChallenge.defaultDate(after: date.now, calendar: .current))
    }

    private var challenge: StreakChallenge {
        StreakChallenge(sport: sport, minutes: minutes, date: when)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                SheetHeader(eyebrow: "Défi", title: "Programmer sur ta montre")
                if store.isSupported {
                    form
                    if !store.upcoming.isEmpty { upcoming }
                } else {
                    Label("Il faut une Apple Watch jumelée pour programmer un défi.", systemImage: FouleeIcon.noWatch)
                        .font(FouleeFont.callout)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
            }
            .screenColumn()
            .padding(.top, 28)
            .padding(.bottom, 40)
        }
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
        .presentationBackground { SheetBackground() }
        .sensoryFeedback(.success, trigger: scheduledCount)
        .task { await store.load() }
    }

    @ViewBuilder private var form: some View {
        GlassSection("Sport") {
            Picker("Sport", selection: $sport) {
                ForEach(sports, id: \.self) { sport in
                    Label(sport.descriptor.label, systemImage: sport.descriptor.glyph).tag(sport)
                }
            }
            .pickerStyle(.menu)
            .tint(FouleeColor.accentText)
        }
        GlassSection("Durée") {
            SettingsSlider(
                title: "Durée",
                value: $minutes,
                range: StreakChallenge.minutesRange,
                step: StreakChallenge.minutesStep,
                tint: FouleeColor.accentMid
            ) { "\($0) min" }
        }
        GlassSection("Quand", footer: "Ton défi t'attend dans l'app Exercice de ta montre, à l'heure choisie.") {
            DatePicker("Quand", selection: $when, in: date.now..., displayedComponents: [.date, .hourAndMinute])
                .tint(FouleeColor.accentText)
        }
        if store.isDenied {
            VStack(alignment: .leading, spacing: 6) {
                Text("La programmation est refusée : autorise-la dans les réglages de Foulée.")
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
                RemedyButton(remedy: .openSettings)
            }
        }
        PrimaryButton(title: "Programmer", systemIcon: FouleeIcon.calendarAdd) {
            Task {
                if await store.schedule(challenge) { scheduledCount += 1 }
            }
        }
        .disabled(!challenge.isSchedulable(at: date.now))
    }

    private var upcoming: some View {
        GlassSection("À venir") {
            ForEach(store.upcoming) { scheduled in
                HStack(spacing: 12) {
                    Image(systemName: scheduled.glyph)
                        .foregroundStyle(FouleeColor.accentText)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: scheduled.title)
                            .font(FouleeFont.headline)
                        Text(scheduled.date, format: .dateTime.weekday(.wide).day().month().hour().minute().locale(.app))
                            .font(FouleeFont.footnote)
                            .foregroundStyle(FouleeColor.secondaryText)
                    }
                    .accessibilityElement(children: .combine)
                    Spacer()
                    Button {
                        Task { await store.remove(scheduled) }
                    } label: {
                        Image(systemName: FouleeIcon.delete)
                            .foregroundStyle(FouleeColor.secondaryText)
                            .frame(minWidth: 20, minHeight: 20)
                            .touchTarget(drawn: 20)
                    }
                    .buttonStyle(.pressable)
                    .accessibilityLabel(Text("Supprimer \(scheduled.title)"))
                }
            }
        }
    }
}
