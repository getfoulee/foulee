import FouleeDomain
import Foundation

/// What the live screen reads under the duration (#1418, maquettes « Course »
/// and « Vélo »): two figures the sport puts first, and the quieter ones it
/// also measures.
///
/// The sport's descriptor decides (#1230): the pace and the kilometres on
/// foot, the speed and the kilometres on a bike, the climb and the kilometres
/// on a hike, the estimated calories alone in a gym, which has no kilometres.
/// Without a pace yet it says why (#1311): « Calcul… » the first minute,
/// « GPS faible » when the fixes stop; never a figure it does not have.
nonisolated struct LiveFigures: Equatable {
    typealias Figure = LiveFigure

    /// One or two, the first the sport's lead.
    let main: [Figure]
    /// Steps, calories, climb and descent, where the sport has them and the
    /// main figures do not already say them.
    let secondary: [Figure]

    /// - Parameters:
    ///   - recentPace: over the last few hundred metres; `nil` before.
    ///   - lastFixElapsed: the outing's elapsed time at its latest GPS fix.
    init(session: SessionRecord, recentPace: TimeInterval?, lastFixElapsed: TimeInterval?) {
        let descriptor = session.activity.sport.descriptor
        let gap = LivePaceGap(elapsed: session.elapsed, sport: descriptor, lastFixElapsed: lastFixElapsed)
        let lead = Self.lead(descriptor.liveBlockLead, session: session, recentPace: recentPace, gap: gap)
        main = descriptor.measuresDistance ? [lead, Self.distance(session)] : [lead]
        secondary = Self.secondary(session: session, descriptor: descriptor, shown: Set(main.map(\.kind)))
    }

    private static func distance(_ session: SessionRecord) -> Figure {
        Figure(
            kind: .distance,
            value: session.distanceKm.kmValue(),
            caption: String(localized: "Distance · km"),
            spoken: MetricID.distance.spokenText(session.distanceKm)
        )
    }

    private static func lead(_ lead: LiveBlockLead, session: SessionRecord, recentPace: TimeInterval?, gap: LivePaceGap) -> Figure {
        switch lead {
        case .climb:
            let climb = Int(session.elevationGainMeters)
            return Figure(
                kind: .climb,
                value: "\(climb)",
                caption: String(localized: "Montée · m"),
                spoken: String(localized: "\(climb) mètres de montée")
            )
        case .calories:
            return calories(session, caption: String(localized: "kcal estimées"))
        case .speed:
            let caption = String(localized: "Vitesse · km/h")
            guard let recentPace else {
                return missing(.speed, caption: caption, gap: gap, computing: String(localized: "Vitesse en cours de calcul"),
                               unknown: String(localized: "Vitesse inconnue"))
            }
            return Figure(
                kind: .speed,
                value: "\(Int((3_600 / recentPace).rounded()))",
                caption: caption,
                spoken: spokenSpeedText(secondsPerKm: recentPace)
            )
        case .pace:
            let caption = String(localized: "Allure · min/km")
            guard let recentPace, let pace = recentPace.paceText(overKm: 1) else {
                return missing(.pace, caption: caption, gap: gap, computing: String(localized: "Allure en cours de calcul"),
                               unknown: String(localized: "Allure inconnue"))
            }
            return Figure(
                kind: .pace,
                value: pace.replacingOccurrences(of: "/km", with: ""),
                caption: caption,
                spoken: spokenPaceText(secondsPerKm: recentPace)
            )
        }
    }

    /// The pace or the speed not known yet, and why.
    private static func missing(_ kind: Figure.Kind, caption: String, gap: LivePaceGap, computing: String, unknown: String) -> Figure {
        switch gap {
        case .computing:
            Figure(kind: kind, value: String(localized: "Calcul…"), caption: caption, spoken: computing, isPlaceholder: true)
        case .weakGPS:
            Figure(kind: kind, value: String(localized: "GPS faible"), caption: caption,
                   spoken: String(localized: "Signal GPS faible"), isPlaceholder: true)
        case .unknown:
            Figure(kind: kind, value: "—", caption: caption, spoken: unknown)
        }
    }

    private static func calories(_ session: SessionRecord, caption: String) -> Figure {
        let kcal = session.estimatedCalories
        return Figure(kind: .calories, value: "\(kcal)", caption: caption, spoken: MetricID.calories.spokenText(Double(kcal)))
    }

    /// Steps on foot, the calories, and the climb and descent where the sport
    /// has them.
    private static func secondary(session: SessionRecord, descriptor: SportDescriptor, shown: Set<Figure.Kind>) -> [Figure] {
        var figures: [Figure] = []
        if descriptor.liveLead == .steps || descriptor.liveLead == .climb {
            figures.append(Figure(
                kind: .steps,
                value: session.steps.groupedText(),
                caption: String(localized: "pas"),
                spoken: MetricID.steps.spokenText(Double(session.steps))
            ))
        }
        figures.append(calories(session, caption: "kcal"))
        if descriptor.showsElevation {
            let (up, down) = (Int(session.elevationGainMeters), Int(session.elevationLossMeters))
            figures.append(Figure(
                kind: .climb,
                value: "↑ \(up) m",
                caption: String(localized: "montée"),
                spoken: String(localized: "\(up) mètres de montée")
            ))
            figures.append(Figure(
                kind: .descent,
                value: "↓ \(down) m",
                caption: String(localized: "descente"),
                spoken: String(localized: "\(down) mètres de descente")
            ))
        }
        return figures.filter { !shown.contains($0.kind) }
    }
}

/// One figure of the live screen: its value, its caption and what VoiceOver says.
nonisolated struct LiveFigure: Equatable {
    enum Kind: Equatable {
        case pace, speed, climb, descent, distance, calories, steps
    }

    let kind: Kind
    let value: String
    let caption: String
    let spoken: String
    /// « Calcul… » or « GPS faible » in place of the figure.
    var isPlaceholder = false
}
