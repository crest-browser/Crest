import SwiftUI

/// The cover the Mac lays over a Library list that waits for its rows, laid
/// over the list on iPhone and iPad: nothing for a moment, so a list that is
/// ready at once never flashes it, then a pale band passing down the list
/// again and again until the rows arrive, when it fades into them. It stands
/// in for the list's spinner, and with Reduce Motion or Reduce Transparency
/// on it draws nothing, as on the Mac.
struct MobileUtilityListLoadingCover: ViewModifier {
    // MARK: - Static Variables

    /// How long a list waits before the band shows, as a loading page does.
    private static let cueDelay = Duration.milliseconds(180)
    /// How long one pass of the band down the list takes.
    private static let passDuration: TimeInterval = 1.32
    /// The band's strength along the strip it is drawn on, which is twice as
    /// tall as the list: clear at both ends, strongest at its middle.
    private static let bandStops: [(location: CGFloat, strength: Double)] = [
        (0, 0), (0.12, 0.10), (0.28, 0.50), (0.41, 0.88), (0.50, 1),
        (0.59, 0.88), (0.72, 0.50), (0.88, 0.10), (1, 0),
    ]

    // MARK: - Variables

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var isLoading = false
    @State private var showsBand = false

    func body(content: Content) -> some View {
        content
            .environment(\.browserUtilityListLoadingIsCovered, true)
            .onPreferenceChange(BrowserUtilityListLoadingKey.self) { isLoading = $0 }
            .overlay {
                if showsBand, !reduceMotion, !reduceTransparency {
                    band
                        .transition(.opacity)
                }
            }
            .task(id: isLoading) {
                await cue()
            }
    }

    /// The strip the band lies on, moved from above the list to below it in
    /// each pass, so the band comes in at the top and leaves at the bottom.
    private var band: some View {
        GeometryReader { proxy in
            let height = proxy.size.height
            LinearGradient(stops: gradientStops, startPoint: .top, endPoint: .bottom)
                .frame(width: proxy.size.width, height: height * 2)
                .keyframeAnimator(initialValue: CGFloat(-2), repeating: true) { strip, offset in
                    strip.offset(y: offset * height)
                } keyframes: { _ in
                    MoveKeyframe(-2)
                    LinearKeyframe(1, duration: Self.passDuration, timingCurve: .easeInOut)
                }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// A pale pass, as over a loading page: faint over dark Space colours,
    /// stronger over light ones.
    private var gradientStops: [Gradient.Stop] {
        let peak = colorScheme == .dark ? 0.065 : 0.5
        return Self.bandStops.map { stop in
            Gradient.Stop(color: CrestBrandPalette.paper.opacity(peak * stop.strength), location: stop.location)
        }
    }

    // MARK: - Actions - Loading

    /// Shows the band once the list has waited long enough to notice, and
    /// fades it as the rows arrive.
    private func cue() async {
        guard isLoading else {
            withAnimation(CrestMotion.contentReveal) { showsBand = false }
            return
        }
        try? await Task.sleep(for: Self.cueDelay)
        guard !Task.isCancelled else { return }
        showsBand = true
    }
}
