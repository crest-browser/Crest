import SwiftUI

/// The side across the window from the sidebar while it hides: it waits off
/// the window's edge until the pointer reaches it, then slides in over the
/// page and stays out as a hidden sidebar does: while the pointer is on it or
/// on something it opened, or out of the window past its edge. It hides
/// again once the pointer is back on the page, leaves the window through
/// another edge, or goes to another app.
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
    /// Whether the pointer keeps the shown side out, as AppKit sees it.
    @State private var isHeld = false
    /// Whether the side came out for the pointer reaching its edge.
    @State private var isRevealedByPointer = false

    private var chrome: BrowserChromeState { model.chrome }
    private var isRevealed: Bool { chrome.revealsSecondarySide }
    private var alignment: Alignment { edge == .leading ? .leading : .trailing }

    // MARK: - Actions - Presentation

    var body: some View {
        content
            .frame(width: width)
            .background {
                BrowserRootBackdrop(space: model.browser.shownSpace, spaces: model.browser.availableSpaces)
                    .shadow(color: .black.opacity(0.22), radius: 12, x: edge == .leading ? 4 : -4)
            }
            .overlay {
                // A hidden side tracks nothing; a shown one holds while the
                // pointer is on it, as the sidebar's card does.
                if isRevealed {
                    BrowserSurfaceHoverTracker(
                        isRevealedByPointer: isRevealedByPointer, hidingEdge: edge == .leading ? .leading : .trailing,
                        revealHold: .seconds(CrestMotion.chromeTransition)
                    ) { held in
                        isHeld = held
                        if held { reveal() } else { hideUnlessHeld() }
                    }
                    .accessibilityHidden(true)
                }
            }
            .offset(x: isRevealed ? 0 : (edge == .leading ? -width : width))
            .opacity(isRevealed ? 1 : 0)
            .allowsHitTesting(isRevealed)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
            // AppKit watches the pointer reach for the edge across the whole
            // window, where the page itself and the window's resize border
            // would keep a hover of SwiftUI's from it. Only the edge brings
            // the side out.
            .background {
                BrowserEdgeRevealTracker(
                    strip: BrowserLayoutPlan.revealStrip, edge: edge == .leading ? .leading : .trailing
                ) { reached in
                    guard reached else { return }
                    isRevealedByPointer = true
                    reveal()
                }
            }
            .animation(CrestMotion.chrome.unlessReducingMotion(reduceMotion), value: isRevealed)
            .onDisappear { setRevealed(false) }
    }

    // MARK: - Actions - Showing

    private func reveal() {
        hiding?.cancel()
        hiding = nil
        setRevealed(true)
    }

    /// Hides the side soon, unless the pointer still keeps it out.
    private func hideUnlessHeld() {
        guard !isHeld else { return }
        hiding?.cancel()
        hiding = Task { @MainActor in
            try? await Task.sleep(for: Self.hideDelay)
            guard !Task.isCancelled, !isHeld else { return }
            setRevealed(false)
        }
    }

    private func setRevealed(_ revealed: Bool) {
        if !revealed {
            isHeld = false
            isRevealedByPointer = false
        }
        if chrome.revealsSecondarySide != revealed { chrome.revealsSecondarySide = revealed }
    }
}
