import FouleeDomain
import SwiftUI

/// « Bêta », beside what Foulée ships untried in the field (#1606): a sport
/// in a picker, the Garmin titles. VoiceOver reads it as its own word after
/// a title; a button that holds it says it in its label (`BetaMark.spoken`).
public struct BetaBadge: View {
    public init() {}

    public var body: some View {
        Text(verbatim: BetaMark.label)
            .scaledSystemFont(size: 11, weight: .bold)
            .textCase(.uppercase)
            .tracking(0.6)
            .foregroundStyle(FouleeColor.accentText)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(FouleeColor.accentText.opacity(0.14), in: Capsule())
            .fixedSize()
    }
}

extension View {
    /// This title with « Bêta » after it, on its first line.
    public func betaMarked() -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            self
            BetaBadge()
        }
    }
}
