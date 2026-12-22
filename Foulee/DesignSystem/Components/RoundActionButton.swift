import FouleeDesignSystem
import SwiftUI

/// A round action (#1410): start a sport from its row, pause, stop, close a
/// sheet. One drawing for each role so the pause looks the same wherever it
/// is offered.
///
/// VoiceOver reads its label once, with the caption under the circle when it
/// shows one (« Pause », « Arrêt »). The touch area is never under 44 × 44 pt.
struct RoundActionButton: View {
    enum Role {
        /// Piste under Encre: start.
        case start
        /// Soleil under Encre: pause.
        case pause
        /// Encre under a Piste glyph: stop.
        case stop
        /// The text's colour under the background's: start a sport other
        /// than the current one, beside the one `start` button (#1414).
        case ink
        /// The quiet fill under `ink`: close, a reminder, share.
        case quiet

        var fill: Color {
            switch self {
            case .start: FouleeColor.action
            case .pause: FouleeColor.pausing
            case .stop: FouleeColor.inkSurface
            case .ink: FouleeColor.ink
            case .quiet: FouleeColor.controlFill
            }
        }

        var glyph: Color {
            switch self {
            case .start, .pause: FouleeColor.onAction
            case .stop: FouleeColor.action
            case .ink: FouleeColor.background
            case .quiet: FouleeColor.ink
            }
        }
    }

    enum Size {
        /// A sheet's corner, a row's trailing action.
        case compact
        /// Beside a pill: the reminder next to « Démarrer ».
        case regular
        /// A session's controls.
        case large

        var side: CGFloat {
            switch self {
            case .compact: 44
            case .regular: 58
            case .large: 72
            }
        }
    }

    var label: LocalizedStringResource
    var systemImage: String
    var role: Role = .quiet
    var size: Size = .compact
    /// Writes `label` under the circle.
    var showsCaption = false
    var action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            VStack(spacing: 8) {
                circle
                if showsCaption {
                    Text(label)
                        .font(FouleeFont.headline)
                        .foregroundStyle(FouleeColor.ink)
                        .multilineTextAlignment(.center)
                        // As wide as the word, never cut into syllables
                        // by the circle's width.
                        .fixedSize()
                }
            }
            .opacity(isEnabled ? 1 : 0.4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.pressable)
        // The button stays the one element: wrapping it in a new one left
        // the glyph inside as a second button, read by its symbol's name.
        .accessibilityLabel(Text(label))
    }

    private var circle: some View {
        RoundActionCircle(systemImage: systemImage, role: role, size: size)
    }
}

/// A round action's circle alone, for a control that is not a plain button:
/// the reminders' menu beside « Démarrer » (#1413). `glyph` overrides the
/// role's colour when the symbol carries a state.
struct RoundActionCircle: View {
    var systemImage: String
    var role = RoundActionButton.Role.quiet
    var size = RoundActionButton.Size.compact
    var glyph: AnyShapeStyle?

    var body: some View {
        Image(systemName: systemImage)
            .font(.system(size: size.side * 0.36, weight: .bold))
            .foregroundStyle(glyph ?? AnyShapeStyle(role.glyph))
            .frame(width: size.side, height: size.side)
            .background(role.fill, in: Circle())
            .overlay {
                // Encre on the night needs an edge to stand out from it.
                if role == .stop {
                    Circle().strokeBorder(FouleeColor.hairline, lineWidth: 1)
                }
            }
            .touchTarget(drawn: size.side)
    }
}
