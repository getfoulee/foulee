import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// Home hydration card (issues #329, #353, #355, #1209): the day's water and
/// the one-tap « J'ai bu » on one line — one tap = one glass, a long press
/// for another amount — then the glasses as a segmented bar. A tap anywhere
/// else opens the Hydratation screen.
///
/// **Compact** (#1209): the row of eight glasses and the line of rhythm took
/// about 150 pt. The rhythm is still said to VoiceOver, and shown at the
/// accessibility sizes, where the card grows anyway.
///
/// For VoiceOver (issue #596): the bar is the card's one figure, read with
/// the rhythm and opening the screen; « J'ai bu » offers the other amounts as
/// actions, since a long press is not a gesture VoiceOver makes.
struct HydrationCard: View {
    let intakeML: Int
    let goalML: Int
    let glassML: Int
    let pace: HydrationPace
    /// Logs this many millilitres.
    var onDrink: (Int) -> Void
    var onOpen: () -> Void = {}

    @Environment(\.dynamicTypeSize) private var typeSize

    private var fills: [Double] {
        HydrationMath.glassFills(intakeML: intakeML, goalML: goalML, glassML: glassML)
    }

    private var reached: Bool { pace == .reached }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Image(systemName: FouleeIcon.water)
                    .font(.system(.callout, weight: .semibold))
                    .foregroundStyle(FouleeColor.water)
                    .accessibilityHidden(true)
                Text(verbatim: hydrationText(intakeML: intakeML, goalML: goalML))
                    .scaledNumericFont(size: 18, weight: .semibold)
                    .foregroundStyle(reached ? FouleeColor.water : .primary)
                    .contentTransition(.numericText())
                    // Said by the bar below, with the rhythm.
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                drinkButton
            }
            if typeSize.isAccessibilitySize {
                Label(pace.text, systemImage: pace.systemImage)
                    .font(FouleeFont.footnote.weight(reached ? .semibold : .regular))
                    .foregroundStyle(reached ? FouleeColor.water : FouleeColor.secondaryText)
                    .accessibilityHidden(true)
            }
            bar
        }
        .padding(16)
        .fouleeGlass()
        .contentShape(RoundedRectangle(cornerRadius: FouleeRadius.card, style: .continuous))
        .onTapGesture(perform: onOpen)
        .motionAnimation(.spring(duration: 0.6, bounce: 0.25), value: intakeML)
        .sensoryFeedback(.increase, trigger: intakeML)
    }

    /// One segment per glass of the goal, filled as the glasses are drunk.
    private var bar: some View {
        HStack(spacing: 4) {
            ForEach(Array(fills.enumerated()), id: \.offset) { _, fill in
                Capsule()
                    .fill(FouleeColor.water.opacity(0.15))
                    .overlay(alignment: .leading) {
                        GeometryReader { geometry in
                            Capsule()
                                .fill(FouleeColor.water)
                                .frame(width: geometry.size.width * min(max(fill, 0), 1))
                        }
                    }
            }
        }
        .frame(height: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hydratation")
        .accessibilityValue(Text(verbatim: [spokenHydrationText(intakeML: intakeML, goalML: goalML), pace.text].joined(separator: ", ")))
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Voir le détail de l'hydratation")
        .accessibilityAction(.default, onOpen)
    }

    private var drinkButton: some View {
        Button { onDrink(glassML) } label: {
            Label("J'ai bu", systemImage: FouleeIcon.water)
                .font(FouleeFont.footnote.weight(.semibold))
                .foregroundStyle(FouleeColor.onSignal)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(FouleeColor.water, in: Capsule())
                .touchTarget(drawn: 34)
        }
        .buttonStyle(.pressable)
        .contextMenu {
            ForEach(HydrationServing.presets(glassML: glassML)) { serving in
                Button { onDrink(serving.milliliters) } label: {
                    Label(String("\(serving.label) · \(servingText(millilitres: serving.milliliters))"), systemImage: serving.systemImage)
                }
            }
        }
        .accessibilityLabel("J'ai bu un verre")
        .accessibilityActions {
            ForEach(HydrationServing.presets(glassML: glassML)) { serving in
                Button("J'ai bu : \(serving.label), \(spokenMillilitresText(serving.milliliters))") {
                    onDrink(serving.milliliters)
                }
            }
        }
    }
}

#Preview {
    VStack(spacing: 16) {
        let goals = DailyGoals.Defaults.self
        HydrationCard(intakeML: 875, goalML: goals.waterML, glassML: goals.glassML, pace: .behind(glasses: 2)) { _ in }
        HydrationCard(intakeML: 2_100, goalML: goals.waterML, glassML: goals.glassML, pace: .reached) { _ in }
    }
    .padding()
    .background(Color.black)
}
