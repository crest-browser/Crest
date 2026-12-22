import SwiftUI

/// The button that runs a piece's command, as each command draws its own
/// (``BrowserLayoutCommandDrawing``), some with more of their own: a page's
/// history behind Back and Forward, a local page's menu beside Reload, and
/// new files piling on Downloads and the Library. In the editor a button
/// draws its glyph where it stands, which does nothing of its own there, or
/// a picture of what it shows.
struct BrowserLayoutCommandRenderer: BrowserLayoutComponentRenderer, BrowserLayoutCommandDrawing {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    @Environment(\.browserWindowCommands) private var windowCommands
    /// The native view behind the Share button, which the share sheet comes
    /// out of.
    @State private var shareAnchor = BrowserLayoutAnchor()

    private var model: BrowserRootModel { slot.context.model }
    private var context: BrowserLayoutPieceContext { slot.context }
    private var kind: LayoutPieceKind { slot.piece.kind }
    private var form: BrowserLayoutPieceForm { slot.form }
    private var plate: CGSize { slot.plate }

    // MARK: - Actions - Presentation

    var body: some View {
        if let command = kind.command {
            command.button(drawnBy: self)
        }
    }

    /// `button` outside the editor, and in it the button's glyph where it
    /// stands, which does nothing of its own there.
    @ViewBuilder private func live<Button: View>(
        glyphSize: CGFloat? = nil, @ViewBuilder _ button: () -> Button
    ) -> some View {
        if context.isInEditor {
            controlPicture(glyphSize: glyphSize)
        } else {
            button()
        }
    }

    /// A control as the editor draws it: its glyph where the button stands,
    /// at `glyphSize` where its button draws it so, which does nothing of
    /// its own there.
    private func controlPicture(glyphSize: CGFloat?) -> some View {
        Label(String(localized: kind.title), systemImage: context.plan.symbol(of: kind))
            .labelStyle(.iconOnly)
            .font(glyphSize.map { .system(size: $0) })
            .foregroundStyle(.primary)
            .frame(width: plate.width, height: plate.height)
    }

    // MARK: - Actions - Commands

    /// Back, with the page's history behind it.
    func goBack() -> some View {
        live { historyControl(.back) }
    }

    /// Forward, with the page's history behind it.
    func goForward() -> some View {
        live { historyControl(.forward) }
    }

    /// Reload, or Stop while the page loads, with a local page's menu beside
    /// it. The editor draws its glyph as large as the button does.
    func reloadOrStop() -> some View {
        live(glyphSize: metrics.reloadSymbolPointSize) { reloadControl }
    }

    func toggleSidebar() -> some View {
        live { actionButton(.toggleSidebar).accessibilityIdentifier("browser-sidebar-toggle") }
    }

    /// The page's Site Controls, which the editor draws as it stands in for
    /// the address field.
    @ViewBuilder func showSiteControls() -> some View {
        if context.isInEditor {
            BrowserLayoutFieldStandIn(kind: kind, form: form)
        } else {
            siteControls
        }
    }

    func openNewTab() -> some View {
        live { actionButton(.openNewTab) }
    }

    /// The Library's button, which the editor draws as a picture of it, as
    /// does a page beside the shown one: the window's files pile on the shown
    /// page's alone.
    @ViewBuilder func toggleLibrary() -> some View {
        if context.isInEditor {
            BrowserLayoutLibraryPicture(context: context, controlSize: plate)
        } else if context.isBeside {
            libraryPicture(of: .library)
        } else {
            library
        }
    }

    func showSpaceManager() -> some View {
        live {
            BrowserSidebarSpaceManagerButton()
                .labelStyle(.iconOnly)
                .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
        }
    }

    @ViewBuilder func showDownloads() -> some View {
        if context.isBeside {
            libraryPicture(of: .downloads)
                .disabled(!model.showsUtilityPane(in: context.plan))
        } else {
            live { downloads }
        }
    }

    /// The button of `surface` as it shows now, still, with the new files it
    /// carries piled on it.
    private func libraryPicture(of surface: BrowserUtilitySurface) -> some View {
        BrowserLayoutLibraryPicture(
            context: context, controlSize: plate, surface: surface,
            carriesDownloads: context.plan.carriesNewFiles(slot.piece), form: form)
    }

    /// Share, whose sheet comes out of the button toward the window's
    /// middle.
    func sharePage() -> some View {
        live {
            actionButton(.sharePage, origin: shareAnchor)
                .background { BrowserLayoutAnchorHost(anchor: shareAnchor) }
        }
    }

    func copyLink() -> some View {
        live { actionButton(.copyLink) }
    }

    func showArchive() -> some View {
        live { actionButton(.showArchive) }
    }

    func showHistory() -> some View {
        live { actionButton(.showHistory) }
    }

    func listExtensions() -> some View {
        live { BrowserLayoutExtensionsButton(context: context, form: form, plate: plate) }
    }

    // MARK: - Actions - Controls

    /// What `command` does in this window, as its button and the More
    /// menu run it, opening what it opens out of `origin`.
    private func action(_ command: LayoutCommand, origin: BrowserLayoutAnchor? = nil) -> BrowserLayoutCommandAction {
        BrowserLayoutCommandAction(
            kind: kind, command: command, context: context, commands: windowCommands, origin: origin)
    }

    /// The button running `command` as its action says, marked while what
    /// it shows is showing.
    private func actionButton(_ command: LayoutCommand, origin: BrowserLayoutAnchor? = nil) -> some View {
        let action = action(command, origin: origin)
        return BrowserLayoutGlyphButton(title: action.title, symbol: action.symbol, slot: slot, action: action.perform)
            .symbolVariant(action.isOn ? .fill : .none)
            .disabled(!action.isEnabled)
    }

    private var navigationPort: BrowserSidebarNavigationPort {
        BrowserSidebarNavigationPort(
            pages: model.pages, browser: model.browser, showHistory: { model.chrome.presentUtility(.history) })
    }

    private var metrics: BrowserSidebarNavigationControlMetrics {
        BrowserInteractionCapabilities().navigationControlMetrics
    }

    private func historyControl(_ direction: BrowserSidebarNavigationControl) -> some View {
        BrowserSidebarNavigationHistoryControl(direction: direction, port: navigationPort, metrics: metrics)
            .labelStyle(.iconOnly)
            .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
    }

    /// Whether the shown page is a local one, whose reload offers a menu.
    private var isDeveloperMode: Bool {
        navigationPort.activeURL()?.isLocalDevelopmentAddress == true
    }

    private var reloadControl: some View {
        let port = navigationPort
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
                ? CGSize(width: max(0, plate.width - metrics.reloadMenuControlSize.width), height: plate.height)
                : plate,
            menuControlSize: metrics.reloadMenuControlSize,
            symbolPointSize: metrics.reloadSymbolPointSize
        )
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
    }

    /// The Site Controls of the page a site's request waits on, or else of the
    /// page the page commands act on, standing on their own so its prompts
    /// have a place wherever the address field stands, or with none.
    @ViewBuilder private var siteControls: some View {
        if context.isBeside, context.showsSite {
            // Beside the shown page they only draw, as nothing asks from
            // there.
            BrowserSiteControlTrigger(isPresented: .constant(false), blockedPopupNotice: nil)
        } else if !context.isBeside, let space = model.browser.shownSpace, let page = model.pages.promptPage,
            page.live.displayURL != nil,
            !model.browser.isDeleting(space.id)
        {
            BrowserSiteControlButton(
                configuration: BrowserSiteControlConfiguration(
                    page: page, space: space, selectedTabID: model.browser.selectedTabID(in: space.id),
                    presentationChanged: { model.chrome.utilityPresentation.setSiteControlPresented($0) },
                    contextMenuPresentationChanged: {
                        model.chrome.utilityPresentation.setSiteControlContextMenuPresented($0)
                    },
                    // In a bar that hides, the field asks instead, where
                    // one stands to.
                    presentsRequests: context.plan.siteRoute == nil || context.plan.asksFrom(slot.piece))
            )
            // A new page to ask for makes a new control, so the popover open
            // for one page never shows another's.
            .id(ObjectIdentifier(page))
            .waitingPromptHosts(of: model.pages)
        } else {
            Image(systemName: kind.symbol)
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
    }

    /// The Library's button, which new files pile on where the core says
    /// they do: unless the layout places Downloads, which takes them.
    private var library: some View {
        BrowserSidebarLibraryButton(
            context: context.sidebar, flyout: context.libraryFlyout,
            carriesDownloads: context.plan.carriesNewFiles(slot.piece), form: form
        )
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
    }

    /// The Downloads button, as the Library's: new files pile on it, and
    /// its pointer lists them.
    private var downloads: some View {
        BrowserSidebarLibraryButton(
            context: context.sidebar, flyout: context.libraryFlyout, surface: .downloads,
            carriesDownloads: context.plan.carriesNewFiles(slot.piece), form: form
        )
        .labelStyle(.iconOnly)
        .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
        .disabled(!model.showsUtilityPane(in: context.plan))
    }

    // MARK: - Actions - Outside a Piece

    /// The command, run from the menu as the button runs it.
    @ViewBuilder static func foldedItem(_ folded: BrowserLayoutFoldedPiece) -> some View {
        if let command = folded.kind.command {
            let action = BrowserLayoutCommandAction(
                kind: folded.kind, command: command, context: folded.context, commands: folded.commands)
            Button(action.title, systemImage: action.symbol, action: action.perform)
                .disabled(!action.isEnabled)
        }
    }
}
