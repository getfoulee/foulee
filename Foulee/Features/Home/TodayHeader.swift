import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The top of the home (#1413): the signature over the day (#1550), the
/// weather and the settings on one line, then « Aujourd'hui » and the days in
/// a row.
///
/// VoiceOver reads the title first, with the day, as the screen's header.
struct TodayHeader: View {
    var snapshot: TodaySnapshot
    /// The position is refused: no forecast will come, and the header says
    /// where to learn why.
    var locationRefused = false
    var onWeatherTap: () -> Void
    var onOpenRecap: () -> Void
    var onOpenSettings: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    BrandSignature()
                    Text(verbatim: snapshot.date.sentenceDayText)
                        .font(FouleeFont.headline)
                        .foregroundStyle(FouleeColor.secondaryText)
                        .fixedSize(horizontal: false, vertical: true)
                        // Read with the title, below.
                        .accessibilityHidden(true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if snapshot.weather.isAvailable {
                    weatherButton
                } else if locationRefused {
                    missingWeatherButton
                }
                RoundActionButton(label: "Réglages", systemImage: FouleeIcon.settingsOutline, action: onOpenSettings)
            }
            // The streak under the title at the accessibility sizes: beside
            // it, « Aujourd'hui » was cut to « Aujou… ».
            AdaptiveStack(
                stacked: VStackLayout(alignment: .leading, spacing: 8),
                regular: HStackLayout(alignment: .center, spacing: 12)
            ) {
                Text("Aujourd'hui")
                    .font(FouleeFont.largeTitle)
                    .foregroundStyle(FouleeColor.ink)
                    // Shrinks rather than breaking into « Aujourd'-hui » on a
                    // narrow iPhone at a large text size.
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .accessibilityLabel(Text(verbatim: "\(String(localized: "Aujourd'hui")), \(snapshot.date.sentenceDayText)"))
                    .accessibilityAddTraits(.isHeader)
                    .accessibilitySortPriority(1)
                // The streak lives in the Bilan, on the month in progress (#445).
                TodayStreakBadge(
                    streak: snapshot.streak,
                    bestStreak: snapshot.bestStreak,
                    limit: snapshot.streakLimit,
                    isPaused: snapshot.isPaused,
                    onTap: onOpenRecap
                )
            }
        }
        .accessibilityElement(children: .contain)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The sky and the temperature, opening the forecast's detail.
    private var weatherButton: some View {
        Button(action: onWeatherTap) {
            HStack(spacing: 6) {
                // The sky's own symbol (#1310): a sun beside « Pluie » contradicted it.
                if let sky = snapshot.weather.sky {
                    Image(systemName: sky.glyph)
                        .foregroundStyle(sky.tint)
                }
                Text(verbatim: TemperatureText.figure(celsius: snapshot.weather.temperatureCelsius))
                    .foregroundStyle(FouleeColor.ink)
            }
            .font(FouleeFont.headline)
            .frame(minHeight: 44)
            .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel(weatherLabel)
        .accessibilityValue(
            "\(TemperatureText.spoken(celsius: snapshot.weather.temperatureCelsius)), \(snapshot.weather.condition), "
                + snapshot.weather.advice
        )
        .accessibilityHint("Voir le détail météo")
        // Same handle the old weather card carried: the App Store capture
        // (issue #235) taps it to open the sheet.
        .accessibilityIdentifier(TodayAccessibility.weatherCard)
    }

    /// In place of the weather when the position is refused: a quiet glyph
    /// that opens the same sheet, which says why and leads to iOS's Settings.
    private var missingWeatherButton: some View {
        Button(action: onWeatherTap) {
            Image(systemName: FouleeIcon.locationOff)
                .font(FouleeFont.headline)
                .foregroundStyle(FouleeColor.secondaryText)
                .frame(minWidth: 44, minHeight: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.pressable)
        .accessibilityLabel("Météo indisponible")
        .accessibilityHint("Voir pourquoi")
    }

    /// « Météo à 12:00 » for the forecast of the slot's start, « Météo
    /// actuelle » without a slot (#931) and once it has begun.
    private var weatherLabel: LocalizedStringResource {
        guard let start = snapshot.weather.slotStart else { return "Météo actuelle" }
        return "Météo à \(start.clockText)"
    }
}
