import FouleeDesignSystem
import SwiftUI

/// The main action of a screen, in a Piste pill under Encre (#1410): «
/// Démarrer · Course », « Continuer », « Terminer l'installation ».
///
/// Its states: pressed (it sinks and darkens, `PressableButtonStyle`),
/// unavailable (dimmed, and VoiceOver says so), loading (a spinner in place of
/// its symbol, unavailable, « En cours » to VoiceOver). Its title wraps at the
/// largest text sizes instead of shrinking.
struct PrimaryButton: View {
    var title: LocalizedStringResource
    var systemIcon: String?
    var isLoading = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ActionPillLabel(
                title: title,
                systemIcon: systemIcon,
                isLoading: isLoading,
                foreground: FouleeColor.onAction,
                fill: AnyShapeStyle(FouleeColor.buttonGradient)
            )
        }
        .buttonStyle(.pressable)
        .actionLoading(isLoading)
    }
}

/// The action beside the main one, in the quiet fill of the round controls:
/// « Annuler », « Voir le détail ». Same states as `PrimaryButton`.
struct SecondaryButton: View {
    var title: LocalizedStringResource
    var systemIcon: String?
    var isLoading = false
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            ActionPillLabel(
                title: title,
                systemIcon: systemIcon,
                isLoading: isLoading,
                foreground: FouleeColor.ink,
                fill: AnyShapeStyle(FouleeColor.controlFill)
            )
        }
        .buttonStyle(.pressable)
        .actionLoading(isLoading)
    }
}

/// What a pill shows: its symbol or a spinner, then its title, centred on as
/// many lines as the text size needs, never under 56 pt high.
private struct ActionPillLabel: View {
    var title: LocalizedStringResource
    var systemIcon: String?
    var isLoading: Bool
    var foreground: Color
    var fill: AnyShapeStyle

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        HStack(spacing: 10) {
            if isLoading {
                ProgressView()
                    .tint(foreground)
            } else if let systemIcon {
                Image(systemName: systemIcon)
                    .accessibilityHidden(true)
            }
            Text(title)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(FouleeFont.headline)
        .foregroundStyle(foreground)
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, minHeight: 56)
        .background(fill, in: Capsule())
        .contentShape(Capsule())
        // Dimmed when unavailable (#1314), but not while it loads: the
        // spinner already says to wait.
        .opacity(isEnabled || isLoading ? 1 : 0.4)
    }
}

private extension View {
    /// A loading action cannot be pressed again, and VoiceOver hears why.
    func actionLoading(_ isLoading: Bool) -> some View {
        disabled(isLoading)
            .accessibilityValue(isLoading ? Text("En cours") : Text(verbatim: ""))
    }
}

/// The feedback of every Foulée button: it sinks a little and darkens while
/// pressed, without moving what is around it.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .brightness(configuration.isPressed ? -0.06 : 0)
            .motionAnimation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

extension ButtonStyle where Self == PressableButtonStyle {
    static var pressable: PressableButtonStyle { PressableButtonStyle() }
}
