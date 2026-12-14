import SwiftUI

/// The arc of a goal ring (#1069): a circle trimmed to `progress`, from
/// twelve o'clock, clockwise. Every ring of the app, its widgets and its Live
/// Activity draws this one shape.
public struct RingArc: Shape {
    public var progress: Double
    /// The least arc any progress at all shows, so a first step is visible.
    public var minimumArc: Double

    public init(progress: Double, minimumArc: Double = 0) {
        self.progress = progress
        self.minimumArc = minimumArc
    }

    public var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    /// The part of the circle drawn: clamped to a whole turn.
    var shown: Double {
        let clamped = min(max(progress, 0), 1)
        return clamped > 0 ? max(clamped, minimumArc) : 0
    }

    public func path(in rect: CGRect) -> Path {
        Circle()
            .trim(from: 0, to: shown)
            .path(in: rect)
            .applying(
                CGAffineTransform(translationX: rect.midX, y: rect.midY)
                    .rotated(by: -.pi / 2)
                    .translatedBy(x: -rect.midX, y: -rect.midY)
            )
    }
}

/// A goal ring: a track, and the arc of `progress` over it with round ends
/// (#1069).
public struct GoalRing<Arc: ShapeStyle, Track: ShapeStyle>: View {
    var progress: Double
    var lineWidth: CGFloat
    var arc: Arc
    var track: Track
    var minimumArc: Double

    public init(progress: Double, lineWidth: CGFloat, arc: Arc, track: Track, minimumArc: Double = 0) {
        self.progress = progress
        self.lineWidth = lineWidth
        self.arc = arc
        self.track = track
        self.minimumArc = minimumArc
    }

    public var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: lineWidth)
            RingArc(progress: progress, minimumArc: minimumArc)
                .stroke(arc, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        }
    }
}
