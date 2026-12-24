import FouleeDesignSystem
import SwiftUI

/// The round button of a sheet's top corner (issues #392, #410): the « × »
/// every sheet closes with, and the actions that sit beside it. The quiet
/// round action of the redesign (#1410), opaque so it reads over a map as
/// well as over the sheet.
struct SheetRoundButton: View {
    var systemImage: String
    var accessibilityLabel: LocalizedStringResource
    var action: () -> Void

    var body: some View {
        RoundActionButton(label: accessibilityLabel, systemImage: systemImage, action: action)
    }
}

/// The round « × », inset from the sheet's corner.
struct SheetCloseButton: View {
    var accessibilityLabel: LocalizedStringResource = "Fermer"
    var action: () -> Void

    var body: some View {
        SheetRoundButton(systemImage: FouleeIcon.close, accessibilityLabel: accessibilityLabel, action: action)
            .padding(20)
    }
}

/// Small caps eyebrow over a large title — the opening line of a sheet
/// (« FOULÉE / Ton bilan », « HYDRATATION / Aujourd'hui »…), or the title
/// alone when it says enough (« Quel sport ? »).
struct SheetHeader: View {
    var eyebrow: LocalizedStringResource?
    var title: LocalizedStringResource

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            if let eyebrow {
                Text(eyebrow)
                    .sectionEyebrow(isHeader: false)
            }
            Text(title)
                .font(FouleeFont.largeTitle)
                .accessibilityAddTraits(.isHeader)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A titled glass card: the one way a sheet groups related content. The title
/// sits inside the card, an optional footnote under its content.
struct GlassSection<Content: View>: View {
    var title: LocalizedStringResource?
    var footer: LocalizedStringResource?
    let content: Content

    init(_ title: LocalizedStringResource? = nil, footer: LocalizedStringResource? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.footer = footer
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let title {
                Text(title)
                    .font(FouleeFont.headline)
                    .accessibilityAddTraits(.isHeader)
            }
            content
            if let footer {
                Text(footer)
                    .font(FouleeFont.footnote)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .fouleeGlass()
    }
}
