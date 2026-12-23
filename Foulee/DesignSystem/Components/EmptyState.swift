import FouleeDesignSystem
import SwiftUI

/// Nothing to show yet, in the app's own type and colours (#1465): a glyph,
/// a title, what to expect, and what to do when there is something.
/// `ContentUnavailableView` imposed the system font and layout just when a
/// screen had the least to show.
struct EmptyState<Actions: View>: View {
    let systemImage: String
    let title: Text
    var message: Text?
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(FouleeFont.largeTitle)
                .foregroundStyle(FouleeColor.secondaryText)
                .padding(.bottom, 4)
                .accessibilityHidden(true)
            title
                .font(FouleeFont.title3)
                .foregroundStyle(FouleeColor.ink)
                .accessibilityAddTraits(.isHeader)
            if let message {
                message
                    .font(FouleeFont.callout)
                    .foregroundStyle(FouleeColor.secondaryText)
            }
            if Actions.self != EmptyView.self {
                VStack(spacing: 10) { actions }
                    .padding(.top, 6)
            }
        }
        .multilineTextAlignment(.center)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 24)
        .padding(.horizontal, 16)
    }
}

extension EmptyState where Actions == EmptyView {
    init(systemImage: String, title: Text, message: Text? = nil) {
        self.init(systemImage: systemImage, title: title, message: message) { EmptyView() }
    }
}
