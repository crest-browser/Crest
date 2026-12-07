import AppKit
import SwiftUI

/// The Space manager: its own place, where every Space is managed, apart
/// from every Space and tab and from the sidebar. The window crossfades into
/// it: the window's own view shrinks away onto Settings' ground as the Space
/// manager's ground grows in over it and fades in with its bar, while every
/// Space's card slides in from the window's trailing edge at its own size.
/// Its bar holds
/// its options, a new Space and Done. Closing runs back, uncovering the
/// window as it stood. Escape closes a Space's settings beside its card, and
/// then the Space manager, as Done, Show Spaces and the Library's Spaces tile
/// do. Its cards slide in at the pace the person chose in its options, or lie
/// in place from the start where they chose none.
struct BrowserSpaceManager: View {
    // MARK: - Static Variables

    /// How far past the window the board lies while the Space manager is
    /// closed: beyond the edge of any window.
    private static let awayDistance: CGFloat = 100_000

    // MARK: - Variables

    let model: BrowserRootModel

    /// What the board carries, kept from one opening to the next.
    @State private var drag = BrowserSpaceBoardDrag()
    /// Whether the board was built, which it stays from its first opening
    /// on, out of sight and reach while the Space manager is closed, so the
    /// Space manager opens without building every card again.
    @State private var keepsBoard = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var browser: BrowserStore { model.browser }
    private var state: BrowserSpaceManagerState { model.spaceManager }

    var body: some View {
        let shows = browser.showsSpaceManager
        let covers = state.covers
        let isPresented = state.isPresented
        ZStack {
            if isPresented || keepsBoard {
                ZStack {
                    ground
                        .scaleEffect(covers || reduceMotion ? 1 : CrestMotion.entranceScale)
                        .opacity(covers ? 1 : 0)
                    BrowserSpaceBoard(model: model, drag: drag)
                        .padding(.top, BrowserChromeLayout.sidebarTitlebarHeight)
                        .opacity(state.showsBoard ? 1 : 0)
                }
                // Closed, it lies far past the window's edge as well as out of
                // sight, so nothing of a card, the platform views of its
                // rows included, takes the pointer, a scroll or a hover.
                .offset(y: isPresented ? 0 : Self.awayDistance)
                .opacity(isPresented ? 1 : 0)
                // It takes the pointer once it covers the window, so nothing
                // under the pointer is hit-tested again on every frame of
                // the crossfade.
                .allowsHitTesting(state.hidesWindow)
                .accessibilityHidden(!isPresented)
            }
            if isPresented {
                // Wherever no card covers the ground, it moves the window, as
                // the window's ground does.
                BrowserWindowTitleBarSurface()
                    .ignoresSafeArea()
                    .allowsHitTesting(covers)
                    .accessibilityHidden(true)
                    .zIndex(-1)
                BrowserSpaceManagerBar(
                    model: model, addSpace: BrowserSpaceBoardActions(model: model).addSpace,
                    done: { browser.presentSpaceManager(false) }
                )
                .opacity(covers ? 1 : 0)
                .frame(maxHeight: .infinity, alignment: .top)
                BrowserSpaceManagerKeys(close: close)
                    .frame(width: 0, height: 0)
                    .accessibilityHidden(true)
            }
        }
        .onChange(of: shows, initial: true) { _, shows in
            if shows { open() } else { dismiss() }
        }
    }

    /// The Space manager's own ground over the whole window, Settings' ground
    /// in the window's appearance.
    private var ground: some View {
        CrestBrandTheme.canvas
            .modifier(BrowserSpaceBoardWindowScheme())
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - Actions - Presenting

    /// Crossfades the window into the Space manager, as its cards slide in.
    private func open() {
        guard !state.isPresented || !state.covers else { return }
        keepsBoard = true
        state.beginPresenting()
        // The Space manager stands clear over the window for a frame first,
        // so it has somewhere to fade in from.
        DispatchQueue.main.async {
            guard browser.showsSpaceManager else { return }
            withAnimation(crossfade) {
                state.cover(true)
            } completion: {
                guard state.covers else { return }
                state.finishCovering()
            }
        }
    }

    /// Crossfades the Space manager back into the window.
    private func dismiss() {
        guard state.isPresented else { return }
        state.revealWindow()
        withAnimation(crossfade) {
            state.cover(false)
        } completion: {
            guard !state.covers else { return }
            state.finishDismissing()
        }
    }

    /// Closes the Space settings beside a card, or else the Space manager in
    /// the window.
    private func close() {
        guard state.editedSpaceID == nil else {
            state.stopEditing()
            return
        }
        browser.presentSpaceManager(false)
    }

    /// The crossfade between the window and the Space manager, at the pace
    /// the person chose for it, as a fade alone where motion is reduced.
    private var crossfade: Animation? {
        BrowserSpaceManagerPace.chosen(reducesMotion: reduceMotion).crossfade
    }
}

/// The window's own view while the Space manager comes and goes: it shrinks
/// away as the Space manager's ground fades in over it, out of reach while
/// the Space manager stands over it and out of sight once covered, and grows
/// back as the Space manager goes. The window itself keeps its size. The
/// shrinking is drawn alone, so nothing in the view measures itself again
/// as it shrinks.
///
/// The view shrinks as one group. Without it, SwiftUI moves the platform
/// views under each clip in the view, such as the sidebar's card and the
/// page area, into a new container each time the shrinking starts or ends.
/// That takes every Space page out of the window and puts it back, and a
/// platform list put back in the window can free one of its own rows'
/// constraints while it sizes its columns, then use it.
struct BrowserSpaceManagerRecede: ViewModifier {
    let state: BrowserSpaceManagerState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let scale = state.covers && !reduceMotion ? CrestMotion.entranceScale : 1
        content
            .geometryGroup()
            .visualEffect { effect, _ in effect.scaleEffect(scale) }
            .opacity(state.hidesWindow ? 0 : 1)
            .allowsHitTesting(!state.isPresented)
            .accessibilityHidden(state.isPresented)
    }
}

/// Settings' ground behind the window's own view while the Space manager
/// stands over the window, so the window's view shrinks away onto it and the
/// window's Space shows nowhere around it.
struct BrowserSpaceManagerBackdrop: View {
    let state: BrowserSpaceManagerState

    var body: some View {
        if state.isPresented {
            CrestBrandTheme.canvas
                .modifier(BrowserSpaceBoardWindowScheme())
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}

/// The Space manager's bar along the window's top, beside the window's
/// buttons, which stand at its leading end while it shows: its name, and its
/// options, a new Space and Done at its far end. Its empty parts move the
/// window, as a title bar does.
private struct BrowserSpaceManagerBar: View {
    let model: BrowserRootModel
    let addSpace: () -> Void
    let done: () -> Void

    var body: some View {
        let metrics = BrowserInteractionCapabilities().navigationControlMetrics
        HStack(spacing: CrestSpacing.small) {
            Text("Spaces")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: CrestSpacing.small)
            BrowserSpaceManagerOptionsButton()
            Button("New Space", systemImage: "plus", action: addSpace)
                .buttonStyle(CrestButtonStyle(role: .secondary))
                .disabled(model.browser.isTemporaryWorkspace)
                .accessibilityIdentifier("space-manager-new-space")
            Button("Done", action: done)
                .buttonStyle(CrestButtonStyle(role: .primary))
                .accessibilityIdentifier("space-manager-done")
        }
        .padding(.leading, metrics.leadingAccessoryStart(besideWindowControls: true))
        .padding(.trailing, BrowserSpaceBoardMetrics.margin)
        .frame(height: BrowserChromeLayout.sidebarTitlebarHeight)
        .background { BrowserWindowTitleBarSurface() }
        .modifier(BrowserSpaceBoardWindowScheme())
    }
}

/// Takes the keys from the page while the Space manager shows, so typing
/// never reaches the page it covers, and on Escape closes what the Space
/// manager opened last.
/// A field that has the keys, such as a Space's name in its settings, keeps
/// its own Escape. The page takes the keys back as the Space manager goes.
private struct BrowserSpaceManagerKeys: NSViewRepresentable {
    let close: () -> Void

    func makeNSView(context: Context) -> KeysView { KeysView() }

    func updateNSView(_ view: KeysView, context: Context) {
        view.close = close
    }

    static func dismantleNSView(_ view: KeysView, coordinator: ()) { view.stop() }

    final class KeysView: NSView {
        var close: () -> Void = {}
        private var monitor: Any?
        /// What had the keys as the Space manager opened.
        private weak var previousResponder: NSResponder?

        override func hitTest(_ point: NSPoint) -> NSView? { nil }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard let window else { return }
            previousResponder = window.firstResponder
            window.makeFirstResponder(nil)
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard BrowserShortcutHardwareKeyCode(rawValue: event.keyCode) == .escape else { return event }
                let closes = MainActor.assumeIsolated {
                    guard let self, let window = self.window, event.window === window,
                        !(window.firstResponder is NSText)
                    else { return false }
                    self.close()
                    return true
                }
                return closes ? nil : event
            }
        }

        func stop() {
            if let monitor { NSEvent.removeMonitor(monitor) }
            monitor = nil
            if let window, let previousResponder, window.firstResponder === window {
                window.makeFirstResponder(previousResponder)
            }
        }
    }
}
