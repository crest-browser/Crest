import SwiftUI

/// A bar that hides until the pointer reaches its edge of the window, then
/// slides in over the page and hides again once the pointer has left both it
/// and its edge.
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
    /// Whether the pointer is on the strip along the edge, or on the whole
    /// bar while it shows.
    @State private var isPointedAt = false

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
        ZStack(alignment: isTop ? .top : .bottom) {
            // Along the edge while hidden, and under the whole bar while it
            // shows, so the pointer keeps it while on it.
            Color.clear
                .frame(height: isRevealed ? bar.height : BrowserLayoutPlan.revealStrip)
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    if case .active = phase {
                        isPointedAt = true
                        reveal()
                    } else {
                        isPointedAt = false
                        hideUnlessHeld()
                    }
                }
            BrowserLayoutBarView(bar: bar, context: context)
                .frame(height: bar.height)
                .background {
                    BrowserRootBackdrop(
                        space: context.model.browser.shownSpace, spaces: context.sidebar.availableSpaces
                    )
                    .shadow(color: .black.opacity(0.22), radius: 12, y: isTop ? 4 : -4)
                }
                .offset(y: isRevealed ? 0 : (isTop ? -bar.height : bar.height))
                .opacity(isRevealed ? 1 : 0)
                .allowsHitTesting(isRevealed)
                // Only the edge brings it out: a pointer resting where it hides,
                // as the sidebar hides with it, leaves it hidden.
                .onHover { inside in
                    if !inside { hideUnlessHeld() } else if isRevealed { reveal() }
                }
        }
        .frame(height: bar.height, alignment: isTop ? .top : .bottom)
        .animation(CrestMotion.chrome.unlessReducingMotion(reduceMotion), value: isRevealed)
        // A site's request shows the bar, which may hold where it asks, and
        // keeps it until it is answered.
        .onChange(of: pendingRequest, initial: true) { _, request in
            if request != nil { reveal() } else { hideUnlessHeld() }
        }
        .onChange(of: isReachedFor) { _, reached in
            if reached { reveal() } else { hideUnlessHeld() }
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

    /// Hides the bar soon, unless the pointer is still on it or reaching
    /// for its edge.
    private func hideUnlessHeld() {
        guard !isPointedAt, !isReachedFor else { return }
        hideSoon()
    }

    private func hideSoon() {
        guard pendingRequest == nil else { return }
        hiding?.cancel()
        hiding = Task { @MainActor in
            try? await Task.sleep(for: Self.hideDelay)
            guard !Task.isCancelled else { return }
            setRevealed(false)
        }
    }

    private func setRevealed(_ revealed: Bool) {
        if isTop {
            if chrome.revealsTopBar != revealed { chrome.revealsTopBar = revealed }
        } else if chrome.revealsBottomBar != revealed {
            chrome.revealsBottomBar = revealed
        }
    }
}
