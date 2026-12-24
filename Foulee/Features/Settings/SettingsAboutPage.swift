import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// À propos (issue #396): which build this is — what a bug report needs —
/// and where to read the policy, get help, or see the code. A report can
/// carry the device's diagnostics, only if the user chooses (issue #610).
/// Resetting Foulée closes it (#1315).
struct SettingsAboutPage: View {
    @Bindable var preferences: UserPreferences
    let onReset: () -> Void
    private let version = AppVersion.current
    @State private var traces: [URL] = []
    @State private var report: ProblemReport?
    @State private var attachesSummary = true

    var body: some View {
        GlassSection(footer: "Appui long sur la version pour la copier.") {
            row(label: "Version", value: version)
                .contextMenu {
                    Button("Copier la version", systemImage: FouleeIcon.copy) {
                        UIPasteboard.general.string = version
                    }
                }
                // The hidden recorder of the detection tests (#727).
                .onTapGesture(count: 7) { preferences.recordsDetectionTraces.toggle() }
                .sensoryFeedback(.success, trigger: preferences.recordsDetectionTraces)
            Divider()
            row(label: "Auteur", value: "EnO33")
            Divider()
            row(label: "Licence", value: "MIT")
        }
        GlassSection {
            link("Politique de confidentialité", icon: FouleeIcon.privacy, url: AppLinks.privacyPolicy)
            Divider()
            link("Assistance", icon: FouleeIcon.support, url: AppLinks.support)
            Divider()
            link("FAQ Garmin", icon: FouleeIcon.help, url: AppLinks.garminFAQ)
            Divider()
            link("Code source", icon: FouleeIcon.sourceCode, url: AppLinks.sourceCode)
        }
        GlassSection(
            "Signaler un problème",
            footer: "Rien ne part sans toi. Le résumé ne contient ni donnée de santé ni position."
        ) {
            SettingsToggle(
                "Joindre le résumé",
                detail: "Version, appareil et derniers incidents",
                isOn: $attachesSummary
            )
            if let report {
                DisclosureGroup("Voir le résumé") {
                    Text(verbatim: report.summary)
                        .font(FouleeFont.caption.monospaced())
                        .foregroundStyle(FouleeColor.secondaryText)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .font(FouleeFont.body)
            }
            Divider()
            // A public GitHub issue: said on the row, before the browser opens.
            link(
                "Ouvrir un signalement",
                detail: "Issue publique sur GitHub : compte requis, résumé visible de tous",
                icon: FouleeIcon.feedback,
                url: issueURL
            )
            if let report {
                Divider()
                ShareLink(item: report.fullReport, preview: SharePreview("Rapport de diagnostic Foulée")) {
                    label("Partager le rapport complet", icon: FouleeIcon.share, trailing: FouleeIcon.chevron)
                }
                .buttonStyle(.pressable)
                .accessibilityHint("Avec les traces techniques, pour un envoi privé")
            }
        }
        .task {
            report = await DiagnosticsCollector.shared.report()
            traces = DetectionTraceFiles.all()
        }
        if preferences.recordsDetectionTraces || !traces.isEmpty {
            detectionTraces
        }
        SettingsResetSection(preferences: preferences, onReset: onReset)
    }

    /// Seven taps on the version show it (#727). The watch keeps the sensors
    /// of each outing and sends the trace here, to be shared for the tests.
    private var detectionTraces: some View {
        GlassSection(
            "Traces de détection",
            footer: "La montre garde ses capteurs pendant chaque sortie et envoie la trace ici. Sept appuis sur la version pour arrêter."
        ) {
            SettingsToggle(
                "Enregistrer les sorties",
                detail: "Podomètre, mouvement, altitude et GPS de la montre",
                isOn: $preferences.recordsDetectionTraces
            )
            if traces.isEmpty {
                Divider()
                Text("Aucune trace reçue pour l'instant.")
                    .font(FouleeFont.callout)
                    .foregroundStyle(FouleeColor.secondaryText)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            ForEach(traces, id: \.self) { url in
                Divider()
                ShareLink(item: url) {
                    HStack(spacing: 12) {
                        Image(systemName: FouleeIcon.heartRate)
                            .foregroundStyle(FouleeColor.accentMid)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                        Text(verbatim: url.deletingPathExtension().lastPathComponent)
                            .tabularFont(.body)
                            .foregroundStyle(.primary)
                        Spacer(minLength: 0)
                        Image(systemName: FouleeIcon.share)
                            // swiftlint:disable:next system_text_style
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.tertiary)
                            .accessibilityHidden(true)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.pressable)
                .accessibilityHint("Partager la trace")
            }
            if !traces.isEmpty {
                Divider()
                Button("Supprimer les traces", systemImage: FouleeIcon.delete, role: .destructive) {
                    DetectionTraceFiles.deleteAll()
                    traces = []
                }
                .font(FouleeFont.body)
            }
        }
    }

    private var issueURL: URL {
        guard attachesSummary, let report else { return AppLinks.reportIssue }
        return AppLinks.reportIssue(body: report.issueBody)
    }

    private func row(label: LocalizedStringResource, value: String) -> some View {
        HStack {
            Text(label).font(FouleeFont.body)
            Spacer()
            Text(value).tabularFont(.body).foregroundStyle(FouleeColor.secondaryText)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    /// Opens in the browser — `Link` hands the URL to the system, which
    /// shows it outside the app.
    private func link(
        _ title: LocalizedStringResource,
        detail: LocalizedStringResource? = nil,
        icon: String,
        url: URL
    ) -> some View {
        Link(destination: url) {
            label(title, detail: detail, icon: icon, trailing: FouleeIcon.external)
        }
        .buttonStyle(.pressable)
        .accessibilityHint("S'ouvre dans le navigateur")
    }

    private func label(
        _ title: LocalizedStringResource,
        detail: LocalizedStringResource? = nil,
        icon: String,
        trailing: String
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(FouleeColor.accentMid)
                .frame(width: 24)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(FouleeFont.body)
                    .foregroundStyle(.primary)
                if let detail {
                    Text(detail)
                        .font(FouleeFont.footnote)
                        .foregroundStyle(FouleeColor.secondaryText)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            Image(systemName: trailing)
                // swiftlint:disable:next system_text_style
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .contentShape(Rectangle())
    }
}
