import SwiftUI

/// One reload interaction shared by compact address bars and the persistent
/// iPad/macOS sidebar chrome. Local developer pages gain the adjacent menu
/// without forking the control or its feedback animation.
struct BrowserReloadControl: View {
    // MARK: - Variables

    let isLoading: Bool
    let isDeveloperMode: Bool
    let reloadOrStop: () -> Void
    let reload: () -> Void
    let reloadFromOrigin: () -> Void
    let clearCookiesAndReload: () async -> Void
    var isEnabled = true
    var reloadControlSize = CGSize(
        width: CrestLayout.minimumHitTarget,
        height: CrestLayout.minimumHitTarget
    )
    var menuControlSize = CGSize(
        width: CrestLayout.minimumHitTarget,
        height: CrestLayout.minimumHitTarget
    )
    var symbolPointSize = BrowserChromeSymbolLabel.defaultPointSize

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var degrees = 0.0
    @State private var activeTurn: UUID?
    @State private var holdsFinalArc = false
    @State private var isClearingSiteData = false
    /// Whether the control shows stop, once a load has run long enough to
    /// be seen.
    @State private var showsStop = false

    var body: some View {
        HStack(spacing: 0) {
            Button(action: performPrimaryAction) {
                BrowserReloadFeedbackIcon(
                    degrees: degrees - (holdsFinalArc ? 30 : 0),
                    showsStop: showsStop && activeTurn == nil,
                    pointSize: symbolPointSize
                )
            }
            .buttonStyle(CrestChromeButtonStyle(controlSize: reloadControlSize))
            .accessibilityLabel(isLoading ? "Stop" : "Reload")
            .accessibilityIdentifier("reload-control")
            .help(isLoading ? "Stop" : "Reload (⌘R)")

            if isDeveloperMode {
                Menu {
                    Group {
                        Button("Reload", systemImage: "arrow.clockwise") {
                            performAnimatedReload(reload)
                        }
                        Button(
                            "Reload (Ignore Cache)",
                            systemImage: "arrow.trianglehead.2.clockwise.rotate.90"
                        ) {
                            performAnimatedReload(reloadFromOrigin)
                        }
                        Divider()
                        Button(
                            "Clear Cookies and Reload",
                            systemImage: BrowsingDataCategory.siteData.symbol ?? "trash"
                        ) {
                            clearAndReload()
                        }
                        .disabled(isClearingSiteData)
                    }
                    .crestMenuActionLabelStyle()
                } label: {
                    Image(systemName: isClearingSiteData ? "progress.indicator" : "chevron.down")
                        .font(.system(size: 8, weight: .bold))
                        .frame(
                            width: menuControlSize.width,
                            height: menuControlSize.height
                        )
                        .contentShape(.rect)
                }
                .crestMenuActionLabelStyle()
                .menuIndicator(.hidden)
                .menuStyle(.button)
                .buttonStyle(CrestChromeButtonStyle(controlSize: menuControlSize))
                .accessibilityLabel("Reload options")
                .accessibilityIdentifier("developer-reload-menu")
                .help("Reload Options")
            }
        }
        .labelStyle(.iconOnly)
        .foregroundStyle(
            isEnabled
                ? Color.secondary
                : Color.secondary.opacity(CrestOpacity.disabledGlyph)
        )
        .disabled(!isEnabled)
        .task(id: isLoading) {
            await showStop(isLoading)
        }
        .onChange(of: reduceMotion) {
            if reduceMotion { cancelTurn() }
        }
        .onDisappear(perform: cancelTurn)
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
        withAnimation(CrestMotion.controlState.unlessReducingMotion(reduceMotion)) {
            showsStop = loading
            if !loading { holdsFinalArc = false }
        }
    }

    private func performPrimaryAction() {
        guard !isLoading else {
            reloadOrStop()
            return
        }
        performAnimatedReload(reloadOrStop)
    }

    private func performAnimatedReload(_ action: () -> Void) {
        beginTurn()
        action()
    }

    private func beginTurn() {
        guard !reduceMotion, activeTurn == nil, !showsStop else { return }
        let turn = UUID()
        activeTurn = turn
        withAnimation(CrestMotion.reloadTurn) {
            degrees += 270
        } completion: {
            guard activeTurn == turn else { return }
            // Only a load already waiting at the handoff can reserve the last
            // 30°. A later Stop fades in at rest once the full turn finishes.
            let handoff = showsStop
            withAnimation(CrestMotion.reloadFinish) {
                degrees += 90
                if handoff {
                    holdsFinalArc = true
                    activeTurn = nil
                }
            } completion: {
                guard activeTurn == turn else { return }
                withAnimation(CrestMotion.controlState.unlessReducingMotion(reduceMotion)) {
                    activeTurn = nil
                }
            }
        }
    }

    private func cancelTurn() {
        withTransaction(Transaction(animation: nil)) {
            activeTurn = nil
            holdsFinalArc = false
            degrees = 0
        }
    }

    private func clearAndReload() {
        guard !isClearingSiteData else { return }
        isClearingSiteData = true
        beginTurn()
        Task { @MainActor in
            await clearCookiesAndReload()
            isClearingSiteData = false
        }
    }
}

#if DEBUG
    #Preview("Reload, stop, and developer menu") {
        @Previewable @State var loading = false
        VStack {
            BrowserReloadControl(
                isLoading: loading, isDeveloperMode: true, reloadOrStop: { loading.toggle() },
                reload: { loading = true }, reloadFromOrigin: { loading = true }, clearCookiesAndReload: {})
            Toggle("Loading", isOn: $loading)
        }.padding().frame(width: 240)
    }
#endif
