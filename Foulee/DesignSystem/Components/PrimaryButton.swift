import FouleeDesignSystem
import SwiftUI

/// Pill-shaped CTA with the button gradient — "Démarrer ta sortie",
/// "Continuer", "Terminer l'installation".
struct PrimaryButton: View {
    var title: LocalizedStringResource
    var systemIcon: String?
    var action: () -> Void

    /// Dimmed when disabled (#1314): the gradient alone looked tappable.
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemIcon {
                    Image(systemName: systemIcon)
                }
                Text(title)
            }
            .font(FouleeFont.headline)
            .foregroundStyle(FouleeColor.onAction)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(FouleeColor.buttonGradient, in: Capsule())
            .shadow(color: FouleeColor.action.opacity(isEnabled ? 0.35 : 0), radius: 12, x: 0, y: 8)
            .opacity(isEnabled ? 1 : 0.4)
        }
        .buttonStyle(.pressable)
    }
}

/// Subtle gray pill for secondary actions next to the primary CTA. Part of the
/// button pair shown in `DesignSystemGallery`; kept as the design-system
/// counterpart to `PrimaryButton`.
struct SecondaryButton: View {
    var title: LocalizedStringResource
    var systemIcon: String?
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let systemIcon {
                    Image(systemName: systemIcon)
                }
                Text(title)
            }
            .font(FouleeFont.headline)
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(FouleeColor.subtleFill, in: Capsule())
        }
        .buttonStyle(.pressable)
    }
}

/// Tap-feedback scaling — used by every Foulée button.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}
