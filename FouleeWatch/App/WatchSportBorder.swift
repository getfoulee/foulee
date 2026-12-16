import FouleeDesignSystem
import FouleeDomain
import SwiftUI

/// The border of a walk or a run (#1177, maquette `docs/design/seance-montre`,
/// « Changement de sport »): the whole edge of the screen in the sport's
/// colour, always whole. It never starts from a point, grows, fills or
/// measures anything: it says which sport the watch has understood.
///
/// At a change of sport the whole edge fades to the new colour in 0.6 s and
/// lights up once, the same both ways: up to full opacity with a glow of its
/// colour, peaking at 30 %, back to half in 0.9 s.
struct WatchSportBorder: View {
    let activity: SessionActivity
    /// A strength set's start (#1229): the border lights up for it too.
    var pulse: Date?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isLuminanceReduced) private var isDimmed
    @Environment(\.colorSchemeContrast) private var contrast

    /// The border at rest: half its colour, faint on the dimmed screen, solid
    /// with « Contraste accru ».
    private var restingOpacity: Double {
        if contrast == .increased { return 1 }
        return isDimmed ? 0.3 : 0.5
    }

    var body: some View {
        let resting = restingOpacity
        Group {
            if reduceMotion || isDimmed {
                edge(opacity: resting)
            } else {
                edge(opacity: resting)
                    .keyframeAnimator(initialValue: Glow(opacity: resting), trigger: lightUp) { content, glow in
                        content
                            .opacity(glow.opacity / resting)
                            .shadow(color: activity.tint, radius: glow.radius)
                    } keyframes: { _ in
                        KeyframeTrack(\.opacity) {
                            CubicKeyframe(1, duration: 0.27)
                            CubicKeyframe(resting, duration: 0.63)
                        }
                        KeyframeTrack(\.radius) {
                            CubicKeyframe(6, duration: 0.27)
                            CubicKeyframe(0, duration: 0.63)
                        }
                    }
            }
        }
        .animation(.easeInOut(duration: 0.6), value: activity)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The screen's own outline, never the container's: a page come back to
    /// in the pager had a square one (#1285).
    private func edge(opacity: Double) -> some View {
        WatchScreenShape.outline
            .inset(by: 1.5)
            .stroke(activity.tint.opacity(opacity), lineWidth: 3)
    }

    /// What lights the border up: a change of sport, or a set's start.
    private var lightUp: [AnyHashable] { [activity, pulse] }

    private struct Glow {
        var opacity: Double
        var radius: CGFloat = 0
    }
}
