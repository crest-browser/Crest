import SwiftUI

/// The side across the window from the sidebar while it hides: it waits off
/// the window's edge until the pointer reaches it, then slides in over the
/// page, as a hidden sidebar does, and hides again once the pointer leaves.
struct BrowserLayoutHidingSide<Content: View>: View {
    // MARK: - Static Variables

    /// How long a shown side waits after the pointer leaves before hiding,
    /// so a pointer that strays off it for a moment keeps it.
    private static var hideDelay: Duration { .milliseconds(450) }

    // MARK: - Variables

    let edge: HorizontalEdge
    let width: CGFloat
    let model: BrowserRootModel
    @ViewBuilder let content: Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hiding: Task<Void, Never>?

    private var chrome: BrowserChromeState { model.chrome }
    private var isRevealed: Bool { chrome.revealsSecondarySide }
    private var alignment: Alignment { edge == .leading ? .leading : .trailing }

    // MARK: - Actions - Presentation

    var body: some View {
        ZStack(alignment: alignment) {
            // Along the edge while hidden, and under the whole side while it
            // shows, so the pointer keeps it while on it.
            Color.clear
                .frame(width: isRevealed ? width : BrowserLayoutPlan.revealStrip)
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    if case .active = phase { reveal() } else { hideSoon() }
                }
            content
                .frame(width: width)
                .background {
                    BrowserRootBackdrop(space: model.browser.shownSpace, spaces: model.browser.availableSpaces)
                        .shadow(color: .black.opacity(0.22), radius: 12, x: edge == .leading ? 4 : -4)
                }
                .offset(x: isRevealed ? 0 : (edge == .leading ? -width : width))
                .opacity(isRevealed ? 1 : 0)
                .allowsHitTesting(isRevealed)
                // Only the edge brings it out: a pointer resting where it hides,
                // as the sidebar hides with it, leaves it hidden.
                .onHover { inside in
                    if !inside { hideSoon() } else if isRevealed { reveal() }
                }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
        .animation(CrestMotion.chrome.unlessReducingMotion(reduceMotion), value: isRevealed)
        .onDisappear { setRevealed(false) }
    }

    // MARK: - Actions - Showing

    private func reveal() {
        hiding?.cancel()
        hiding = nil
        setRevealed(true)
    }

    private func hideSoon() {
        hiding?.cancel()
        hiding = Task { @MainActor in
            try? await Task.sleep(for: Self.hideDelay)
            guard !Task.isCancelled else { return }
            setRevealed(false)
        }
    }

    private func setRevealed(_ revealed: Bool) {
        if chrome.revealsSecondarySide != revealed { chrome.revealsSecondarySide = revealed }
    }
}
