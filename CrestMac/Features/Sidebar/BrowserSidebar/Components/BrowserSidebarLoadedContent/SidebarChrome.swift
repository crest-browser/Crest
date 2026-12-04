import SwiftUI

/// The window's address and navigation stay in place while Space contents move
/// underneath. Their native field and popover identities belong to this leaf.
///
/// With the address bar on top the same strip and field stand along the top
/// of the page instead (``BrowserWindowAddressBar``), under the same
/// identities, so changing placement carries them across; this leaf keeps
/// only the strip under the window's buttons.
///
/// Either way the strip holds the sidebar toggle just beside the window's
/// buttons and the Library button at its far end. The toggle is the first
/// thing a narrow sidebar gives up, so it never takes room from navigation.
struct SidebarChrome: View {
    let context: BrowserSidebarContext
    let pages: BrowserPagePool
    let address: Binding<String>
    let isAddressEditing: Binding<Bool>
    let addressFocusRequest: Int
    let activateAddress: () -> Void
    let submitAddress: () -> Void
    let commandSurfaceNamespace: Namespace.ID
    let commandPaletteHandoff: BrowserCommandPaletteHandoff
    let sidebarToggleAction: BrowserSidebarToggleAction
    let toggleSidebar: () -> Void
    /// Whether the sidebar is docked, where its strip lies under the window's
    /// buttons, rather than floating below the page cards' bars.
    var isDocked = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.spacePagerPresentation) private var pagerPresentation
    @AppStorage(BrowserUtilityListLayout.storageKey) private var libraryLayout = BrowserUtilityListLayout.list
    @State private var heading = SpacePagerHeading()

    var body: some View {
        if let space = selectedSpace {
            let isLocked = context.spaceAccess.isLocked(worn(over: space))
            let showsBarInPageCards = BrowserDeviceAppearanceStore.shared.addressBarPlacement.showsBarInPageCards
            let sidebarOnRight = BrowserDeviceAppearanceStore.shared.sidebarOnRight

            VStack(spacing: 0) {
                if showsBarInPageCards {
                    // The address bar stands along the top of the page, so the
                    // strip under the window's buttons holds only the toggle
                    // and the Library, and its empty parts move the window. A
                    // floating card hangs below the top section, whose bar
                    // carries the toggle.
                    accessoryStrip(sidebarOnRight: sidebarOnRight)
                } else {
                    VStack(spacing: 0) {
                        navigationAndAddress(space)
                    }
                    .transition(BrowserWindowChromeMorph.sidebarTransition(towardTrailing: !sidebarOnRight))
                }
            }
            .animation(CrestMotion.chrome.unlessReducingMotion(reduceMotion), value: showsBarInPageCards)
            .modifier(SpaceColorScheme(branding: worn(over: space).settings.look))
            .modifier(SpaceForegroundBlend(spaces: context.availableSpaces, selectedSpaceID: space.id))
            .blur(radius: isLocked ? BrowserSidebarMetrics.lockedSpaceBlurRadius : 0)
            .redacted(reason: isLocked ? .placeholder : [])
            .allowsHitTesting(!isLocked)
            .accessibilityHidden(isLocked)
            .onAppear { heading.connect(pagerPresentation) }
            .onChange(of: pagerPresentation.map(ObjectIdentifier.init)) { _, _ in heading.connect(pagerPresentation) }
            .onDisappear { heading.disconnect() }
        }
    }

    /// The Space the chrome wears over `selected`: the one the pager is on
    /// its way to, while it moves, so the field's and the buttons' colors turn
    /// with the slide rather than when it lands.
    private func worn(over selected: SpaceModel) -> SpaceModel {
        heading.spaceID.flatMap { id in context.availableSpaces.first { $0.id == id } } ?? selected
    }

    /// The navigation strip beside the window's buttons, and the address field
    /// under it while no list takes its place.
    @ViewBuilder
    private func navigationAndAddress(_ space: SpaceModel) -> some View {
        BrowserSidebarNavigationControls(
            port: BrowserSidebarNavigationPort(
                pages: pages, browser: context.browser, showHistory: context.chromeActions.presentHistory),
            capabilities: context.capabilities,
            accessories: BrowserSidebarNavigationStripAccessories(leading: true, trailing: true),
            leadingAccessory: { sidebarToggle },
            trailingAccessory: { libraryButton }
        )
        .background {
            // Only the empty navigation-strip background acts as the
            // title bar. Controls and tab gestures keep their input.
            BrowserWindowTitleBarSurface()
        }

        // The Library's search takes the address field's place, as tall as
        // it, so the pages under it keep their place while they slide.
        ZStack {
            if let surface = context.utilityPresentation.surface {
                librarySearch(surface, in: space)
                    .transition(.opacity)
            } else {
                // The field keeps the selected Space's page until the window
                // selects the next, as only the core knows which tab a Space
                // will show; its colors turn with the slide.
                addressBand(space)
                    .transition(.opacity)
            }
        }
        .animation(
            CrestMotion.spaceSwipe.unlessReducingMotion(reduceMotion),
            value: context.utilityPresentation.surface != nil
        )
    }

    /// The address field of the page the Space shows.
    private func addressBand(_ space: SpaceModel) -> some View {
        SpaceSidebarAddressBand(
            space: space,
            // A split's cards carry Site Controls in their own bars, where
            // each card's prompts stay whichever card has focus.
            offersSiteControls: !context.browser.isDeleting(space.id) && context.browser.cards(in: space).count < 2,
            selectedTabID: context.browser.selectedTabID(in: space.id),
            pages: pages,
            capabilities: context.capabilities,
            address: address,
            isAddressEditing: isAddressEditing,
            addressFocusRequest: addressFocusRequest,
            activateAddress: activateAddress,
            submitAddress: submitAddress,
            commandSurfaceNamespace: commandSurfaceNamespace,
            commandPaletteHandoff: commandPaletteHandoff,
            siteControlPresentationChanged: {
                context.utilityPresentation.setSiteControlPresented($0)
            },
            siteControlContextMenuPresentationChanged: {
                context.utilityPresentation.setSiteControlContextMenuPresented($0)
            }
        )
        .modifier(SurfaceToneAppearance())
    }

    /// The search of the Space's Library, led by the Space's crest and ending
    /// with the switch between rows and tiles.
    private func librarySearch(_ surface: BrowserUtilitySurface, in space: SpaceModel) -> some View {
        BrowserUtilitySearchToolbar(
            surface: surface,
            searchText: context.utilitySearchText,
            filter: context.utilityFilter,
            morphNamespace: commandSurfaceNamespace,
            morph: .utilitySearch(spaceID: space.id),
            clearHistory: { context.confirmClearHistory(space) },
            space: space.identity,
            layout: $libraryLayout,
            focusRequest: context.utilityPresentation.searchFocusRequest,
            consumeFocusRequest: { request, surface in
                guard !context.spaceAccess.isLocked(space) else { return false }
                return context.utilityPresentation.consumeSearchFocusRequest(request, for: surface)
            }
        )
        // In the field's own ink, as the address field is.
        .modifier(SurfaceToneAppearance())
        .padding(.horizontal, BrowserSidebarMetrics.layerInset)
    }

    /// The strip under the window's buttons while the address bar is on top:
    /// the toggle beside them, while the sidebar is docked, and the Library
    /// at the far end.
    private func accessoryStrip(sidebarOnRight: Bool) -> some View {
        let metrics = context.capabilities.navigationControlMetrics
        return HStack(spacing: 0) {
            if isDocked {
                sidebarToggle
                    .padding(.leading, metrics.leadingAccessoryStart(besideWindowControls: !sidebarOnRight))
            }
            Spacer(minLength: 0)
            libraryButton
        }
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: metrics.controlSize))
        .padding(.trailing, metrics.trailingInset)
        .frame(height: BrowserChromeLayout.sidebarTitlebarHeight)
        .background { BrowserWindowTitleBarSurface() }
    }

    /// Hides the sidebar, or docks one floating over the page.
    private var sidebarToggle: some View {
        Button(
            String(localized: sidebarToggleAction.title),
            systemImage: BrowserDeviceAppearanceStore.shared.sidebarOnRight ? "sidebar.right" : "sidebar.left",
            action: toggleSidebar
        )
        .help(Text(sidebarToggleAction.title))
        .accessibilityIdentifier("browser-sidebar-toggle")
    }

    /// Opens or closes the shown Space's Library.
    private var libraryButton: some View {
        let space = selectedSpace
        let downloadCenter = context.pageAccess.downloadCenter
        return BrowserSidebarLibraryButton(
            isOpen: context.utilityPresentation.surface != nil,
            downloads: space.map { downloadCenter.items(for: $0.profileID) } ?? [],
            newDownloads: space.map { downloadCenter.unacknowledgedItems(for: $0.profileID) } ?? [],
            badgeColor: space?.settings.look.primaryColor.color ?? CrestBrandTheme.accent,
            toggle: context.utilityPresentation.toggleLibrary,
            open: context.utilityPresentation.present,
            recordFrame: context.utilityPresentation.recordTriggerFrame
        )
    }

    /// The Space the window shows, unless it is being deleted.
    private var selectedSpace: SpaceModel? {
        context.browser.shownSpace
    }
}
