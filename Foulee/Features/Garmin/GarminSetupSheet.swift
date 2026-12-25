import FouleeDesignSystem
import SwiftUI

/// "J'ai une montre Garmin" — how to let Garmin Connect write into Santé
/// (issue #185, corrected in #205, reordered in #210). Reachable from the
/// onboarding permissions step and from Réglages, since a user often connects
/// the watch after install.
///
/// The ordering is first-hand, not researched (05/08/2026, owner's iPhone,
/// Garmin Connect FR): the connection is started **in Garmin Connect**, and an
/// app that has never requested HealthKit access is simply absent from Santé →
/// Confidentialité → Apps. Leading with the Santé screen — as #206 did — thus
/// opened on a step that necessarily fails for a first-time user. Santé keeps
/// its place as the verify/repair path. Garmin has renamed that menu at least
/// twice ("3rd Party Apps" → "Connected Apps" → "Connect Apps"), so the labels
/// stay hedged; the path itself no longer is.
struct GarminSetupSheet: View {
    var onClose: () -> Void

    /// Garmin Connect FR, confirmed on device: the entry keeps its English name
    /// "Apple Health" inside the French app. Step 5 is iOS's own permission
    /// sheet, which Garmin triggers — the categories are Apple's wording.
    private let steps: [LocalizedStringResource] = [
        "Ouvre Garmin Connect, onglet « Plus ».",
        "Touche « Paramètres », puis « Applications connectées ».",
        "Touche « Apple Health » — l'entrée garde son nom anglais.",
        "Touche « Se connecter avec Apple Health ».",
        """
        Santé te demande l'autorisation : active les catégories — Pas, Distance, \
        Entraînements, Fréquence cardiaque, Calories, et Eau si tu suis ton hydratation.
        """
    ]

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Wallpaper()
            ScrollView {
                FouleeGlassGroup {
                    VStack(alignment: .leading, spacing: 16) {
                        header
                        stepsCard
                        GarminWatchLinkCard()
                        moreCard
                    }
                    .screenColumn()
                    .padding(.top, 24)
                    .padding(.bottom, 40)
                }
            }
            SheetCloseButton(action: onClose)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: FouleeIcon.watch)
                .scaledSystemFont(size: 34, weight: .semibold)
                .foregroundStyle(FouleeColor.accentMid)
                .accessibilityHidden(true)
            Text("J'ai une montre Garmin")
                .font(FouleeFont.largeTitle)
                .accessibilityAddTraits(.isHeader)
                .betaMarked()
            Text("Donne à Garmin Connect le droit d'écrire dans Santé : Foulée y lit ensuite tes données, sans serveur.")
                .font(FouleeFont.body)
                .foregroundStyle(FouleeColor.secondaryText)
        }
        .padding(.trailing, 48)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var stepsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(steps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 12) {
                    Text("\(index + 1)")
                        .font(FouleeFont.headline)
                        .foregroundStyle(FouleeColor.onAccent)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(FouleeColor.accentGradient))
                        .accessibilityHidden(true)
                    Text(step)
                        .font(FouleeFont.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fouleeGlass()
    }

    /// What helps only when something goes wrong, folded (#1319): the steps
    /// above are all a first connection needs.
    ///
    /// Santé is the verify/repair path. Apple lists an app there as soon as it
    /// has *asked* for access, whatever the answer was — so absence is not a
    /// bug, it is the signal that the Garmin Connect step never ran. That
    /// asymmetry is what misled the owner; it is spelled out rather than
    /// implied. The two caveats are Garmin behaviours Foulée can't fix, and
    /// knowing them avoids reading them as app bugs.
    private var moreCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            fold("Vérifier ou réparer, côté Santé", icon: FouleeIcon.heart) {
                detail("""
                    Santé → Résumé → ta photo en haut à droite → sous « Confidentialité », « Apps » → \
                    « Connect ». L'entrée est classée à la lettre C, pas à G. Tu y coches ou décoches \
                    les catégories quand tu veux.
                    """)
                detail("""
                    Pas dans la liste : la connexion n'a jamais été faite, commence par Garmin Connect. \
                    Dans la liste : tout se règle là, même si tu avais répondu « Ne pas autoriser ».
                    """)
            }
            Divider()
            fold("Deux semaines d'historique", icon: FouleeIcon.history) {
                detail("""
                    À l'activation, Santé importe tes données Garmin des deux semaines précédentes. \
                    Plus ancien que ça, ton historique ne remonte pas.
                    """)
            }
            Divider()
            fold("Garmin Connect doit être ouverte", icon: FouleeIcon.sync) {
                detail("""
                    Le transfert vers Santé n'a lieu que quand l'app est au premier plan. Compte environ \
                    5 minutes avant de voir tes données dans Foulée. Journée en retard ? Ouvre Garmin \
                    Connect et laisse-la ouverte un moment.
                    """)
            }
            Divider()
            fold("Les menus ont un autre nom ?", icon: FouleeIcon.help) {
                detail("""
                    Les libellés de Garmin Connect changent d'une version à l'autre — « Applications \
                    connectées » s'est déjà appelé « Applications tierces ». Le chemin, lui, ne bouge pas : \
                    les paramètres, puis les applications connectées.
                    """)
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .fouleeGlass()
    }

    private func fold(
        _ title: LocalizedStringResource,
        icon: String,
        @ViewBuilder content: () -> some View
    ) -> some View {
        let folded = content()
        return DisclosureGroup {
            VStack(alignment: .leading, spacing: 8) { folded }
                .padding(.top, 8)
                .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Label {
                Text(title).font(FouleeFont.headline).foregroundStyle(.primary)
            } icon: {
                Image(systemName: icon)
                    .scaledSystemFont(size: 18, weight: .semibold)
                    .foregroundStyle(FouleeColor.accentMid)
            }
        }
        .tint(FouleeColor.secondaryText)
    }

    private func detail(_ text: LocalizedStringResource) -> some View {
        Text(text)
            .font(FouleeFont.footnote)
            .foregroundStyle(FouleeColor.secondaryText)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// Row that opens the guide from the onboarding permissions step. Réglages
/// opens the same sheet from its own `SettingsRow`.
struct GarminSetupLink: View {
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: FouleeIcon.watch)
                    .scaledSystemFont(size: 18, weight: .semibold)
                    .foregroundStyle(FouleeColor.accentMid)
                VStack(alignment: .leading, spacing: 2) {
                    Text("J'ai une montre Garmin")
                        .font(FouleeFont.headline)
                        .foregroundStyle(.primary)
                        .betaMarked()
                    Text("Activer la synchro vers Santé")
                        .font(FouleeFont.footnote)
                        .foregroundStyle(FouleeColor.secondaryText)
                }
                Spacer(minLength: 0)
                Image(systemName: FouleeIcon.chevron)
                    // swiftlint:disable:next system_text_style
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            // Without this the hit area is the glyphs only, not the row.
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
    }
}

#Preview("Light") { GarminSetupSheet(onClose: {}).preferredColorScheme(.light) }
#Preview("Dark") { GarminSetupSheet(onClose: {}).preferredColorScheme(.dark) }
