import Dependencies
import FouleeDesignSystem
import SwiftUI

/// The six icons to choose from (#1663), the one in use ringed and ticked.
/// A tap asks iOS for the change, which confirms it with its own alert.
struct AppIconPicker: View {
    @Dependency(\.appIcon) private var appIcon
    @State private var chosen = AppIconTheme.encre

    private static let side: CGFloat = 64
    /// The Home Screen's corner, for an icon this size.
    private static let corner: CGFloat = 14.5

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 12)], spacing: 16) {
            ForEach(AppIconTheme.allCases) { theme in
                Button {
                    choose(theme)
                } label: {
                    tile(theme)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(theme.label)
                .accessibilityAddTraits(theme == chosen ? .isSelected : [])
            }
        }
        .task { chosen = appIcon.current() }
    }

    private func tile(_ theme: AppIconTheme) -> some View {
        let shape = RoundedRectangle(cornerRadius: Self.corner, style: .continuous)
        return VStack(spacing: 6) {
            Image(decorative: theme.previewImage)
                .resizable()
                .frame(width: Self.side, height: Self.side)
                .clipShape(shape)
                .overlay { shape.strokeBorder(FouleeColor.hairline, lineWidth: 1) }
                .padding(4)
                .overlay {
                    if theme == chosen {
                        RoundedRectangle(cornerRadius: Self.corner + 4, style: .continuous)
                            .strokeBorder(FouleeColor.accentText, lineWidth: 2)
                    }
                }
                .overlay(alignment: .bottomTrailing) {
                    if theme == chosen {
                        Image(systemName: FouleeIcon.check)
                            .scaledSystemFont(size: 11, weight: .bold)
                            .foregroundStyle(FouleeColor.onSignal)
                            .padding(5)
                            .background(FouleeColor.accentText, in: Circle())
                    }
                }
            Text(theme.label)
                .font(FouleeFont.footnote)
                .foregroundStyle(theme == chosen ? FouleeColor.ink : FouleeColor.secondaryText)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    private func choose(_ theme: AppIconTheme) {
        guard theme != chosen else { return }
        Task {
            if await appIcon.choose(theme) { chosen = theme }
        }
    }
}
