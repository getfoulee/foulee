import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// One-stop visual gallery of the design system — pure SwiftUI previews,
/// not wired into the running app. Open this file in Xcode and tab through
/// `Light` / `Dark` previews to review any styling change.
///
/// Only referenced from `#Preview` (which Periphery can't see into), so the
/// whole file is retained via `retain_files` in `.periphery.yml` — that also
/// keeps the design-system pieces it showcases, like `SecondaryButton`.
struct DesignSystemGallery: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                brand
                colors
                greys
                radii
                typography
                ring
                goalTracks
                stats
                buttons
                roundActions
                cards
                rows
                sheetChrome
                panoramas
                figures
                notices
            }
            .padding(20)
        }
        .background(Wallpaper())
    }

    private var brand: some View {
        section("Symbole") {
            HStack(spacing: 20) {
                BrandSignature()
                BrandMark(ground: .ink)
                    .frame(height: 32)
                    .padding(12)
                    .background(FouleeColor.inkSurface, in: .rect(cornerRadius: FouleeRadius.chip))
            }
        }
    }

    private var colors: some View {
        section("Couleurs") {
            HStack(spacing: 12) {
                swatch("Encre", FouleeColor.inkSurface)
                swatch("Piste", FouleeColor.action)
                swatch("Lilas", FouleeColor.accentMid)
                swatch("Soleil", FouleeColor.pausing)
                swatch("Fond", FouleeColor.controlFill)
            }
            HStack(spacing: 12) {
                swatch("Success", FouleeColor.success)
                swatch("Warning", FouleeColor.warning)
                swatch("Danger", FouleeColor.danger)
            }
            RoundedRectangle(cornerRadius: FouleeRadius.inner, style: .continuous)
                .fill(FouleeColor.accentGradient)
                .frame(height: 56)
        }
    }

    private var typography: some View {
        section("Typographie") {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: "Large title").font(FouleeFont.largeTitle)
                Text(verbatim: "Title 2").font(FouleeFont.title2)
                Text(verbatim: "Headline").font(FouleeFont.headline)
                Text(verbatim: "Body — bouge un peu, chaque jour.").font(FouleeFont.body)
                Text(verbatim: "Footnote").font(FouleeFont.footnote).foregroundStyle(FouleeColor.secondaryText)
                Text(verbatim: "1 712").font(FouleeFont.numeric(size: 32))
            }
        }
    }

    private var ring: some View {
        section("Anneau de progression") {
            HStack(spacing: 20) {
                ProgressRing(progress: 0.42) {
                    VStack(spacing: 2) {
                        Image(systemName: FouleeIcon.mixedCardio)
                            // swiftlint:disable:next system_text_style
                            .font(.title2)
                            .foregroundStyle(FouleeColor.accentMid)
                        Text(verbatim: "1 342").font(FouleeFont.numeric(size: 20))
                        Text("pas").font(FouleeFont.caption).foregroundStyle(FouleeColor.secondaryText)
                    }
                }
                .frame(width: 132, height: 132)

                ProgressRing(progress: 1) {
                    Image(systemName: FouleeIcon.check)
                        .font(.system(size: 36, weight: .bold))
                        .foregroundStyle(FouleeColor.accentMid)
                }
                .frame(width: 132, height: 132)
            }
        }
    }

    /// The guide's figures, then nothing yet, a goal met and a figure unknown.
    private var goalTracks: some View {
        section("Objectif du jour") {
            GoalTrackCard(minutes: .minutes(18, goal: 30), steps: .steps(8_250, goal: 8_000)) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "Encore 12 min")
                        .font(FouleeFont.largeTitle)
                        .foregroundStyle(FouleeColor.ink)
                    Text(verbatim: "pour atteindre ton objectif")
                        .font(FouleeFont.body)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
            }
            GoalTrackCard(minutes: .minutes(0, goal: 30), steps: .steps(nil, goal: 8_000)) {}
            GoalTrackCard(minutes: .minutes(30, goal: 30), steps: .steps(8_000, goal: 0)) {}
        }
    }

    private var stats: some View {
        section("Stat blocks") {
            LazyVGrid(columns: [.init(.flexible()), .init(.flexible())], spacing: 18) {
                MetricTile(.steps, value: "4 218", unit: "/ 6 000")
                MetricTile(.minutes, value: "24", unit: "/ 20")
                MetricTile(.distance, value: "1,8 km", shape: .compact, size: .medium)
                MetricTile(.calories, value: "142", unit: "kcal", size: .small)
                // No figure yet: a dash, never a zero, and « indisponible » to VoiceOver.
                MetricTile(.distance, value: "—", spokenValue: String(localized: "indisponible"))
            }
            .padding(18)
            .fouleeGlass()
        }
    }

    private var buttons: some View {
        section("Boutons") {
            VStack(spacing: 12) {
                PrimaryButton(title: SessionActivity.running.startTitle, systemIcon: FouleeIcon.play) {}
                SecondaryButton(title: "Voir le détail", systemIcon: FouleeIcon.sparkle) {}
                PrimaryButton(title: "Continuer") {}
                    .disabled(true)
                PrimaryButton(title: "Démarrage sur ta montre…", isLoading: true) {}
                // A long title wraps at the accessibility sizes, never shrinks.
                PrimaryButton(title: "Autoriser et terminer", systemIcon: FouleeIcon.play) {}
                    .dynamicTypeSize(.accessibility3)
            }
        }
    }

    private var roundActions: some View {
        section("Actions rondes") {
            HStack(alignment: .top, spacing: 28) {
                RoundActionButton(label: "Démarrer", systemImage: FouleeIcon.play, role: .start, size: .large, showsCaption: true) {}
                RoundActionButton(label: "Pause", systemImage: FouleeIcon.pause, role: .pause, size: .large, showsCaption: true) {}
                RoundActionButton(label: "Arrêter", systemImage: FouleeIcon.stop, role: .stop, size: .large, showsCaption: true) {}
            }
            HStack(spacing: 20) {
                RoundActionButton(label: "Démarrer", systemImage: FouleeIcon.play, role: .start) {}
                RoundActionButton(label: "Rappels", systemImage: FouleeIcon.bellOutline, size: .regular) {}
                RoundActionButton(label: "Fermer", systemImage: FouleeIcon.close) {}
                RoundActionButton(label: "Fermer", systemImage: FouleeIcon.close) {}
                    .disabled(true)
            }
        }
    }

    private var cards: some View {
        section("Cartes") {
            GlassSection("Cette semaine") {
                Text(verbatim: "Le contenu de la carte en verre.").font(FouleeFont.body)
            }
        }
    }

    private var rows: some View {
        section("Lignes") {
            VStack(spacing: 10) {
                ChoiceRow(title: Text(SessionActivity.running.label), systemIcon: SessionActivity.running.icon, isSelected: true) {}
                ChoiceRow(
                    title: Text(verbatim: "Une ligne au titre assez long pour passer à la ligne"),
                    subtitle: Text(verbatim: "Et un sous-titre, lui aussi un peu long"),
                    systemIcon: SessionActivity.walking.icon,
                    isSelected: false
                ) {}
                SettingsRow(icon: FouleeIcon.bellOutline, tint: FouleeColor.accentEnd, title: "Rappels", summary: "12:30, 18:00")
            }
        }
    }

    private var sheetChrome: some View {
        section("Feuilles") {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top) {
                    SheetHeader(eyebrow: "Foulée", title: "Ton bilan")
                    SheetCloseButton {}
                }
                GlassSection("Cette semaine", footer: .verbatim("Une note sous le contenu.")) {
                    Text(verbatim: "Le contenu de la section.").font(FouleeFont.body)
                }
                EmptyState(
                    systemImage: ActivityGlyph.walk,
                    title: Text(verbatim: "Rien cette semaine"),
                    message: Text(verbatim: "Une séance, même courte, et l'écran prend vie.")
                ) {
                    SecondaryButton(title: "Ouvrir Santé") {}
                }
            }
        }
    }

    private var panoramas: some View {
        section("Panoramas") {
            VStack(spacing: 12) {
                SportPanorama(.walking) {
                    Text(SportID.walking.descriptor.label).font(FouleeFont.title2.weight(.bold))
                }
                // A missing illustration: the sport's tint and glyph.
                SportPanorama(sport: .cycling, photo: nil, overlay: Text(SportID.cycling.descriptor.label)
                    .font(FouleeFont.title2.weight(.bold)))
                SportPanorama(.running)
            }
        }
    }

    fileprivate func section<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .sectionEyebrow()
            content()
        }
    }

    fileprivate func swatch(_ name: String, _ color: Color) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: FouleeRadius.chip, style: .continuous)
                .fill(color)
                .frame(height: 56)
            Text(name).font(FouleeFont.caption)
        }
    }

}

/// The tokens and the components the gallery shows beside the first ones:
/// the greys, the radii, figures in a row and the notices.
private extension DesignSystemGallery {
    /// The five greys, each over the screen's background and named by its role.
    var greys: some View {
        section("Gris") {
            HStack(spacing: 12) {
                swatch("faint", FouleeColor.faint)
                swatch("subtleFill", FouleeColor.subtleFill)
                swatch("track", FouleeColor.track)
                swatch("hairline", FouleeColor.hairline)
                swatch("muted", FouleeColor.muted)
            }
        }
    }

    /// The five radii, from a screen's opening card down to a row's icon.
    var radii: some View {
        section("Rayons") {
            HStack(alignment: .bottom, spacing: 12) {
                radius("hero", FouleeRadius.hero)
                radius("card", FouleeRadius.card)
                radius("inner", FouleeRadius.inner)
                radius("chip", FouleeRadius.chip)
                radius("icon", FouleeRadius.icon)
            }
        }
    }

    /// Figures over their captions: on the leading edge in equal columns,
    /// then centred between rules.
    var figures: some View {
        section("Chiffres en rangée") {
            FigureColumns {
                FigureColumn(value: "38,6 km", caption: Text(verbatim: "À pied"))
                FigureColumn(value: "4 h 12", caption: Text(verbatim: "Actif"))
                FigureColumn(value: "5", caption: Text(verbatim: "Séances"))
            }
            FigureRow {
                FigureRowCell(value: "8 240 pas", label: "Total")
                FigureRowCell(value: "1 177 pas", label: "Moyenne / jour")
                FigureRowCell(value: "2 310 pas", label: "Meilleur jour")
            }
            .padding(18)
            .fouleeGlass()
        }
    }

    /// Something missing with the button that fixes it, then a call that
    /// failed.
    var notices: some View {
        section("Avertissements") {
            DegradedBanner(state: .locationDenied)
            DegradedBanner(state: .noData)
            FailureNoticeView(notice: FailureNotice(.save, cause: .denied, detail: "Authorization is not determined"))
        }
    }

    func radius(_ name: String, _ value: CGFloat) -> some View {
        VStack(spacing: 6) {
            RoundedRectangle(cornerRadius: value, style: .continuous)
                .fill(FouleeColor.controlFill)
                .frame(height: 64)
            Text(verbatim: "\(name) \(Int(value))").font(FouleeFont.caption)
        }
    }
}

#Preview("Light") {
    DesignSystemGallery()
        .preferredColorScheme(.light)
}

#Preview("Dark") {
    DesignSystemGallery()
        .preferredColorScheme(.dark)
}
