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
            ActionPillLabel(title: title, systemIcon: systemIcon, style: .primary, isLoading: isLoading)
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
            ActionPillLabel(title: title, systemIcon: systemIcon, style: .secondary, isLoading: isLoading)
        }
        .buttonStyle(.pressable)
        .actionLoading(isLoading)
    }
}

/// What a pill shows: its symbol or a spinner, then its title, centred on as
/// many lines as the text size needs, never under 56 pt high.
///
/// Also the label of a control that is not a plain `Button` (#1466): the
/// `ShareLink` of « Partager », the `PhotosPicker` of a shared picture, with
/// `.pressable` on the control. `.compact` is the small pill inside a row
/// (« Autoriser »), 36 pt drawn and 44 pt to the touch, as wide as its title.
struct ActionPillLabel: View {
    enum Style {
        case primary
        case secondary
    }

    enum Size {
        case regular
        case compact
    }

    var title: LocalizedStringResource
    var systemIcon: String?
    var style: Style
    var size: Size = .regular
    var isLoading = false

    @Environment(\.isEnabled) private var isEnabled

    // Dimmed when unavailable (#1314), but not while it loads: the spinner
    // already says to wait.
    var body: some View {
        switch size {
        case .regular:
            content
                .font(FouleeFont.headline)
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity, minHeight: 56)
                .pill(fill)
                .opacity(isEnabled || isLoading ? 1 : 0.4)
        case .compact:
            content
                .font(FouleeFont.callout.weight(.semibold))
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .frame(minHeight: 36)
                .pill(fill)
                .opacity(isEnabled || isLoading ? 1 : 0.4)
                .touchTarget(drawn: 36)
        }
    }

    private var foreground: Color {
        switch style {
        case .primary: FouleeColor.onAction
        case .secondary: FouleeColor.ink
        }
    }

    private var fill: AnyShapeStyle {
        switch style {
        case .primary: AnyShapeStyle(FouleeColor.buttonGradient)
        case .secondary: AnyShapeStyle(FouleeColor.controlFill)
        }
    }

    private var content: some View {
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
        .foregroundStyle(foreground)
    }
}

private extension View {
    /// The capsule behind a pill, which is also what takes the touch.
    func pill(_ fill: AnyShapeStyle) -> some View {
        background(fill, in: Capsule())
            .contentShape(Capsule())
    }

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
