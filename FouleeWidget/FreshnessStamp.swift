import FouleeDesignSystem
import SwiftUI
import WidgetKit

/// Discreet freshness line (« Il y a 3 min ») for the roomier families: the
/// age of the measurement (`WidgetSnapshot.writtenAt`), not of the widget's
/// reload. The `.relative` style is re-rendered by the system as time passes:
/// the age ticks with zero reloads. It emits a bare, growing duration (no
/// "ago"), which « il y a » reads naturally before, never « MAJ » (#1299).
/// Nothing is drawn for figures whose date nobody recorded.
struct FreshnessStamp: View {
    let measuredAt: Date?

    var body: some View {
        if let measuredAt {
            Text("Il y a \(measuredAt, style: .relative)")
                .font(FouleeFont.caption2)
                .lineLimit(1)
        }
    }
}

extension View {
    /// The widget's figures as one VoiceOver element (issue #601): « Pas,
    /// 8 240 pas sur 10 000 pas, mis à jour il y a 3 min » rather than the
    /// glyph, « 8 240 barre oblique 10 000 » and « il y a » one by one. A button
    /// inside the widget stays out of it: apply this to the figures only.
    /// Without a `value`, the label says it all — « 12 jours d'affilée ».
    @ViewBuilder
    func widgetSummary(_ label: Text, value: String? = nil, measuredAt: Date? = nil) -> some View {
        let element = accessibilityElement(children: .ignore).accessibilityLabel(label)
        if let value {
            element.accessibilityValue(
                measuredAt.map { Text("\(value), mis à jour il y a \($0, style: .relative)") } ?? Text(value)
            )
        } else {
            element
        }
    }
}

extension View {
    /// The Home Screen widgets sit on Encre in every mode (#725): their text
    /// takes the redesign's dark-mode shades (#1421), Ivoire for `ink` and the
    /// lit grey for `secondaryText`, whatever the iPhone's appearance. The
    /// Lock Screen's families, drawn by the system in one colour, keep its
    /// `.primary` and `.secondary`.
    func onWidgetNight() -> some View {
        environment(\.colorScheme, .dark)
    }
}

extension EnvironmentValues {
    /// The family a widget draws outside WidgetKit, in a snapshot test
    /// (#728): `widgetFamily` is set by WidgetKit alone and stays on its
    /// default, `.systemMedium`, anywhere else. `nil` in the extension.
    @Entry var drawnWidgetFamily: WidgetFamily?
}
