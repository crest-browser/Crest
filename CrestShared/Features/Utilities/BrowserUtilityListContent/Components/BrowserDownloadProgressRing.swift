import SwiftUI

/// How far the downloads have come, as a ring: an arc that fills while their
/// size is known, and a quarter arc that goes round while it is not, so a
/// download of unknown size never reads as stuck at its start. With Reduce
/// Motion the quarter arc holds still. The ring follows its frame's shape
/// (``BrowserDownloadProgressOutline``): round in a square, a capsule round a
/// wider badge.
struct BrowserDownloadProgressRing: View {
    // MARK: - Static Variables

    /// How much of the ring the arc of an unknown size covers.
    private static let indeterminateArc = 0.25
    /// The shortest arc a known progress draws, so a download that has just
    /// begun still shows one.
    private static let minimumArc = 0.03
    /// How long the arc of an unknown size takes to go round once.
    private static let revolution: TimeInterval = 1

    // MARK: - Variables

    /// The finished fraction, or nil while it cannot be known.
    let fraction: Double?
    let tint: Color
    let lineWidth: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    // MARK: - Actions - Drawing

    var body: some View {
        ZStack {
            BrowserDownloadProgressOutline()
                .stroke(CrestColor.subtleBorder, lineWidth: lineWidth)
            if let fraction {
                arc(to: max(min(fraction, 1), Self.minimumArc))
                    .animation(CrestMotion.loadingProgress.unlessReducingMotion(reduceMotion), value: fraction)
            } else if reduceMotion {
                arc(to: Self.indeterminateArc)
            } else {
                TimelineView(.animation) { context in
                    let start = turn(at: context.date)
                    arc(from: start, to: start + Self.indeterminateArc)
                }
            }
        }
        .padding(lineWidth / 2)
        .accessibilityHidden(true)
    }

    /// The tinted arc from `start` to `end`, fractions of the way round from
    /// the top of the ring, carried on past the top where it goes beyond it.
    private func arc(from start: Double = 0, to end: Double) -> some View {
        ZStack {
            stroke(BrowserDownloadProgressOutline().trim(from: start, to: min(end, 1)))
            if end > 1 {
                stroke(BrowserDownloadProgressOutline().trim(from: 0, to: end - 1))
            }
        }
    }

    private func stroke(_ arc: some Shape) -> some View {
        arc.stroke(tint, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
    }

    /// How far round, as a fraction, the arc of an unknown size has gone at
    /// `date`.
    private func turn(at date: Date) -> Double {
        date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: Self.revolution) / Self.revolution
    }
}

#if DEBUG
    #Preview("Known and unknown size") {
        HStack(spacing: CrestSpacing.large) {
            BrowserDownloadProgressRing(fraction: 0.4, tint: .accentColor, lineWidth: 2.5)
                .frame(width: 32, height: 32)
            BrowserDownloadProgressRing(fraction: nil, tint: .accentColor, lineWidth: 2.5)
                .frame(width: 32, height: 32)
        }
        .padding()
    }
#endif
