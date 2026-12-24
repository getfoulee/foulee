import FouleeDesignSystem
import FouleeDomain
import SwiftUI

extension View {
    /// The « Nouveautés » of a notable version (issue #621), over the home at
    /// its first appearance after the update. `isAllowed` is false until the
    /// home has loaded and while a session covers it: a shortcut that opened
    /// one at launch leaves the screen for later. Never over another sheet:
    /// the router opens it only on a bare home.
    func whatsNewPresentation(isAllowed: Bool, router: HomeRouter) -> some View {
        onChange(of: isAllowed, initial: true) { _, allowed in
            guard allowed, router.isHomeFrontmost, let release = WhatsNewStore.shared.pending() else { return }
            router.open(.whatsNew(release))
        }
    }
}

/// What changed in this version: one row per change, closed by the round
/// « × » like every sheet that edits nothing (#1319).
struct WhatsNewSheet: View {
    let release: WhatsNewRelease
    var onClose: () -> Void

    /// The language the screens are shown in, so the rows read like them.
    private let language = Locale.app.language.languageCode?.identifier ?? "fr"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                SheetHeader(eyebrow: "Version \(release.version)", title: "Nouveautés")
                    .padding(.trailing, 48)
                ForEach(release.items, id: \.icon) { item in
                    row(item)
                }
            }
            .screenColumn(gutter: 24)
            .padding(.top, 32)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .overlay(alignment: .topTrailing) { SheetCloseButton(action: onClose) }
    }

    private func row(_ item: WhatsNewItem) -> some View {
        HStack(alignment: .top, spacing: 16) {
            Image(systemName: item.icon)
                .scaledSystemFont(size: 26, weight: .semibold)
                .foregroundStyle(FouleeColor.accentGradient)
                .frame(width: 40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: item.title(in: language))
                    .font(FouleeFont.headline)
                Text(verbatim: item.text(in: language))
                    .font(FouleeFont.callout)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    WhatsNewSheet(release: WhatsNewStore.bundled().first ?? WhatsNewRelease(version: "1.59", items: [])) {}
        .background(SheetBackground())
}
