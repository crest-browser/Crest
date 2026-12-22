import SwiftUI

/// A bar that hides until the pointer reaches its edge of the window, then
/// slides in over the page and stays out as a hidden sidebar does: while the
/// pointer is on it or on something it opened, or out of the window past its
/// edge. It hides again once the pointer is back on the page, leaves the
/// window through another edge, or goes to another app.
struct BrowserLayoutHidingBar: View {
    // MARK: - Static Variables

    /// How long a shown bar waits after the pointer leaves before hiding,
    /// so a pointer that strays off it for a moment keeps it.
    private static let hideDelay = Duration.milliseconds(450)

    // MARK: - Variables

    let bar: BrowserLayoutPlan.Bar
    let context: BrowserLayoutPieceContext
    /// Whether the pointer is reaching for the bar's edge, as AppKit sees it:
    /// on the strip along it, or out of the window past it.
    let isReachedFor: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hiding: Task<Void, Never>?
    /// Whether the pointer keeps the shown bar out, as AppKit sees it.
    @State private var isHeld = false
    /// Whether the bar came out for the pointer reaching its edge.
    @State private var isRevealedByPointer = false

    private var chrome: BrowserChromeState { context.model.chrome }
    private var isTop: Bool { bar.region.edge == .top }

    private var pendingRequest: UUID? {
        context.model.pages.pendingPermissionRequestID
    }

    private var isRevealed: Bool {
        isTop ? chrome.revealsTopBar : chrome.revealsBottomBar
    }

    // MARK: - Actions - Presentation

    var body: some View {
        BrowserLayoutBarView(bar: bar, context: context)
            .frame(height: bar.height)
            .background {
                BrowserRootBackdrop(space: context.model.browser.shownSpace, spaces: context.sidebar.availableSpaces)
                    .shadow(color: .black.opacity(0.22), radius: 12, y: isTop ? 4 : -4)
            }
            .overlay {
                // A hidden bar tracks nothing; a shown one holds while the
                // pointer is on it, as the sidebar's card does.
                if isRevealed {
                    BrowserSurfaceHoverTracker(
                        isRevealedByPointer: isRevealedByPointer, hidingEdge: isTop ? .top : .bottom,
                        revealHold: .seconds(CrestMotion.chromeTransition)
                    ) { held in
                        isHeld = held
                        if held { reveal() } else { hideUnlessHeld() }
                    }
                    .accessibilityHidden(true)
                }
            }
            .offset(y: isRevealed ? 0 : (isTop ? -bar.height : bar.height))
            .opacity(isRevealed ? 1 : 0)
            .allowsHitTesting(isRevealed)
            .frame(height: bar.height, alignment: isTop ? .top : .bottom)
            .animation(CrestMotion.chrome.unlessReducingMotion(reduceMotion), value: isRevealed)
            // A site's request shows the bar, which may hold where it asks, and
            // keeps it until it is answered.
            .onChange(of: pendingRequest, initial: true) { _, request in
                if request != nil { reveal() } else { hideUnlessHeld() }
            }
            // Only the edge brings it out.
            .onChange(of: isReachedFor) { _, reached in
                guard reached else { return }
                isRevealedByPointer = true
                reveal()
            }
            // A bar that holds the window's buttons takes them along while it
            // hides, and they show again with it.
            .onChange(of: isRevealed, initial: true) { _, revealed in
                if bar.holdsWindowButtons { context.windowControls.tuck(!revealed) }
            }
            .onDisappear {
                setRevealed(false)
                context.windowControls.tuck(false)
            }
    }

    // MARK: - Actions - Showing

    private func reveal() {
        hiding?.cancel()
        hiding = nil
        setRevealed(true)
    }

    /// Hides the bar soon, unless the pointer still keeps it out or a site's
    /// request holds it.
    private func hideUnlessHeld() {
        guard !isHeld, pendingRequest == nil else { return }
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
        if isTop {
            if chrome.revealsTopBar != revealed { chrome.revealsTopBar = revealed }
        } else if chrome.revealsBottomBar != revealed {
            chrome.revealsBottomBar = revealed
        }
    }
}
