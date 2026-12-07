import SwiftUI

struct MobileBrowserSidebarBottomChrome: View {
    /// The chrome's height: a capsule of touch targets with room above and
    /// below it.
    private static let height: CGFloat = 60

    @Environment(\.mobileBrowserControlPlacement) private var controlPlacement
    @Environment(\.layoutDirection) private var layoutDirection
    let configuration: MobileBrowserSidebarContentConfiguration

    private var sidebarOnRight: Bool { BrowserDeviceAppearanceStore.shared.sidebarOnRight }

    var body: some View {
        if controlPlacement.movesControlsToToolbar {
            // The controls are toolbar items, so the chrome holds no room under
            // the tabs for them.
            Color.clear
                .frame(height: 0)
                .accessibilityHidden(true)
                .toolbar { toolbarItems }
        } else {
            capsule
        }
    }

    /// The controls as items in the side toolbar's bottom group, or along the
    /// top bar after the page's.
    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        if configuration.showsSidebarToggle {
            ToolbarItem(placement: controlPlacement.spaceControlsPlacement) { sidebarToggle }
                .collapsing(at: .navigation)
        }
        if showsNewTab {
            ToolbarItem(placement: controlPlacement.spaceControlsPlacement) { newTabButton }
                .collapsing(at: .newTab)
        }
        if showsSpaceActions {
            MobileSpaceActionButtons(
                browser: configuration.context.browser,
                pages: configuration.pages,
                configuration: configuration.spaceActionsConfiguration
            )
            .toolbarItems(placement: controlPlacement.spaceControlsPlacement)
        }
    }

    private var capsule: some View {
        controls
            .frame(height: Self.height)
            .modifier(
                SpaceForegroundBlend(
                    spaces: configuration.context.availableSpaces,
                    selectedSpaceID: configuration.context.browser.shownSpace?.id)
            )
            .padding(
                .bottom,
                configuration.sidebarIsDocked
                    ? configuration.reservesBottomChromeInset
                        ? 0
                        : BrowserChromeLayout.pageFrameInset
                    : MobileBrowserRootLayout.floatingSidebarBottomChromeInset
            )
    }

    private var sidebarToggle: some View {
        Button(action: configuration.toggleSidebar) {
            MobileSpaceUtilityButtonLabel(
                title: sidebarToggleTitle, systemImage: sidebarOnRight ? "sidebar.right" : "sidebar.left")
        }
        .help(sidebarToggleTitle)
        .accessibilityLabel(sidebarToggleTitle)
        .accessibilityIdentifier(BrowserMobileAccessibilityID.sidebarToggle)
    }

    /// New Tab rides with the sidebar toggle, so a new tab is always a tap
    /// away whether or not the toggle is on.
    private var newTabButton: some View {
        Button(action: configuration.openNewTab) {
            MobileSpaceUtilityButtonLabel(title: "New Tab", systemImage: "plus")
        }
        .foregroundStyle(.primary)
        .help("New Tab")
        .accessibilityLabel("New Tab")
        .accessibilityIdentifier(BrowserMobileAccessibilityID.sidebarNewTab)
    }

    /// Shown with the Space's own controls: a locked Space takes no new tab.
    private var showsNewTab: Bool {
        !holdsReservedSpace && showsSpaceActions
    }

    private var showsSpaceActions: Bool {
        configuration.context.browser.showsSelectedSpaceActions(
            accessController: configuration.context.spaceAccess)
    }

    /// The sidebar toggle and New Tab in a capsule of their own at the
    /// leading edge, and the Space's controls at the trailing edge, or the
    /// other way round where Left-handed layout swaps them. A sidebar too
    /// narrow for both keeps every control in one capsule, toggle and New Tab
    /// at its outer end, which narrows its buttons as the sidebar narrows
    /// further.
    @ViewBuilder
    private var controls: some View {
        if showsNewTab {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: CrestSpacing.small) {
                    if swapsForLeftHand {
                        spaceActions()
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 0)
                        newTabControls
                    } else {
                        newTabControls
                        Spacer(minLength: 0)
                        spaceActions()
                            .fixedSize(horizontal: true, vertical: false)
                    }
                }
                .padding(.horizontal, CrestSpacing.medium)

                HStack(spacing: 0) {
                    if swapsForLeftHand {
                        Spacer(minLength: 0)
                    }
                    spaceActions {
                        if !swapsForLeftHand { newTabButtons }
                    } trailing: {
                        if swapsForLeftHand { newTabButtons }
                    }
                    .layoutPriority(1)
                    if !swapsForLeftHand {
                        Spacer(minLength: 0)
                    }
                }
                .padding(.horizontal, 6)
            }
            .transition(.opacity)
        } else {
            HStack(spacing: 0) {
                if swapsForLeftHand {
                    Spacer(minLength: 0)
                }
                if configuration.showsSidebarToggle {
                    newTabControls
                }
                if !swapsForLeftHand {
                    Spacer(minLength: 0)
                }
            }
            .padding(.horizontal, CrestSpacing.medium)
            .accessibilityHidden(!configuration.showsSidebarToggle)
        }
    }

    private var newTabControls: some View {
        HStack(spacing: 0) {
            newTabButtons
        }
        .buttonStyle(MobileSpaceUtilityButtonLabel.capsuleButtonStyle)
        .controlSize(.large)
        .padding(CrestSpacing.extraSmall)
        .glassEffect(.regular, in: .capsule)
        .fixedSize(horizontal: true, vertical: false)
    }

    /// The sidebar toggle, then New Tab, or, where Left-handed layout swaps
    /// the bar, New Tab and then the toggle at the bar's edge.
    @ViewBuilder
    private var newTabButtons: some View {
        if swapsForLeftHand {
            if showsNewTab {
                newTabButton
            }
            if configuration.showsSidebarToggle {
                sidebarToggle
            }
        } else {
            if configuration.showsSidebarToggle {
                sidebarToggle
            }
            if showsNewTab {
                newTabButton
            }
        }
    }

    private func spaceActions(
        @ViewBuilder leading: () -> some View = { EmptyView() },
        @ViewBuilder trailing: () -> some View = { EmptyView() }
    ) -> some View {
        MobileSpaceActions(
            browser: configuration.context.browser,
            pages: configuration.pages,
            configuration: configuration.spaceActionsConfiguration,
            leading: leading,
            trailing: trailing
        )
    }

    /// Whether Left-handed layout puts the Space's controls on the left and
    /// New Tab and the sidebar toggle on the right.
    private var swapsForLeftHand: Bool {
        BrowserLeftHandedArea.tabListButtons.isSwapped(in: layoutDirection)
    }

    /// Whether the chrome only holds its reserved inset open, its controls
    /// being off screen.
    private var holdsReservedSpace: Bool {
        configuration.reservesBottomChromeInset && !configuration.showsBottomSpaceSwitcher
    }

    private var sidebarToggleTitle: LocalizedStringKey {
        if configuration.sidebarToggleUndocks {
            return "Undock Sidebar"
        }
        return configuration.sidebarIsDocked
            ? "Hide Sidebar"
            : "Dock Sidebar"
    }
}
