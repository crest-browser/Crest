import SwiftUI
import UIKit

/// What one command does on iPhone and iPad, from the palette or a hardware
/// keyboard: whether the window and its page let it run and what it runs. A
/// command this list leaves out has no answer on the platform, such as another
/// kind of window, the Web Inspector or the share and export sheets, and the
/// palette never offers it.
@MainActor
struct MobileBrowserCommand {
    // MARK: - Static Variables

    static let newTab = MobileBrowserCommand(.newTab) { $0.openNewTab() }
    static let newPrivateWindow = MobileBrowserCommand(
        .newPrivateWindow,
        menuTitle: { $0?.isPrivateBrowsing == true ? "Leave Private Browsing" : "Private Browsing" },
        run: { $0.togglePrivateBrowsing() })
    static let openLocation = MobileBrowserCommand(.openLocation) { $0.openLocation() }
    static let closeTabOrWindow = MobileBrowserCommand(
        throughCore: .closeTabOrWindow, menuTitle: { _ in "Close Tab" },
        isEnabled: { context, _ in context.canDismissSelectedTab })
    static let back = MobileBrowserCommand(
        throughCore: .back, then: .keepsView, isEnabled: { context, _ in context.canGoBack })
    static let forward = MobileBrowserCommand(
        throughCore: .forward, then: .keepsView, isEnabled: { context, _ in context.canGoForward })
    static let reloadPage = MobileBrowserCommand(
        .reloadPage, isEnabled: { $0.hasActivePage }, run: { $0.reloadOrStop() })
    static let stopLoading = MobileBrowserCommand(.stopLoading, isEnabled: { $0.isLoading }, run: { $0.stopLoading() })
    static let reloadFromOrigin = MobileBrowserCommand(
        .reloadFromOrigin, isEnabled: { $0.hasActivePage }, run: { $0.reloadFromOrigin() })
    static let toggleSelectedTabPinned = MobileBrowserCommand(
        .toggleSelectedTabPinned, runsWhenRefused: true, isEnabled: { $0.hasSelectedTab },
        run: { $0.toggleSelectedTabPinned() })
    static let toggleSelectedTabSaved = MobileBrowserCommand(throughCore: .toggleSelectedTabSaved)
    static let duplicateTab = MobileBrowserCommand(throughCore: .duplicateTab)
    static let reopenClosedTab = MobileBrowserCommand(throughCore: .reopenClosedTab)
    static let clearOtherTabs = MobileBrowserCommand(throughCore: .clearOtherTabs)
    static let clearAllTabs = MobileBrowserCommand(throughCore: .clearAllTabs)
    static let archiveTab = MobileBrowserCommand(
        throughCore: .archiveTab, isEnabled: { context, _ in context.showsNothingOverTab })
    static let previousTab = MobileBrowserCommand(throughCore: .previousTab)
    static let nextTab = MobileBrowserCommand(throughCore: .nextTab)
    static let mostRecentTab = MobileBrowserCommand(throughCore: .mostRecentTab)
    static let mostRecentTabBackward = MobileBrowserCommand(throughCore: .mostRecentTabBackward)
    static let splitWithNextTab = MobileBrowserCommand(throughCore: .splitWithNextTab)
    static let focusNextSplitCard = MobileBrowserCommand(throughCore: .focusNextSplitCard, then: .showsCard)
    static let focusPreviousSplitCard = MobileBrowserCommand(throughCore: .focusPreviousSplitCard, then: .showsCard)
    static let removeTabFromSplit = MobileBrowserCommand(throughCore: .removeTabFromSplit)
    static let separateSplitTabs = MobileBrowserCommand(throughCore: .separateSplitTabs)
    static let moveSplitCardLeft = MobileBrowserCommand(
        throughCore: .moveSplitCardLeft, then: .keepsView,
        isEnabled: { context, _ in context.canMoveFocusedSplitCard(.left) })
    static let moveSplitCardRight = MobileBrowserCommand(
        throughCore: .moveSplitCardRight, then: .keepsView,
        isEnabled: { context, _ in context.canMoveFocusedSplitCard(.right) })
    static let previousSpace = MobileBrowserCommand(throughCore: .previousSpace, then: .showsSpace)
    static let nextSpace = MobileBrowserCommand(throughCore: .nextSpace, then: .showsSpace)
    /// Tabs and Spaces by number. A narrow window picks even the one it shows,
    /// which opens its page from the tab viewer.
    static let selectNumbered = MobileBrowserCommand(
        throughCore: .selectNumbered, then: .showsNumbered, runsWhenRefused: true,
        isEnabled: { $0.selection(of: $1) != nil })
    static let toggleReaderMode = MobileBrowserCommand(
        .toggleReaderMode, menuTitle: { $0?.readerModeActionTitle ?? "Show Reader" },
        isEnabled: { $0.canToggleReaderMode }, run: { $0.toggleReaderMode() })
    static let toggleContentBlocking = MobileBrowserCommand(
        .toggleContentBlocking, menuTitle: { $0?.contentBlockingActionTitle ?? "Content Blocking" },
        isEnabled: { $0.hasActivePage }, run: { $0.beginTogglingContentBlocking() })
    static let blockElement = MobileBrowserCommand(
        .blockElement, isEnabled: { $0.hasActivePage }, run: { $0.pickElementToBlock() })
    static let showBlockedElements = MobileBrowserCommand(
        .showBlockedElements, isEnabled: { $0.hasBlockedElements }, run: { $0.showBlockedElements() })
    static let findInPage = MobileBrowserCommand(
        .findInPage, isEnabled: { $0.hasActivePage }, run: { $0.presentFind() })
    static let zoomIn = MobileBrowserCommand(.zoomIn, isEnabled: { $0.hasActivePage }, run: { $0.zoomIn() })
    static let zoomOut = MobileBrowserCommand(.zoomOut, isEnabled: { $0.hasActivePage }, run: { $0.zoomOut() })
    static let actualSize = MobileBrowserCommand(.actualSize, isEnabled: { $0.hasActivePage }, run: { $0.resetZoom() })
    static let copyPageLink = MobileBrowserCommand(
        .copyPageLink, isEnabled: { $0.hasActivePage }, run: { $0.copyPageLink() })
    static let copyPageLinkAsMarkdown = MobileBrowserCommand(
        .copyPageLinkAsMarkdown, isEnabled: { $0.hasActivePage }, run: { $0.copyPageLinkAsMarkdown() })
    static let copyPageTitle = MobileBrowserCommand(
        .copyPageTitle, isEnabled: { $0.hasActivePage }, run: { $0.copyPageTitle() })
    static let openPageInPrivateWindow = MobileBrowserCommand(
        .openPageInPrivateWindow, menuTitle: { _ in "Open in Private Browsing" },
        isEnabled: { $0.hasActivePage && !$0.isPrivateBrowsing },
        run: { $0.openPageInPrivateBrowsing() })
    static let printPage = MobileBrowserCommand(.printPage, isEnabled: { $0.hasActivePage }, run: { $0.printPage() })
    static let clearSiteCookies = MobileBrowserCommand(
        .clearSiteCookies, isEnabled: { $0.showsSite }, run: { $0.beginClearingSiteData(.siteData) })
    static let clearSiteCache = MobileBrowserCommand(
        .clearSiteCache, isEnabled: { $0.showsSite }, run: { $0.beginClearingSiteData(.cache) })
    static let toggleSidebar = MobileBrowserCommand(.toggleSidebar) { $0.toggleSidebar() }
    static let collapseAllFolders = MobileBrowserCommand(
        throughCore: .collapseAllFolders, then: .keepsView, motion: .disclosure,
        isEnabled: { context, _ in context.canCollapseAllFolders })
    static let toggleTranslationToolbar = MobileBrowserCommand(
        .toggleTranslationToolbar, isOn: { $0.isTranslationToolbarVisible },
        isEnabled: { $0.canToggleTranslationToolbar },
        run: { context in
            context.setTranslationToolbarVisible(!context.isTranslationToolbarVisible)
        })
    static let showHistory = MobileBrowserCommand(.showHistory) { $0.presentHistory() }
    static let showArchive = MobileBrowserCommand(.showArchive) { $0.presentArchive() }
    static let showDownloads = MobileBrowserCommand(.showDownloads) { $0.presentDownloads() }

    /// The commands the platform runs, one for each kind.
    static let all = [
        newTab, newPrivateWindow, openLocation,
        closeTabOrWindow, back, forward, reloadPage, stopLoading, reloadFromOrigin, toggleSelectedTabPinned,
        toggleSelectedTabSaved, duplicateTab,
        reopenClosedTab, clearOtherTabs, clearAllTabs, archiveTab, previousTab, nextTab, mostRecentTab,
        mostRecentTabBackward,
        splitWithNextTab, focusNextSplitCard,
        focusPreviousSplitCard, removeTabFromSplit, separateSplitTabs, moveSplitCardLeft, moveSplitCardRight,
        previousSpace,
        nextSpace, selectNumbered, toggleReaderMode, toggleContentBlocking, blockElement, showBlockedElements,
        findInPage, zoomIn, zoomOut, actualSize,
        copyPageLink,
        copyPageLinkAsMarkdown, copyPageTitle, openPageInPrivateWindow, printPage, clearSiteCookies, clearSiteCache,
        toggleSidebar, collapseAllFolders,
        toggleTranslationToolbar,
        showHistory, showArchive,
        showDownloads,
    ]

    /// Each command by the kind it runs.
    private static let byKind = Dictionary(uniqueKeysWithValues: all.map { ($0.kind, $0) })

    /// The commands the menu runs itself, which the table leaves out: a new
    /// window opens with no window to run it in.
    private static let menuOwnKinds: Set<BrowserCommand.Kinds> = [.newWindow]

    // MARK: - Variables

    /// The kind of command this runs.
    let kind: BrowserCommand.Kinds

    /// What the hardware-keyboard menu calls it in a window, when that is not
    /// the core's own title; the menu calls on it with no window as well.
    let menuTitle: @MainActor (MobileBrowserCommandContext?) -> LocalizedStringResource?

    /// Whether what it shows or hides is showing, or nil for a command the
    /// menu never checks.
    let isOn: (@MainActor (MobileBrowserCommandContext) -> Bool)?

    /// Whether it runs even where the core does not allow it: so that the
    /// core's refusal tells the person why, or because picking what the window
    /// already shows still opens its page.
    let runsWhenRefused: Bool

    /// Whether a window can run it now, beyond what the core allows. Ask
    /// `MobileBrowserCommandContext.canPerform(_:)`, which joins the two.
    let isEnabled: @MainActor (MobileBrowserCommandContext, BrowserCommand) -> Bool

    /// Runs it in a window.
    let run: @MainActor (MobileBrowserCommandContext, BrowserCommand) -> Void

    // MARK: - Initializers

    /// A command the core runs, after which the window does what `followUp`
    /// says. What it changes in the sidebar moves with `motion`.
    private init(
        throughCore kind: BrowserCommand.Kinds,
        then followUp: MobileCommandFollowUp = .showsTab,
        motion: DesignMotion? = nil,
        menuTitle: @escaping @MainActor (MobileBrowserCommandContext?) -> LocalizedStringResource? = { _ in nil },
        runsWhenRefused: Bool = false,
        isEnabled: @escaping @MainActor (MobileBrowserCommandContext, BrowserCommand) -> Bool = { _, _ in true }
    ) {
        self.init(
            kind, menuTitle: menuTitle, runsWhenRefused: runsWhenRefused, isEnabled: isEnabled,
            run: { context, command in
                guard let motion else { return context.runInCore(command, followUp) }
                CrestMotion.perform(motion) { context.runInCore(command, followUp) }
            })
    }

    private init(
        _ kind: BrowserCommand.Kinds,
        menuTitle: @escaping @MainActor (MobileBrowserCommandContext?) -> LocalizedStringResource? = { _ in nil },
        isOn: (@MainActor (MobileBrowserCommandContext) -> Bool)? = nil,
        runsWhenRefused: Bool = false,
        isEnabled: @escaping @MainActor (MobileBrowserCommandContext) -> Bool = { _ in true },
        run: @escaping @MainActor (MobileBrowserCommandContext) -> Void
    ) {
        self.init(
            kind, menuTitle: menuTitle, isOn: isOn, runsWhenRefused: runsWhenRefused,
            isEnabled: { context, _ in isEnabled(context) }, run: { context, _ in run(context) })
    }

    private init(
        _ kind: BrowserCommand.Kinds,
        menuTitle: @escaping @MainActor (MobileBrowserCommandContext?) -> LocalizedStringResource? = { _ in nil },
        isOn: (@MainActor (MobileBrowserCommandContext) -> Bool)? = nil,
        runsWhenRefused: Bool = false,
        isEnabled: @escaping @MainActor (MobileBrowserCommandContext, BrowserCommand) -> Bool,
        run: @escaping @MainActor (MobileBrowserCommandContext, BrowserCommand) -> Void
    ) {
        self.kind = kind
        self.menuTitle = menuTitle
        self.isOn = isOn
        self.runsWhenRefused = runsWhenRefused
        self.isEnabled = isEnabled
        self.run = run
    }

    // MARK: - Actions - Lookup

    /// What `command` does on the platform, or nil for one it has no answer for.
    static func of(_ command: BrowserCommand) -> MobileBrowserCommand? {
        byKind[command.kind]
    }

    /// Whether the hardware-keyboard menu binds `command`'s keys, so a control
    /// that runs it can show them.
    static func bindsKeys(of command: BrowserCommand) -> Bool {
        of(command) != nil || menuOwnKinds.contains(command.kind)
    }
}
