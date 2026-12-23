import SwiftUI

/// The button that runs a piece's command, as the command says it draws
/// (``BrowserLayoutCommandDrawing``), some with more of their own: a page's
/// history behind Back and Forward, a local page's menu beside Reload, and
/// new files piling on Downloads and the Library. In the editor a button
/// draws its glyph where it stands, which does nothing of its own there, or
/// a picture of what it shows. One whose command a later Crest added keeps
/// its cell, empty.
struct BrowserLayoutCommandRenderer: BrowserLayoutComponentRenderer, BrowserLayoutCommandDrawing {
    // MARK: - Variables

    let slot: BrowserLayoutComponentSlot

    @Environment(\.browserWindowCommands) private var windowCommands
    /// The native view behind the Share button, which the share sheet comes
    /// out of.
    @State private var shareAnchor = BrowserLayoutAnchor()

    private var model: BrowserRootModel { slot.context.model }
    private var context: BrowserLayoutPieceContext { slot.context }
    private var part: BrowserLayoutPart { slot.piece.part }
    private var form: BrowserLayoutPieceForm { slot.form }
    private var plate: CGSize { slot.plate }

    // MARK: - Actions - Presentation

    var body: some View {
        if let command = part.command {
            command.drawn(by: self)
        } else if context.isInEditor {
            controlPicture(glyphSize: nil)
        } else {
            Color.clear.accessibilityHidden(true)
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
        Label(String(localized: part.title), systemImage: context.plan.symbol(of: part))
            .labelStyle(.iconOnly)
            .font(glyphSize.map { .system(size: $0) })
            .foregroundStyle(.primary)
            .frame(width: plate.width, height: plate.height)
    }

    // MARK: - Actions - Commands

    /// The command's glyph. Share's sheet comes out of the button toward the
    /// window's middle, and the Space manager's button is the sidebar's own.
    @ViewBuilder func plain(_ command: BrowserCommand) -> some View {
        live {
            if command == .showSpaces {
                BrowserSidebarSpaceManagerButton()
                    .labelStyle(.iconOnly)
                    .buttonStyle(CrestChromeButtonStyle(controlSize: plate))
            } else if command == .sharePage {
                actionButton(command, origin: shareAnchor)
                    .background { BrowserLayoutAnchorHost(anchor: shareAnchor) }
            } else if command == .toggleSidebar {
                actionButton(command).accessibilityIdentifier("browser-sidebar-toggle")
            } else {
                actionButton(command)
            }
        }
    }

    /// Back or Forward, with the page's history behind it.
    func historyStep(_ command: BrowserCommand) -> some View {
        live { historyControl(command == .forward ? .forward : .back) }
    }

    /// Reload, or Stop while the page loads, with a local page's menu beside
    /// it. The editor draws its glyph as large as the button does.
    func reload(_ command: BrowserCommand) -> some View {
        live(glyphSize: metrics.reloadSymbolPointSize) { reloadControl }
    }

    /// The page's Site Controls, which the editor draws as it stands in for
    /// the address field.
    @ViewBuilder func siteControls(_ command: BrowserCommand) -> some View {
        if context.isInEditor {
            BrowserLayoutFieldStandIn(part: part, form: form)
        } else {
            siteControls
        }
    }

    /// The Library's button, which the editor draws as a picture of it, as
    /// does a page beside the shown one: the window's files pile on the shown
    /// page's alone.
    @ViewBuilder func library(_ command: BrowserCommand) -> some View {
        if context.isInEditor {
            BrowserLayoutLibraryPicture(context: context, controlSize: plate)
        } else if context.isBeside {
            libraryPicture(of: .library)
        } else {
            library
        }
    }

    @ViewBuilder func downloads(_ command: BrowserCommand) -> some View {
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

    func extensions(_ command: BrowserCommand) -> some View {
        live { BrowserLayoutExtensionsButton(context: context, form: form, plate: plate) }
    }

    // MARK: - Actions - Controls

    /// The button running `command` as its action says, opening what it opens
    /// out of `origin`, marked while what it shows is showing.
    private func actionButton(_ command: BrowserCommand, origin: BrowserLayoutAnchor? = nil) -> some View {
        let action = BrowserLayoutCommandAction(
            command: command, context: context, commands: windowCommands, origin: origin)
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
            Image(systemName: part.symbol)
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
        if let command = folded.part.command {
            let action = BrowserLayoutCommandAction(
                command: command, context: folded.context, commands: folded.commands)
            Button(action.title, systemImage: action.symbol, action: action.perform)
                .disabled(!action.isEnabled)
        }
    }
}
