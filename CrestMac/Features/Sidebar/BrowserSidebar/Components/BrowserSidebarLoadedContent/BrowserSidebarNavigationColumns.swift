import SwiftUI

/// The row along the top of the sidebar, on the sidebar's columns: the
/// window's own buttons in the first two, the sidebar toggle in the third
/// while the sidebar holds six columns or more, and back, forward and
/// reload in the last three. Each button's plate fills its column.
///
/// With the address bar on top, the row holds only the toggle, in the third
/// column beside the window's buttons, or the first where they stand over
/// the page.
struct BrowserSidebarNavigationColumns<Toggle: View>: View {
    // MARK: - Variables

    /// What the row navigates, or nil for a row that holds only the toggle.
    let port: BrowserSidebarNavigationPort?
    /// Whether the window's buttons stand in the row's first two columns.
    let holdsWindowButtons: Bool
    /// Whether the row shows the toggle where it fits.
    let showsToggle: Bool
    let toggle: Toggle

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The row's width, which sets its columns.
    @State private var width = CGFloat(LayoutEdge.standardSideWidth)

    private var grid: BrowserLayoutGrid { BrowserLayoutGrid(width: width) }
    private var metrics: BrowserSidebarNavigationControlMetrics { .pointer }

    // MARK: - Initializers

    init(
        port: BrowserSidebarNavigationPort?, holdsWindowButtons: Bool = true, showsToggle: Bool = true,
        @ViewBuilder toggle: () -> Toggle
    ) {
        self.port = port
        self.holdsWindowButtons = holdsWindowButtons
        self.showsToggle = showsToggle
        self.toggle = toggle()
    }

    // MARK: - Actions - Presentation

    var body: some View {
        let grid = grid
        let plate = CGSize(width: grid.column, height: BrowserLayoutGrid.plateHeight)
        HStack(spacing: 0) {
            if holdsWindowButtons {
                // The window's own buttons stand here, where AppKit puts them.
                Color.clear
                    .frame(width: grid.span(2))
                    .accessibilityHidden(true)
            }
            // The toggle keeps its column while the row holds every button.
            if showsToggle, port == nil || grid.count >= BrowserLayoutGrid.standardCount {
                toggle
                    .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
                    .padding(.leading, holdsWindowButtons ? grid.gap : 0)
                    .transition(.opacity)
            }
            Spacer(minLength: 0)
            if let port {
                navigation(port, grid: grid, plate: plate)
            }
        }
        .labelStyle(.iconOnly)
        .padding(.horizontal, BrowserLayoutGrid.inset)
        // As wide as the sidebar, whatever its columns last needed, so it
        // measures the width that sets them.
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self, of: \.size.width) { width = $0 }
    }

    /// Back, forward and reload, each in its column, fading between enabled
    /// and disabled rather than flipping.
    private func navigation(_ port: BrowserSidebarNavigationPort, grid: BrowserLayoutGrid, plate: CGSize) -> some View {
        HStack(spacing: grid.gap) {
            BrowserSidebarNavigationHistoryControl(direction: .back, port: port, metrics: metrics)
                .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
            BrowserSidebarNavigationHistoryControl(direction: .forward, port: port, metrics: metrics)
                .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
            // Reload gives way where the sidebar holds fewer than five
            // columns, as after a change of spacing.
            if grid.count >= 5 {
                reload(port, plate: plate)
            }
        }
        .padding(.leading, grid.gap)
        .contentTransition(.opacity)
        .animation(
            CrestMotion.controlState.unlessReducingMotion(reduceMotion),
            value: [port.canGoBack(), port.canGoForward(), port.hasActivePage()])
    }

    private func reload(_ port: BrowserSidebarNavigationPort, plate: CGSize) -> some View {
        let isDeveloperMode = port.activeURL()?.isLocalDevelopmentAddress == true
        let menu = metrics.reloadMenuControlSize
        return BrowserReloadControl(
            isLoading: port.isLoading(),
            isDeveloperMode: isDeveloperMode,
            reloadOrStop: port.reloadOrStop,
            reload: port.reload,
            reloadFromOrigin: port.reloadFromOrigin,
            clearCookiesAndReload: port.clearCookiesAndReload,
            isEnabled: port.hasActivePage(),
            // A local page's menu shares the column with the button.
            reloadControlSize: isDeveloperMode
                ? CGSize(width: max(0, plate.width - menu.width), height: plate.height) : plate,
            menuControlSize: menu,
            symbolPointSize: metrics.reloadSymbolPointSize
        )
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
    }
}
