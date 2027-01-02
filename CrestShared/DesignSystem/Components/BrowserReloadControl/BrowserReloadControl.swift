import SwiftUI

/// The Mac offers reload options on right-click or a held press. Touch layouts keep a
/// separate menu button for local development pages.
struct BrowserReloadControl: View {
    // MARK: - Static Variables

    /// The degrees of the turn before its last quarter.
    private static let leadingArc = 270.0
    /// The turn's last quarter, where Stop can take over.
    private static let finalArc = 90.0
    /// How far short of a full turn the arrow fades out as Stop takes over.
    private static let handoffArc = 30.0

    // MARK: - Variables

    let isLoading: Bool
    var isDeveloperMode = false
    /// Runs a command on the page, as its keys do.
    let perform: (BrowserCommand) -> Void
    let canPerform: (BrowserCommand) -> Bool
    var isEnabled = true
    var reloadControlSize = CGSize(
        width: CrestLayout.minimumHitTarget,
        height: CrestLayout.minimumHitTarget
    )
    var menuControlSize = CGSize(
        width: CrestLayout.minimumHitTarget,
        height: CrestLayout.minimumHitTarget
    )
    /// How far past the control its presses reach.
    var pressReach = EdgeInsets()
    var symbolPointSize = BrowserChromeSymbolLabel.defaultPointSize

    #if os(macOS)
        /// Reads the window's command target again when a menu choice arrives.
        var menuPage: () -> BrowserPage? = { nil }
        @Environment(\.isEnabled) private var controlEnabled
        @Environment(\.browserShortcuts) private var shortcuts
        @Environment(\.commandKeysActHere) private var keysActHere
    #endif
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var degrees = 0.0
    @State private var activeTurn: UUID?
    @State private var finishingTurn = false
    @State private var holdsFinalArc = false
    /// Whether the control shows stop, once a load has run long enough to
    /// be seen.
    @State private var showsStop = false
    /// When the page last began to load or stopped, which turned what a
    /// press does.
    @State private var turnedAt: ContinuousClock.Instant?

    // MARK: - Actions - Presentation

    var body: some View {
        Group {
            #if os(macOS)
                reloadButton
                    .modifier(
                        BrowserNavigationMenuModifier(
                            isEnabled: controlEnabled && isEnabled, pressReach: pressReach,
                            canOpenOnHold: { !isLoading }
                        ) {
                            makeReloadMenu()
                        })
            #else
                HStack(spacing: 0) {
                    reloadButton
                    if isDeveloperMode {
                        Menu {
                            reloadOptions(choose: reload)
                        } label: {
                            Image(systemName: "chevron.down")
                                .font(.system(size: min(8, menuControlSize.width), weight: .bold))
                                .frame(
                                    width: menuControlSize.width,
                                    height: menuControlSize.height
                                )
                                .contentShape(.rect)
                        }
                        .labelStyle(.titleAndIcon)
                        .menuIndicator(.hidden)
                        .menuStyle(.button)
                        .buttonStyle(CrestChromeButtonStyle(controlSize: menuControlSize))
                        .accessibilityLabel("Reload options")
                        .accessibilityIdentifier("developer-reload-menu")
                        .help("Reload Options")
                    }
                }
            #endif
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(
            isEnabled
                ? Color.secondary
                : Color.secondary.opacity(CrestOpacity.disabledGlyph)
        )
        .disabled(!isEnabled)
        .onChange(of: isLoading) { turnedAt = .now }
        .task(id: isLoading) {
            await showStop(isLoading)
        }
        .onChange(of: reduceMotion) {
            if reduceMotion { cancelTurn() }
        }
        .onDisappear(perform: cancelTurn)
    }

    private var reloadButton: some View {
        Button(action: performPrimaryAction) {
            BrowserReloadFeedbackIcon(
                degrees: degrees - (holdsFinalArc ? Self.handoffArc : 0),
                showsStop: showsStop && (activeTurn == nil || finishingTurn),
                lateTurn: finishingTurn,
                pointSize: symbolPointSize
            )
        }
        .buttonStyle(
            CrestReachingButtonStyle(
                style: CrestChromeButtonStyle(
                    controlSize: reloadControlSize,
                    pressReach: pressReach))
        )
        .accessibilityLabel(isLoading ? "Stop" : "Reload")
        .accessibilityIdentifier("reload-control")
        .commandHelp(
            isLoading ? .stopLoading : .reloadPage,
            titled: isLoading ? String(localized: "Stop") : String(localized: "Reload"))
    }

    #if os(macOS)
        /// A tab switch, a Peek or a redirect must not move a choice to another site.
        private func makeReloadMenu() -> NSMenu {
            let page = menuPage()
            let url = page?.live.url
            let options = reloadOptions { command in
                guard let page, menuPage() === page, page.live.url == url else { return }
                reload(command)
            }
            return NSHostingMenu(
                rootView:
                    options
                    .environment(\.browserShortcuts, shortcuts)
                    .environment(\.commandKeysActHere, keysActHere))
        }
    #endif

    private func reloadOptions(choose: @escaping (BrowserCommand) -> Void) -> some View {
        Group {
            Button("Reload", systemImage: "arrow.clockwise") {
                choose(.reloadPage)
            }
            .menuKeys(of: .reloadPage)
            Button(
                "Reload (Ignore Cache)",
                systemImage: "arrow.trianglehead.2.clockwise.rotate.90"
            ) {
                choose(.reloadFromOrigin)
            }
            .menuKeys(of: .reloadFromOrigin)
            Divider()
            Button(
                "Clear Site Data and Reload",
                systemImage: SiteControlAction.clearCookiesAndReload.symbol
            ) {
                choose(.clearSiteCookies)
            }
            .disabled(!canPerform(.clearSiteCookies))
        }
        .crestMenuActionLabelStyle()
    }

    // MARK: - Actions - Reload and stop

    /// Switches to stop once a load has run for `CrestMotion.stopSymbolDelay`,
    /// and back to reload as soon as it ends.
    private func showStop(_ loading: Bool) async {
        if loading {
            try? await Task.sleep(for: CrestMotion.stopSymbolDelay)
            guard !Task.isCancelled else { return }
        }
        guard showsStop != loading else { return }
        let fade = loading && finishingTurn ? CrestMotion.lateReloadFade : CrestMotion.controlState
        withAnimation(fade.unlessReducingMotion(reduceMotion)) {
            showsStop = loading
            if !loading { holdsFinalArc = false }
        }
    }

    /// Whether the button only just turned to Stop or back, so a press meant
    /// for what it was does nothing.
    private var restsFromTurning: Bool {
        turnedAt.map { ContinuousClock.now - $0 < CrestMotion.reloadPressRest } ?? false
    }

    private func performPrimaryAction() {
        guard !restsFromTurning else { return }
        guard !isLoading else {
            perform(.reloadOrStop)
            return
        }
        reload(.reloadOrStop)
    }

    /// Runs `command`, which reloads the page, and turns the icon.
    private func reload(_ command: BrowserCommand) {
        beginTurn()
        perform(command)
    }

    private func beginTurn() {
        guard !reduceMotion, activeTurn == nil, !showsStop else { return }
        let turn = UUID()
        activeTurn = turn
        withAnimation(CrestMotion.reloadTurn) {
            degrees += Self.leadingArc
        } completion: {
            guard activeTurn == turn else { return }
            // A late load can crossfade during the last arc without pulling the arrow back.
            let handoff = showsStop
            finishingTurn = !handoff
            withAnimation(CrestMotion.reloadFinish) {
                degrees += Self.finalArc
                if handoff {
                    holdsFinalArc = true
                    activeTurn = nil
                }
            } completion: {
                guard activeTurn == turn else { return }
                finishingTurn = false
                activeTurn = nil
            }
        }
    }

    private func cancelTurn() {
        withTransaction(Transaction(animation: nil)) {
            activeTurn = nil
            finishingTurn = false
            holdsFinalArc = false
            degrees = 0
        }
    }
}

#if DEBUG
    #Preview("Reload, stop, and developer menu") {
        @Previewable @State var loading = false
        VStack {
            BrowserReloadControl(
                isLoading: loading, isDeveloperMode: true, perform: { _ in loading.toggle() },
                canPerform: { _ in true })
            Toggle("Loading", isOn: $loading)
        }.padding().frame(width: 240)
    }
#endif
