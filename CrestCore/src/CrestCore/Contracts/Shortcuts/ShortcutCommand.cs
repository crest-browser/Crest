using System.Globalization;

using CrestCore.Application;

using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

/// A browser command a person can reach from the menu bar, the launcher and
/// the shortcut settings list, and bind a key combination to.
///
/// A command carries everything that differs by command: its stored `Name`,
/// its section, its English title, search terms and symbol, its default keys
/// on each platform, which platform capability offers it, the engine
/// capability its whole feature needs, when a window and page can run it, what
/// performing it does, who answers its keys while a focused page uses them
/// too, and, for a numbered command, what it selects. Persisted shortcut
/// overrides are keyed by `Name`, so a name never changes. `All` is
/// append-only, and its order is the order the settings list shows within a
/// section. Each command sits in one group of one `ShortcutMenu`, which is
/// where the menu bar shows it.
public sealed class ShortcutCommand {
    #region Types

    /// Each platform performs a command with its own code until it adopts
    /// `PerformCommand`, so `BrowserMacCommand` still switches over the kind.
    /// Every numbered command selects what the core's numbered-selection rule
    /// says, so they share one kind.
    public enum Kinds {
        NewWindow,
        NewBlankWindow,
        NewTab,
        NewQuickWindow,
        NewPrivateWindow,
        CloseTabOrWindow,
        CloseWindow,
        OpenLocation,
        Back,
        Forward,
        ReloadPage,
        StopLoading,
        ReloadFromOrigin,
        ToggleSelectedTabPinned,
        DuplicateTab,
        ReopenClosedTab,
        ClearOtherTabs,
        ArchiveTab,
        PreviousTab,
        NextTab,
        MostRecentTab,
        SelectNumbered,
        PreviousSpace,
        NextSpace,
        ToggleReaderMode,
        ToggleContentBlocking,
        FindInPage,
        ZoomIn,
        ZoomOut,
        ActualSize,
        CopyPageLink,
        CopyPageLinkAsMarkdown,
        SharePage,
        ExportPDF,
        SaveWebArchive,
        PrintPage,
        ToggleSidebar,
        ShowHistory,
        ShowArchive,
        ShowDownloads,
        ShowWebInspector,
        SplitWithNextTab,
        FocusNextSplitCard,
        FocusPreviousSplitCard,
        RemoveTabFromSplit,
        SeparateSplitTabs,
        MoveSplitCardLeft,
        MoveSplitCardRight,
        ToggleDeveloperToolbar,
        ToggleTranslationToolbar,
        OpenFile,
        FindNext,
        FindPrevious,
        CapturePage,
        MostRecentTabBackward,
        ClearSiteCookies,
        ClearSiteCache,
        ToggleSelectedTabSaved,
        BlockElement,
        ShowBlockedElements,
        OpenNextExtension,
        ClearAllTabs,
        CollapseAllFolders,
        CopyPageTitle,
        ShowPageQRCode,
        OpenPageInPrivateWindow,
        ReturnToSavedAddress
    }

    #endregion

    #region Static Variables

    public static readonly ShortcutCommand NewWindow = new(Kinds.NewWindow, name: "newWindow", ShortcutSection.Everyday,
        title: "New Window", symbol: "macwindow.badge.plus", shortcuts: Everywhere(Character("n", Command)), paletteRest: 1,
        supportedOn: platform => platform.SupportsMultipleWindows, reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new OpenNormalWindow(run.ShownSpace?.Id, InitialUrl: null)));

    public static readonly ShortcutCommand NewBlankWindow = new(Kinds.NewBlankWindow, name: "newBlankWindow",
        ShortcutSection.Everyday, title: "New Blank Window", symbol: "macwindow.badge.plus",
        shortcuts: [new(DevicePlatform.Desktop, Character("n", Command | Option), YieldsToOverrides: true)],
        searchTerms: "temporary disposable unsynced window",
        supportedOn: platform => platform.SupportsBlankWindows,
        availableWhen: (facts, _) => facts.ShowsSpace && !facts.IsPrivate, reservedFromPages: true,
        perform: run => {
            if (run.ShownSpace is { } space && !run.IsPrivate && !run.IsShownSpaceLocked)
                run.Request(new OpenBlankWindow(space.Id));
        });

    public static readonly ShortcutCommand NewTab = new(Kinds.NewTab, name: "newTab", ShortcutSection.Everyday,
        title: "New Tab", symbol: "plus.square", shortcuts: Everywhere(Character("t", Command)), offersInPalette: false,
        reservedFromPages: true, managesPalette: true,
        perform: run => run.Request(new OpenNewTabPalette()));

    // The Mac moves the Quick Window one modifier up to make room for the blank window.
    public static readonly ShortcutCommand NewQuickWindow = new(Kinds.NewQuickWindow, name: "newQuickWindow",
        ShortcutSection.Everyday, title: "New Quick Window", symbol: "macwindow.badge.plus",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("n", Command | Option | Shift), YieldsToOverrides: true),
            new(DevicePlatform.Mobile, Character("n", Command | Option), YieldsToOverrides: false)
        ],
        searchTerms: "little arc quick lookup",
        supportedOn: platform => platform.SupportsQuickWindows,
        availableWhen: ShowingSpace, reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new OpenQuickWindow(run.ShownSpace?.Id, InitialUrl: null)));

    public static readonly ShortcutCommand NewPrivateWindow = new(Kinds.NewPrivateWindow, name: "newPrivateWindow",
        ShortcutSection.Everyday, title: "New Private Window", symbol: "eyeglasses",
        shortcuts: Everywhere(Character("n", Command | Shift)), searchTerms: "incognito private browsing",
        reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new OpenPrivateWindow(InitialUrl: null)));

    public static readonly ShortcutCommand CloseTabOrWindow = new(Kinds.CloseTabOrWindow, name: "closeTabOrWindow",
        ShortcutSection.Everyday, title: "Close Current Tab or Window", symbol: "xmark.square",
        shortcuts: Everywhere(Character("w", Command)), searchTerms: "close archive current tab window",
        reservedFromPages: true, managesPalette: true, runsWithoutWindow: true,
        perform: run => run.CloseTabOrWindow());

    public static readonly ShortcutCommand CloseWindow = new(Kinds.CloseWindow, name: "closeWindow", ShortcutSection.Everyday,
        title: "Close Window", symbol: "xmark.square", shortcuts: Everywhere(Character("w", Command | Shift)),
        reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new CloseHostWindow()));

    public static readonly ShortcutCommand OpenLocation = new(Kinds.OpenLocation, name: "openLocation",
        ShortcutSection.Everyday, title: "Open Location", symbol: "magnifyingglass",
        shortcuts: Everywhere(Character("l", Command)), searchTerms: "change current tab url address focus",
        offersInPalette: false, whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true, managesPalette: true,
        runsWithoutWindow: true,
        perform: run => run.Request(new OpenLocationPalette(run.ShownTab?.Url ?? run.CommandPage?.Live.Url)));

    // Windows goes back and forward with Alt and an arrow, as its browsers do.
    public static readonly ShortcutCommand Back = new(Kinds.Back, name: "back", ShortcutSection.Everyday, title: "Back",
        symbol: "chevron.left",
        shortcuts: ElseOnWindows(Character("[", Command), Special(ShortcutSpecialKey.LeftArrow, Option)),
        actsOnPage: true,
        perform: run => run.StepPageHistory(-1));

    public static readonly ShortcutCommand Forward = new(Kinds.Forward, name: "forward", ShortcutSection.Everyday,
        title: "Forward", symbol: "chevron.right",
        shortcuts: ElseOnWindows(Character("]", Command), Special(ShortcutSpecialKey.RightArrow, Option)),
        actsOnPage: true,
        perform: run => run.StepPageHistory(1));

    public static readonly ShortcutCommand ReloadPage = new(Kinds.ReloadPage, name: "reloadPage", ShortcutSection.Everyday,
        title: "Reload Page", symbol: "arrow.clockwise", shortcuts: Everywhere(Character("r", Command)),
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => {
            if (run.CommandPageId is { } pageId) run.Request(new ReloadHostPage(pageId));
        });

    public static readonly ShortcutCommand StopLoading = new(Kinds.StopLoading, name: "stopLoading", ShortcutSection.Everyday,
        title: "Stop Loading", symbol: "xmark.circle", shortcuts: Everywhere(Character(".", Command)),
        actsOnPage: true,
        perform: run => {
            if (run.CommandPage is { Live.IsLoading: true } page) run.Request(new StopHostPage(page.Id));
        });

    public static readonly ShortcutCommand ReloadFromOrigin = new(Kinds.ReloadFromOrigin, name: "reloadFromOrigin",
        ShortcutSection.Everyday, title: "Reload from Origin", symbol: "arrow.clockwise",
        shortcuts: Everywhere(Character("r", Command | Shift)), availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => {
            if (run.CommandPageId is { } pageId) run.Request(new ReloadHostPageFromOrigin(pageId));
        });

    public static readonly ShortcutCommand ToggleSelectedTabPinned = new(Kinds.ToggleSelectedTabPinned,
        name: "toggleSelectedTabPinned", ShortcutSection.Tabs, title: "Pin or Unpin Current Tab", symbol: "pin",
        shortcuts: Everywhere(Character("d", Command)), searchTerms: "favorite bookmark pin unpin",
        menuTitle: "Pin or Unpin Tab", availableWhen: (facts, _) => facts.ShownTab is not null,
        whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => {
            if (run.ShownSpace is { } space && run.ShownTab is { } tab)
                run.TryCommit(new TogglePin(run.WorkspaceId, space.Id, tab.Id), announcesRejection: true);
        });

    public static readonly ShortcutCommand DuplicateTab = new(Kinds.DuplicateTab, name: "duplicateTab", ShortcutSection.Tabs,
        title: "Duplicate Tab", symbol: "plus.square.on.square",
        availableWhen: (facts, _) => facts.ShownTab is { IsStartPage: false },
        perform: run => {
            if (run.WindowId is { } windowId && run.ShownSpace is { } space && run.ShownTab is { IsStartPage: false } tab)
                run.TryCommit(new DuplicateTab(run.WorkspaceId, windowId, space.Id, tab.Id, Placement: null, Shows: true));
        });

    public static readonly ShortcutCommand ReopenClosedTab = new(Kinds.ReopenClosedTab, name: "reopenClosedTab",
        ShortcutSection.Tabs, title: "Reopen Last Closed Tab", symbol: "arrow.uturn.backward",
        shortcuts: Everywhere(Character("t", Command | Shift)), menuTitle: "Reopen Closed Tab", paletteRest: 2,
        availableWhen: (facts, _) => facts.HasArchivedTabs, reservedFromPages: true,
        perform: run => {
            if (run.WindowId is { } windowId && run.ShownSpace is { } space)
                run.TryCommit(new ReopenClosedTab(run.WorkspaceId, windowId, space.Id));
        });

    // Clear keeps the tab the window shows. It is still stored under the name
    // it had when it cleared every open tab, since overrides are keyed by it.
    public static readonly ShortcutCommand ClearOtherTabs = new(Kinds.ClearOtherTabs, name: "clearUnpinnedTabs",
        ShortcutSection.Tabs, title: "Clear Other Tabs", symbol: "sparkles",
        shortcuts: Everywhere(Character("k", Command | Shift)), searchTerms: "clean archive unpinned open tabs",
        perform: run => {
            if (run.WindowId is { } windowId && run.ShownSpace is { } space)
                run.TryCommit(new ClearCurrentTabs(run.WorkspaceId, windowId, space.Id, run.NextId(), KeepsShownTab: true));
        });

    // The Mac gives ⌘E to opening extensions and moves archiving a modifier up.
    public static readonly ShortcutCommand ArchiveTab = new(Kinds.ArchiveTab, name: "archiveTab", ShortcutSection.Tabs,
        title: "Archive Tab", symbol: "archivebox",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("e", Command | Shift), YieldsToOverrides: true),
            new(DevicePlatform.Mobile, Character("e", Command), YieldsToOverrides: false),
            new(DevicePlatform.Windows, Character("e", Command | Shift), YieldsToOverrides: false)
        ],
        availableWhen: (facts, _) => facts.ShownTab is { IsStartPage: false } shown && !shown.Placement.IsDurable,
        perform: run => {
            if (run.WindowId is { } windowId && run.ShownSpace is { } space && run.ShownTab is { IsStartPage: false } tab
                && !tab.Placement.IsDurable) {
                run.TryCommit(new CloseTab(run.WorkspaceId, windowId, space.Id, tab.Id));
            }
        });

    // Windows' browsers move between tabs with Ctrl+PgUp and Ctrl+PgDn.
    public static readonly ShortcutCommand PreviousTab = new(Kinds.PreviousTab, name: "previousTab", ShortcutSection.Tabs,
        title: "Previous Tab", symbol: "chevron.up",
        shortcuts: ElseOnWindows(Special(ShortcutSpecialKey.UpArrow, Command | Option), Special(ShortcutSpecialKey.PageUp, Command)),
        searchTerms: "switch cycle tabs up down arrow", reservedFromPages: true,
        perform: run => {
            if (run.WindowId is { } windowId) run.CommitWindow(new ShowAdjacentTab(windowId, AdjacentDirection.Previous));
        });

    public static readonly ShortcutCommand NextTab = new(Kinds.NextTab, name: "nextTab", ShortcutSection.Tabs,
        title: "Next Tab", symbol: "chevron.down",
        shortcuts: ElseOnWindows(Special(ShortcutSpecialKey.DownArrow, Command | Option), Special(ShortcutSpecialKey.PageDown, Command)),
        searchTerms: "switch cycle tabs up down arrow", reservedFromPages: true,
        perform: run => {
            if (run.WindowId is { } windowId) run.CommitWindow(new ShowAdjacentTab(windowId, AdjacentDirection.Next));
        });

    // The Mac's ⌃Tab is Ctrl+Tab on Windows, whose Windows key and Tab is the system's.
    public static readonly ShortcutCommand MostRecentTab = new(Kinds.MostRecentTab, name: "mostRecentTab",
        ShortcutSection.Tabs, title: "Most Recent Tab", symbol: "arrow.left.arrow.right",
        shortcuts: ElseOnWindows(Special(ShortcutSpecialKey.Tab, Control), Special(ShortcutSpecialKey.Tab, Command)),
        searchTerms: "toggle recent switch tabs", reservedFromPages: true, recentTabDirection: AdjacentDirection.Next,
        perform: run => {
            if (run.WindowId is { } windowId) run.CommitWindow(new ShowMostRecentTab(windowId));
        });

    public static readonly ShortcutCommand MostRecentTabBackward = new(Kinds.MostRecentTabBackward,
        name: "mostRecentTabBackward", ShortcutSection.Tabs, title: "Most Recent Tab Backward",
        symbol: "arrow.left.arrow.right",
        shortcuts: [
            .. ApplePlatforms.Select(platform =>
                new ShortcutDefault(platform, Special(ShortcutSpecialKey.Tab, Control | Shift), YieldsToOverrides: true)),
            new(DevicePlatform.Windows, Special(ShortcutSpecialKey.Tab, Command | Shift), YieldsToOverrides: false)
        ],
        searchTerms: "toggle recent switch tabs oldest back", reservedFromPages: true,
        recentTabDirection: AdjacentDirection.Previous,
        perform: run => {
            if (run.WindowId is { } windowId) run.CommitWindow(new ShowLeastRecentTab(windowId));
        });

    public static readonly ShortcutCommand SelectTab1 = SelectingTab(name: "selectTab1", number: 1);
    public static readonly ShortcutCommand SelectTab2 = SelectingTab(name: "selectTab2", number: 2);
    public static readonly ShortcutCommand SelectTab3 = SelectingTab(name: "selectTab3", number: 3);
    public static readonly ShortcutCommand SelectTab4 = SelectingTab(name: "selectTab4", number: 4);
    public static readonly ShortcutCommand SelectTab5 = SelectingTab(name: "selectTab5", number: 5);
    public static readonly ShortcutCommand SelectTab6 = SelectingTab(name: "selectTab6", number: 6);
    public static readonly ShortcutCommand SelectTab7 = SelectingTab(name: "selectTab7", number: 7);
    public static readonly ShortcutCommand SelectTab8 = SelectingTab(name: "selectTab8", number: 8);
    public static readonly ShortcutCommand SelectTab9 = SelectingTab(name: "selectTab9", number: 9);

    public static readonly ShortcutCommand PreviousSpace = new(Kinds.PreviousSpace, name: "previousSpace",
        ShortcutSection.Spaces, title: "Previous Space", symbol: "chevron.up",
        shortcuts: Everywhere(Special(ShortcutSpecialKey.LeftArrow, Command | Option)),
        searchTerms: "switch cycle spaces left right arrow", whenPageUsesKeys: ShortcutPreference.PreferCrest,
        perform: run => {
            if (run.WindowId is { } windowId) run.CommitWindow(new ShowAdjacentSpace(windowId, AdjacentDirection.Previous));
        });

    public static readonly ShortcutCommand NextSpace = new(Kinds.NextSpace, name: "nextSpace", ShortcutSection.Spaces,
        title: "Next Space", symbol: "chevron.down",
        shortcuts: Everywhere(Special(ShortcutSpecialKey.RightArrow, Command | Option)),
        searchTerms: "switch cycle spaces left right arrow", whenPageUsesKeys: ShortcutPreference.PreferCrest,
        perform: run => {
            if (run.WindowId is { } windowId) run.CommitWindow(new ShowAdjacentSpace(windowId, AdjacentDirection.Next));
        });

    public static readonly ShortcutCommand SelectSpace1 = SelectingSpace(name: "selectSpace1", number: 1);
    public static readonly ShortcutCommand SelectSpace2 = SelectingSpace(name: "selectSpace2", number: 2);
    public static readonly ShortcutCommand SelectSpace3 = SelectingSpace(name: "selectSpace3", number: 3);
    public static readonly ShortcutCommand SelectSpace4 = SelectingSpace(name: "selectSpace4", number: 4);
    public static readonly ShortcutCommand SelectSpace5 = SelectingSpace(name: "selectSpace5", number: 5);
    public static readonly ShortcutCommand SelectSpace6 = SelectingSpace(name: "selectSpace6", number: 6);
    public static readonly ShortcutCommand SelectSpace7 = SelectingSpace(name: "selectSpace7", number: 7);
    public static readonly ShortcutCommand SelectSpace8 = SelectingSpace(name: "selectSpace8", number: 8);
    public static readonly ShortcutCommand SelectSpace9 = SelectingSpace(name: "selectSpace9", number: 9);

    public static readonly ShortcutCommand ToggleReaderMode = new(Kinds.ToggleReaderMode, name: "toggleReaderMode",
        ShortcutSection.Page, title: "Show or Hide Reader", symbol: "doc.plaintext", searchTerms: "reader reading mode",
        requiredCapability: EngineCapability.Reader, actsOnPage: true,
        availableWhen: (_, page) => page?.CanToggleReaderMode ?? true,
        perform: run => {
            if (run.ShownPage is { } page && run.HasDocument(page) && CommandExecution.EngineSupports(page, EngineCapability.Reader)
                && run.PageAllows(facts => facts.CanToggleReaderMode)) {
                run.Request(new ToggleReaderMode(page.Id));
            }
        });

    public static readonly ShortcutCommand ToggleContentBlocking = new(Kinds.ToggleContentBlocking,
        name: "toggleContentBlocking", ShortcutSection.Page, title: "Toggle Content Blocking", symbol: "shield",
        searchTerms: "ads trackers privacy protection", requiredCapability: EngineCapability.ContentBlocking,
        availableWhen: ShowingSpace, actsOnPage: true,
        perform: run => run.ToggleContentBlocking());

    public static readonly ShortcutCommand BlockElement = new(Kinds.BlockElement, name: "blockElement",
        ShortcutSection.Page, title: "Block Element", symbol: "eye.slash",
        searchTerms: "hide remove ads annoyance picker filter", requiredCapability: EngineCapability.ContentBlocking,
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => {
            if (run.CommandPage is { } page && CommandExecution.PageShowsSite(page) && run.ContentBlockingBlocksContent
                && CommandExecution.EngineSupports(page, EngineCapability.ContentBlocking)) {
                run.Request(new StartElementBlocking(page.Id));
            }
        });

    public static readonly ShortcutCommand ShowBlockedElements = new(Kinds.ShowBlockedElements,
        name: "showBlockedElements", ShortcutSection.Page, title: "Show Blocked Elements", symbol: "eye",
        searchTerms: "unhide restore undo picker filter", requiredCapability: EngineCapability.ContentBlocking,
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => run.ShowBlockedElements());

    public static readonly ShortcutCommand FindInPage = new(Kinds.FindInPage, name: "findInPage", ShortcutSection.Page,
        title: "Find in Page", symbol: "text.magnifyingglass", shortcuts: Everywhere(Character("f", Command)),
        whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        availableWhen: (_, page) => page is null || page.CanSearchUtility || page.HasDocument,
        perform: run => {
            if (run.PageAllows(facts => facts.CanSearchUtility, defaultWhenAbsent: false)) {
                run.Request(new PresentFindInPage(run.CommandPageId));
                return;
            }
            if (run.CommandPage is { } page && run.HasDocument(page) && CommandExecution.EngineSupports(page, EngineCapability.Find))
                run.Request(new PresentFindInPage(page.Id));
        });

    // Windows keyboards type + with Shift, so Windows zooms in on Ctrl and =, as its browsers do.
    public static readonly ShortcutCommand ZoomIn = new(Kinds.ZoomIn, name: "zoomIn", ShortcutSection.Page, title: "Zoom In",
        symbol: "plus.magnifyingglass", shortcuts: ElseOnWindows(Character("+", Command), Character("=", Command)),
        actsOnPage: true,
        availableWhen: (_, page) => page is null || (page.HasDocument && !page.HasDeveloperViewport),
        perform: run => run.StepZoom(PageZoomStep.In));

    public static readonly ShortcutCommand ZoomOut = new(Kinds.ZoomOut, name: "zoomOut", ShortcutSection.Page,
        title: "Zoom Out", symbol: "minus.magnifyingglass", shortcuts: Everywhere(Character("-", Command)),
        actsOnPage: true,
        availableWhen: (_, page) => page is null || (page.HasDocument && !page.HasDeveloperViewport),
        perform: run => run.StepZoom(PageZoomStep.Out));

    public static readonly ShortcutCommand ActualSize = new(Kinds.ActualSize, name: "actualSize", ShortcutSection.Page,
        title: "Actual Size", symbol: "1.magnifyingglass", shortcuts: Everywhere(Character("0", Command)),
        searchTerms: "reset zoom zero", actsOnPage: true,
        availableWhen: (_, page) => page is null || (page.HasDocument && !page.HasDeveloperViewport),
        perform: run => run.StepZoom(PageZoomStep.Reset));

    public static readonly ShortcutCommand CopyPageLink = new(Kinds.CopyPageLink, name: "copyPageLink", ShortcutSection.Page,
        title: "Copy Page Link", symbol: "link", shortcuts: Everywhere(Character("c", Command | Shift)),
        searchTerms: "copy url address clipboard", whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CopyLinkOfCommandPage() is var (_, link)) run.Request(new CopyLinkUrls([link]));
        });

    public static readonly ShortcutCommand CopyPageLinkAsMarkdown = new(Kinds.CopyPageLinkAsMarkdown,
        name: "copyPageLinkAsMarkdown", ShortcutSection.Page, title: "Copy Page Link as Markdown", symbol: "link",
        shortcuts: ElseOnWindows(Character("c", Command | Option | Shift), windows: null),
        searchTerms: "copy url address markdown clipboard", whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CopyLinkOfCommandPage() is var (_, link)) run.Request(new CopyLinkMarkdown(link));
        });

    public static readonly ShortcutCommand SharePage = new(Kinds.SharePage, name: "sharePage", ShortcutSection.Page,
        title: "Share Page", symbol: "square.and.arrow.up", menuTitle: "Share…",
        supportedOn: platform => platform.SupportsSystemShare, actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CopyLinkOfCommandPage() is var (pageId, link)) run.Request(new ShareHostPage(pageId, link));
        });

    public static readonly ShortcutCommand ExportPDF = new(Kinds.ExportPDF, name: "exportPDF", ShortcutSection.Page,
        title: "Export as PDF", symbol: "square.and.arrow.down", menuTitle: "Export as PDF…", actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CommandPage is { } page && run.HasDocument(page) && CommandExecution.EngineSupports(page, EngineCapability.Pdf))
                run.Request(new ExportPageAsPdf(page.Id));
        });

    public static readonly ShortcutCommand SaveWebArchive = new(Kinds.SaveWebArchive, name: "saveWebArchive",
        ShortcutSection.Page, title: "Save Web Archive", symbol: "square.and.arrow.down", menuTitle: "Save Web Archive…",
        actsOnPage: true, availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CommandPage is { } page && run.HasDocument(page)
                && CommandExecution.EngineSupports(page, EngineCapability.WebArchive)) {
                run.Request(new SavePageAsWebArchive(page.Id));
            }
        });

    public static readonly ShortcutCommand PrintPage = new(Kinds.PrintPage, name: "printPage", ShortcutSection.Page,
        title: "Print Page", symbol: "printer", shortcuts: Everywhere(Character("p", Command)), menuTitle: "Print…",
        whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.CommandPage is { } page && run.HasDocument(page) && CommandExecution.EngineSupports(page, EngineCapability.Print))
                run.Request(new PrintHostPage(page.Id));
        });

    public static readonly ShortcutCommand ToggleSidebar = new(Kinds.ToggleSidebar, name: "toggleSidebar",
        ShortcutSection.View, title: "Show or Hide Sidebar", symbol: "sidebar.leading",
        shortcuts: Everywhere(Character("s", Command)), menuTitle: "Toggle Sidebar", paletteRest: 5,
        whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => run.Request(new ToggleSidebar()));

    // Ctrl+Y is Redo on Windows, which shows history on Ctrl+H.
    public static readonly ShortcutCommand ShowHistory = new(Kinds.ShowHistory, name: "showHistory", ShortcutSection.View,
        title: "Show History", symbol: "clock", shortcuts: ElseOnWindows(Character("y", Command), Character("h", Command)),
        searchTerms: "visited pages history", paletteRest: 3, whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => run.Request(new ToggleUtility(UtilitySurface.History)));

    public static readonly ShortcutCommand ShowArchive = new(Kinds.ShowArchive, name: "showArchive", ShortcutSection.View,
        title: "Show Archive", symbol: "archivebox", searchTerms: "closed tabs archive", availableWhen: ShowingSpace,
        perform: run => run.Request(new ToggleUtility(UtilitySurface.Archive)));

    public static readonly ShortcutCommand ShowDownloads = new(Kinds.ShowDownloads, name: "showDownloads",
        ShortcutSection.View, title: "Show Downloads", symbol: "arrow.down.circle",
        shortcuts: ElseOnWindows(Character("j", Command | Shift), Character("j", Command)),
        searchTerms: "download files transfers", paletteRest: 4, whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => {
            if (run.SupportsEngineCapability(EngineCapability.Downloads))
                run.Request(new ToggleUtility(UtilitySurface.Downloads));
        });

    // The stored name is the one this command shipped with. Windows inspects
    // pages with F12, as its browsers do.
    public static readonly ShortcutCommand ShowWebInspector = new(Kinds.ShowWebInspector, name: "webInspectorInstructions",
        ShortcutSection.View, title: "Show Web Inspector", symbol: "hammer",
        shortcuts: ElseOnWindows(Character("i", Command | Option), Special(ShortcutSpecialKey.F12, ShortcutModifiers.None)),
        searchTerms: "developer tools inspect element webkit safari", whenPageUsesKeys: ShortcutPreference.UseBoth,
        supportedOn: platform => platform.SupportsDeveloperTools, actsOnPage: true,
        availableWhen: (_, page) => page?.HasDocument ?? true,
        perform: run => {
            if (run.ShownPage is { } page && run.HasDocument(page)
                && CommandExecution.EngineSupports(page, EngineCapability.Inspector)) {
                run.Request(new ShowWebInspector(page.Id));
            }
        });

    public static readonly ShortcutCommand SplitWithNextTab = new(Kinds.SplitWithNextTab, name: "splitWithNextTab",
        ShortcutSection.Tabs, title: "Split With Next Tab", symbol: "rectangle.split.2x1",
        searchTerms: "split view cards side by side columns",
        supportedOn: platform => platform.SupportsSplitView,
        availableWhen: (facts, _) => facts.HasSplitCandidate,
        perform: run => run.SplitWithNextTab());

    // ⌃⌘←/→ is the one arrow pair left free: ⌥⌘←/→ switch Spaces and ⌥⌘↑/↓ tabs.
    // Splitting a single card stays menu-only because ⌘⇧+ collides with
    // zoom and ⌘W already closes the focused card. On Windows the same keys
    // move between virtual desktops, so the cards there wait for keys a
    // person chooses.
    public static readonly ShortcutCommand FocusNextSplitCard = new(Kinds.FocusNextSplitCard, name: "focusNextSplitCard",
        ShortcutSection.Tabs, title: "Focus Next Split Card", symbol: "rectangle.righthalf.filled",
        shortcuts: ElseOnWindows(Special(ShortcutSpecialKey.RightArrow, Control | Command), windows: null),
        searchTerms: "split view cards focus cycle left right arrow",
        supportedOn: platform => platform.SupportsSplitView,
        availableWhen: ShowingSplit, whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => run.FocusAdjacentSplitCard(AdjacentDirection.Next));

    public static readonly ShortcutCommand FocusPreviousSplitCard = new(Kinds.FocusPreviousSplitCard,
        name: "focusPreviousSplitCard", ShortcutSection.Tabs, title: "Focus Previous Split Card",
        symbol: "rectangle.lefthalf.filled",
        shortcuts: ElseOnWindows(Special(ShortcutSpecialKey.LeftArrow, Control | Command), windows: null),
        searchTerms: "split view cards focus cycle left right arrow",
        supportedOn: platform => platform.SupportsSplitView,
        availableWhen: ShowingSplit, whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => run.FocusAdjacentSplitCard(AdjacentDirection.Previous));

    public static readonly ShortcutCommand RemoveTabFromSplit = new(Kinds.RemoveTabFromSplit, name: "removeTabFromSplit",
        ShortcutSection.Tabs, title: "Remove Tab From Split", symbol: "minus.rectangle",
        searchTerms: "split view card remove leave unsplit",
        supportedOn: platform => platform.SupportsSplitView,
        availableWhen: ShowingSplit,
        perform: run => {
            if (run.ShownSpace is { } space && run.ShownTab is { } tab)
                run.TryCommit(new LeaveSplit(run.WorkspaceId, space.Id, tab.Id));
        });

    public static readonly ShortcutCommand SeparateSplitTabs = new(Kinds.SeparateSplitTabs, name: "separateSplitTabs",
        ShortcutSection.Tabs, title: "Separate All Tabs", symbol: "rectangle.split.2x1.slash",
        shortcuts: ElseOnWindows(Character("u", Command | Option), windows: null),
        searchTerms: "split view break up unsplit separate cards",
        supportedOn: platform => platform.SupportsSplitView,
        availableWhen: ShowingSplit, whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => {
            if (run.ShownSpace is { } space && run.ShownTab is { SplitGroupId: { } groupId })
                run.TryCommit(new DissolveSplit(run.WorkspaceId, space.Id, groupId));
        });

    // A fixed-direction arrow, not a mirroring backward or forward one: the
    // command names a side of the screen, and it still names that side in a
    // right-to-left layout. ⇧⌘←/→ shadows extend-selection only while a split
    // is on screen; the menu items carrying it are disabled otherwise. Which
    // way a card can move depends on the layout's direction, which the shell
    // passes in `CommandContext.LayoutDirection`.
    public static readonly ShortcutCommand MoveSplitCardLeft = new(Kinds.MoveSplitCardLeft, name: "moveSplitCardLeft",
        ShortcutSection.Tabs, title: "Move Split Card Left", symbol: "arrow.left.square",
        shortcuts: Everywhere(Special(ShortcutSpecialKey.LeftArrow, Command | Shift)),
        searchTerms: "split view cards move reorder rearrange left right arrow",
        supportedOn: platform => platform.SupportsSplitView, availableWhen: ShowingSplit,
        perform: run => run.MoveFocusedSplitCard(run.LayoutDirection.LeftOffset));

    public static readonly ShortcutCommand MoveSplitCardRight = new(Kinds.MoveSplitCardRight, name: "moveSplitCardRight",
        ShortcutSection.Tabs, title: "Move Split Card Right", symbol: "arrow.right.square",
        shortcuts: Everywhere(Special(ShortcutSpecialKey.RightArrow, Command | Shift)),
        searchTerms: "split view cards move reorder rearrange left right arrow",
        supportedOn: platform => platform.SupportsSplitView, availableWhen: ShowingSplit,
        perform: run => run.MoveFocusedSplitCard(run.LayoutDirection.RightOffset));

    public static readonly ShortcutCommand ToggleDeveloperToolbar = new(Kinds.ToggleDeveloperToolbar,
        name: "toggleDeveloperToolbar", ShortcutSection.View, title: "Show or Hide Developer Toolbar",
        symbol: "macbook.and.iphone", shortcuts: ElseOnWindows(Character("i", Command | Shift), Character("m", Command | Shift)),
        searchTerms: "developer toolbar viewport preview responsive custom size", menuTitle: "Show Developer Toolbar",
        whenPageUsesKeys: ShortcutPreference.UseBoth,
        supportedOn: platform => platform.SupportsDeveloperTools,
        perform: run => {
            if (run.ShownPage is not null) run.Request(new ToggleDeveloperToolbar());
        });

    public static readonly ShortcutCommand ToggleTranslationToolbar = new(Kinds.ToggleTranslationToolbar,
        name: "toggleTranslationToolbar", ShortcutSection.View, title: "Show or Hide Translation Toolbar", symbol: "translate",
        shortcuts: Everywhere(Character("l", Command | Shift)), searchTerms: "translate translation language toolbar show hide",
        menuTitle: "Show Translation Toolbar", requiredCapability: EngineCapability.Translation,
        whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        availableWhen: (_, page) => page is null || (page.HasDocument && !page.IsReaderModeActive),
        perform: run => {
            if (run.ShownPage is { } page && run.HasDocument(page)
                && CommandExecution.EngineSupports(page, EngineCapability.Translation)
                && run.PageAllows(facts => !facts.IsReaderModeActive)) {
                run.Request(new ToggleTranslationToolbar());
            }
        });

    public static readonly ShortcutCommand OpenFile = new(Kinds.OpenFile, name: "openFile", ShortcutSection.Everyday,
        title: "Open File", symbol: "folder", searchTerms: "open local file document html pdf archive webarchive mhtml",
        menuTitle: "Open File…", availableWhen: ShowingSpace,
        perform: run => {
            if (run.ShownSpace is not null && run.SupportsEngineCapability(EngineCapability.LocalFiles))
                run.Request(new OpenLocalFile());
        });

    // The Mac steps through matches from its menus, and Windows with F3, as its
    // browsers do; iPad has neither. The Mac's came after people could
    // customize, so they yield to keys someone already chose.
    public static readonly ShortcutCommand FindNext = new(Kinds.FindNext, name: "findNext", ShortcutSection.Page,
        title: "Find Next", symbol: "chevron.down", searchTerms: "next match search again",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("g", Command), YieldsToOverrides: true),
            new(DevicePlatform.Windows, Special(ShortcutSpecialKey.F3, ShortcutModifiers.None), YieldsToOverrides: false)
        ],
        availableWhen: (facts, page) => ShowingWebPage(facts, page) && (page?.CanFindAgain ?? true),
        actsOnPage: true, waitsInPaletteUntilAvailable: true,
        perform: run => {
            if (run.CommandPage is { } page && run.HasDocument(page) && CommandExecution.EngineSupports(page, EngineCapability.Find)
                && run.PageAllows(facts => facts.CanFindAgain)) {
                run.Request(new FindNextInPage(page.Id));
            }
        });

    public static readonly ShortcutCommand FindPrevious = new(Kinds.FindPrevious, name: "findPrevious", ShortcutSection.Page,
        title: "Find Previous", symbol: "chevron.up", searchTerms: "previous match search again back",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("g", Command | Shift), YieldsToOverrides: true),
            new(DevicePlatform.Windows, Special(ShortcutSpecialKey.F3, Shift), YieldsToOverrides: false)
        ],
        availableWhen: (facts, page) => ShowingWebPage(facts, page) && (page?.CanFindAgain ?? true),
        actsOnPage: true, waitsInPaletteUntilAvailable: true,
        perform: run => {
            if (run.CommandPage is { } page && run.HasDocument(page) && CommandExecution.EngineSupports(page, EngineCapability.Find)
                && run.PageAllows(facts => facts.CanFindAgain)) {
                run.Request(new FindPreviousInPage(page.Id));
            }
        });

    // Windows captures a page on Ctrl+Shift+S, the key Windows uses for it.
    public static readonly ShortcutCommand CapturePage = new(Kinds.CapturePage, name: "capturePage", ShortcutSection.Page,
        title: "Capture Page", symbol: "camera", searchTerms: "screenshot snapshot region selection image clipboard",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("2", Command | Shift), YieldsToOverrides: true),
            new(DevicePlatform.Windows, Character("s", Command | Shift), YieldsToOverrides: false)
        ],
        requiredCapability: EngineCapability.ViewportCapture,
        supportedOn: platform => platform.SupportsPageCapture,
        availableWhen: (facts, page) => ShowingWebPage(facts, page) && (page?.CanCapture ?? true),
        whenPageUsesKeys: ShortcutPreference.UseBoth, actsOnPage: true,
        perform: run => {
            if (run.CommandPage is { } page && run.HasDocument(page)
                && CommandExecution.EngineSupports(page, EngineCapability.ViewportCapture)
                && run.PageAllows(facts => facts.CanCapture)) {
                run.Request(new TogglePageCapture(page.Id));
            }
        });

    public static readonly ShortcutCommand ClearSiteCookies = new(Kinds.ClearSiteCookies, name: "clearSiteCookies",
        ShortcutSection.Page, title: "Clear Cookies for This Site", symbol: "person.crop.circle.badge.xmark",
        searchTerms: "site data storage local session indexeddb service workers sign out delete remove",
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => run.ClearCommandPageSiteData(BrowsingDataCategory.SiteData));

    public static readonly ShortcutCommand ClearSiteCache = new(Kinds.ClearSiteCache, name: "clearSiteCache",
        ShortcutSection.Page, title: "Clear Cache for This Site", symbol: "trash",
        searchTerms: "cached images files empty delete remove",
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => run.ClearCommandPageSiteData(BrowsingDataCategory.Cache));

    // It came after people could customize, so it waits for the keys a person chooses.
    public static readonly ShortcutCommand ToggleSelectedTabSaved = new(Kinds.ToggleSelectedTabSaved,
        name: "toggleSelectedTabSaved", ShortcutSection.Tabs, title: "Save or Unsave Current Tab", symbol: "bookmark",
        searchTerms: "saved tabs keep bookmark unsave current", menuTitle: "Save or Unsave Tab",
        availableWhen: (facts, _) => facts.ShownTab is { IsStartPage: false },
        whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => run.ToggleSelectedTabSaved());

    // Each press opens the next extension's popup, the pinned ones from left to
    // right and then the others, and the press after the last closes it. It
    // came after people could customize, so it yields to keys someone chose.
    public static readonly ShortcutCommand OpenNextExtension = new(Kinds.OpenNextExtension, name: "openNextExtension",
        ShortcutSection.Page, title: "Open Next Extension", symbol: "puzzlepiece.extension",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("e", Command), YieldsToOverrides: true),
            new(DevicePlatform.Windows, Character("e", Command), YieldsToOverrides: false)
        ],
        searchTerms: "extensions popup menu cycle pinned toolbar", requiredCapability: EngineCapability.Extensions,
        availableWhen: (facts, page) => ShowingSpace(facts, page) && (page?.CanOpenNextExtension ?? true),
        actsOnPage: true, runsWithoutWindow: true,
        perform: run => {
            if (!run.IsShownSpaceLocked && run.PageAllows(facts => facts.CanOpenNextExtension))
                run.Request(new OpenNextExtension());
        });

    // Clear with Option: it archives the shown tab too. It came after people
    // could customize, so it yields to keys someone already chose.
    public static readonly ShortcutCommand ClearAllTabs = new(Kinds.ClearAllTabs, name: "clearAllTabs", ShortcutSection.Tabs,
        title: "Clear All Tabs", symbol: "sparkles",
        shortcuts: [.. DevicePlatform.All.Select(platform =>
            new ShortcutDefault(platform, Character("k", Command | Shift | Option), YieldsToOverrides: true))],
        searchTerms: "clean archive unpinned open tabs every current", optionAlternate: true,
        perform: run => {
            if (run.WindowId is { } windowId && run.ShownSpace is { } space)
                run.TryCommit(new ClearCurrentTabs(run.WorkspaceId, windowId, space.Id, run.NextId(), KeepsShownTab: false));
        });

    // Closes every open folder of the shown Space, however deep. It came after
    // people could customize, so it waits for the keys a person chooses.
    public static readonly ShortcutCommand CollapseAllFolders = new(Kinds.CollapseAllFolders, name: "collapseAllFolders",
        ShortcutSection.View, title: "Collapse All Folders", symbol: "rectangle.compress.vertical",
        searchTerms: "close fold folders sidebar tidy", availableWhen: (facts, _) => facts.HasOpenFolder,
        perform: run => {
            if (run.ShownSpace is { } space) run.TryCommit(new CollapseAllFolders(run.WorkspaceId, space.Id));
        });

    // Copies the page's title as it reads in the tab, without its address.
    public static readonly ShortcutCommand CopyPageTitle = new(Kinds.CopyPageTitle, name: "copyPageTitle", ShortcutSection.Page,
        title: "Copy Page Title", symbol: "textformat", searchTerms: "copy title name heading clipboard",
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => {
            if (run.CommandPage is { Live.Title: { Length: > 0 } title }) run.Request(new CopyPlainText(title));
        });

    // Shows the page's address as a code another device's camera reads, in
    // Site Controls.
    public static readonly ShortcutCommand ShowPageQRCode = new(Kinds.ShowPageQRCode, name: "showPageQRCode", ShortcutSection.Page,
        title: "Show QR Code", symbol: "qrcode", searchTerms: "qr code scan camera phone send link address",
        availableWhen: ShowingWebPage, actsOnPage: true,
        perform: run => {
            if (run.CopyLinkOfCommandPage() is var (pageId, link)) run.Request(new ShowPageQrCode(pageId, link));
        });

    // Opens the page's address in private browsing, which keeps nothing of
    // the visit. A private window has nowhere more private to send it.
    public static readonly ShortcutCommand OpenPageInPrivateWindow = new(Kinds.OpenPageInPrivateWindow,
        name: "openPageInPrivateWindow", ShortcutSection.Page, title: "Open Page in Private Window", symbol: "eyeglasses",
        searchTerms: "incognito private browsing open again",
        availableWhen: (facts, page) => ShowingWebPage(facts, page) && !facts.IsPrivate, actsOnPage: true,
        perform: run => {
            if (!run.IsPrivate && run.CommandPage is { } page && run.HasDocument(page)
                && CommandExecution.DocumentAddressOf(page) is { } url) {
                run.Request(new OpenPrivateWindow(url));
            }
        });

    // A pinned or saved tab that has wandered goes back to its saved address,
    // as the sidebar's Return to Saved URL does. Pages report navigations
    // without republishing the window, so the platform checks the live tab.
    // It came after people could customize, so it waits for the keys a person
    // chooses.
    public static readonly ShortcutCommand ReturnToSavedAddress = new(Kinds.ReturnToSavedAddress,
        name: "returnToSavedAddress", ShortcutSection.Tabs, title: "Return to Saved URL", symbol: "arrow.uturn.backward",
        searchTerms: "reset tab original pinned saved home address",
        availableWhen: (facts, _) => facts.ShownTab is { SavedAddress: not null },
        whenPageUsesKeys: ShortcutPreference.UseBoth, waitsInPaletteUntilAvailable: true,
        perform: run => run.ReturnSelectedTabToSavedAddress());

    public static IReadOnlyList<ShortcutCommand> All { get; } = [
        NewWindow, NewBlankWindow, NewTab, NewQuickWindow, NewPrivateWindow, CloseTabOrWindow, CloseWindow, OpenLocation, Back,
        Forward, ReloadPage, StopLoading, ReloadFromOrigin, ToggleSelectedTabPinned, DuplicateTab, ReopenClosedTab,
        ClearOtherTabs, ArchiveTab, PreviousTab, NextTab, MostRecentTab, SelectTab1, SelectTab2, SelectTab3, SelectTab4,
        SelectTab5, SelectTab6, SelectTab7, SelectTab8, SelectTab9, PreviousSpace, NextSpace, SelectSpace1, SelectSpace2,
        SelectSpace3, SelectSpace4, SelectSpace5, SelectSpace6, SelectSpace7, SelectSpace8, SelectSpace9, ToggleReaderMode,
        ToggleContentBlocking, BlockElement, ShowBlockedElements, FindInPage, ZoomIn, ZoomOut, ActualSize, CopyPageLink, CopyPageLinkAsMarkdown, SharePage,
        ExportPDF, SaveWebArchive, PrintPage, ToggleSidebar, ShowHistory, ShowArchive, ShowDownloads, ShowWebInspector,
        SplitWithNextTab, FocusNextSplitCard, FocusPreviousSplitCard, RemoveTabFromSplit, SeparateSplitTabs,
        MoveSplitCardLeft, MoveSplitCardRight, ToggleDeveloperToolbar, ToggleTranslationToolbar, OpenFile, FindNext,
        FindPrevious, CapturePage, MostRecentTabBackward, ClearSiteCookies, ClearSiteCache, ToggleSelectedTabSaved,
        OpenNextExtension, ClearAllTabs, CollapseAllFolders, CopyPageTitle, ShowPageQRCode, OpenPageInPrivateWindow,
        ReturnToSavedAddress
    ];

    #endregion

    #region Variables

    public Kinds Kind { get; }

    /// The spelling the device store keys the person's choice for the command by.
    public string Name { get; }

    public ShortcutSection Section { get; }

    /// What the settings list, the launcher and the menu bar call the command.
    /// A numbered command's title carries its number.
    [Localized(Argument = nameof(Number))]
    public string Title { get; }

    /// More words a search for the command should match, beyond its title and
    /// section.
    [Localized]
    public string? SearchTerms { get; }

    /// The menu bar's label when it differs from the title, such as one that
    /// ends in an ellipsis because the command asks for more.
    [Localized]
    public string? MenuTitle { get; }

    /// The SF Symbol shown beside the command.
    public string Symbol { get; }

    /// The engine capability the command's whole feature depends on. An engine
    /// without it never offers the command. Document actions an active page may
    /// lack, such as printing, stay offered and are dimmed by the page instead.
    public EngineCapability? RequiredCapability { get; }

    /// What a numbered command selects from, and the position it selects,
    /// counting from one. Both are null for every other command.
    public NumberedSelectionTarget? Selects { get; }

    public int? Number { get; }

    /// The default keys on each platform that has one.
    public IReadOnlyList<ShortcutDefault> DefaultShortcuts { get; }

    /// Where the command stands among the actions the palette offers before
    /// anything is typed, counting from one, or null when it waits to be typed.
    public int? PaletteRest { get; }

    /// The palette offers the command, in catalog order, wherever the
    /// platform performs it. The commands that open the palette itself leave
    /// it out, and so do the numbered ones: they are chords rather than
    /// something anyone searches for by name, and the palette lists the tabs
    /// themselves.
    public bool OffersInPalette { get; }

    /// Whether a menu that folds alternates shows the command in place of the
    /// one before it in its group while Option is held. Its keys are that
    /// command's with Option added, unless a person chose others.
    public bool IsOptionAlternate { get; }

    /// Whether the command always runs before a page with focus sees its keys,
    /// whatever a person prefers. Opening, closing and switching tabs and
    /// windows stay the browser's, as in other browsers, so no page can keep a
    /// person in it.
    public bool IsReservedFromPages { get; }

    /// Who answers the command's keys while a focused page uses them too,
    /// until a person chooses otherwise: Crest for switching Spaces, Crest on
    /// a second press for Crest's own surfaces and pinning, and otherwise the
    /// page, as in other browsers, so a document editor that handles them runs
    /// its own Find or Save, and keys an editor presses again and again, such
    /// as indenting or zooming, stay the page's.
    public ShortcutPreference DefaultPreference { get; }

    /// Whether the command acts on a page, which a Quick Window or Peek in
    /// front shows too, so it runs on that page.
    public bool ActsOnPage { get; }

    /// Whether the command opens or puts away the command palette itself;
    /// every other command puts an open palette away before it runs.
    public bool ManagesPalette { get; }

    /// Whether the palette lists the command only while it can run, for
    /// commands that mean nothing until something else happens first.
    public bool WaitsInPaletteUntilAvailable { get; }

    /// Which way the command steps through recent tabs when a held key opens
    /// the switcher, or null for any other command.
    public AdjacentDirection? RecentTabDirection { get; }

    /// Whether the command can run when no browser window is open or key.
    public bool RunsWithoutWindow { get; }

    /// Whether a platform offers the command, asked of its capabilities.
    private readonly Func<DevicePlatform, bool> supportedOn;

    /// Whether a window (and optional live page facts) can run the command now.
    private readonly Func<WindowCommandFacts, CommandPageFacts?, bool> availableWhen;

    /// Performs the command in one turn.
    private readonly Action<CommandExecution> perform;

    #endregion

    #region Constructors

    private ShortcutCommand(Kinds kind, string name, ShortcutSection section, string title, string symbol,
        Action<CommandExecution> perform,
        IReadOnlyList<ShortcutDefault>? shortcuts = null, string? searchTerms = null, string? menuTitle = null,
        EngineCapability? requiredCapability = null, NumberedSelectionTarget? selects = null, int? number = null,
        int? paletteRest = null, bool offersInPalette = true,
        Func<DevicePlatform, bool>? supportedOn = null,
        Func<WindowCommandFacts, CommandPageFacts?, bool>? availableWhen = null,
        bool reservedFromPages = false, ShortcutPreference? whenPageUsesKeys = null, bool optionAlternate = false,
        bool actsOnPage = false, bool managesPalette = false, bool waitsInPaletteUntilAvailable = false,
        AdjacentDirection? recentTabDirection = null, bool runsWithoutWindow = false) {
        Kind = kind;
        Name = name;
        Section = section;
        Title = title;
        SearchTerms = searchTerms;
        MenuTitle = menuTitle;
        Symbol = symbol;
        RequiredCapability = requiredCapability;
        Selects = selects;
        Number = number;
        DefaultShortcuts = shortcuts ?? [];
        PaletteRest = paletteRest;
        OffersInPalette = offersInPalette;
        IsOptionAlternate = optionAlternate;
        IsReservedFromPages = reservedFromPages;
        DefaultPreference = reservedFromPages ? ShortcutPreference.PreferCrest : whenPageUsesKeys ?? ShortcutPreference.PreferWebsite;
        ActsOnPage = actsOnPage;
        ManagesPalette = managesPalette;
        WaitsInPaletteUntilAvailable = waitsInPaletteUntilAvailable;
        RecentTabDirection = recentTabDirection;
        RunsWithoutWindow = runsWithoutWindow;
        this.supportedOn = supportedOn ?? (_ => true);
        this.availableWhen = availableWhen ?? ((_, _) => true);
        this.perform = perform;
    }

    /// ⌘1–⌘9 select the Nth stop of the shown Space's sidebar.
    private static ShortcutCommand SelectingTab(string name, int number) => new(Kinds.SelectNumbered, name, ShortcutSection.Tabs,
        title: "Select Tab %lld", symbol: "square.on.square",
        perform: run => run.SelectNumberedTab(number),
        shortcuts: Everywhere(Character(Digit(number), Command)),
        selects: NumberedSelectionTarget.Tab, number: number, offersInPalette: false, whenPageUsesKeys: ShortcutPreference.UseBoth);

    /// ⌃1–⌃9 select the Nth Space; on Windows, whose Windows key and a number
    /// opens a taskbar app, Alt+1–Alt+9.
    private static ShortcutCommand SelectingSpace(string name, int number) => new(Kinds.SelectNumbered, name,
        ShortcutSection.Spaces, title: "Select Space %lld", symbol: "rectangle.3.group",
        perform: run => run.SelectNumberedSpace(number),
        shortcuts: ElseOnWindows(Character(Digit(number), Control), Character(Digit(number), Option)),
        selects: NumberedSelectionTarget.Space, number: number,
        offersInPalette: false, whenPageUsesKeys: ShortcutPreference.PreferCrest);

    #endregion

    #region Actions - Lookup

    public static ShortcutCommand? Named(string? name) => All.FirstOrDefault(command => command.Name == name);

    /// The command's default on `platform`, or null when it has none there.
    public ShortcutDefault? DefaultShortcut(DevicePlatform platform) =>
        DefaultShortcuts.FirstOrDefault(shortcut => shortcut.Platform == platform);

    /// Whether `platform` supports the command, by its capabilities.
    public bool SupportsPlatform(DevicePlatform platform) {
        ArgumentNullException.ThrowIfNull(platform);
        return supportedOn(platform);
    }

    /// Whether an engine that supports what `supports` names offers the
    /// command: it needs no capability, or its capability is supported.
    public bool IsOffered(Func<EngineCapability, bool> supports) => RequiredCapability is not { } required || supports(required);

    /// Whether `platform` and an engine supporting `supports` offer the command.
    public bool IsOffered(DevicePlatform platform, Func<EngineCapability, bool> supports) {
        ArgumentNullException.ThrowIfNull(platform);
        return supportedOn(platform) && IsOffered(supports);
    }

    /// Where a numbered command leads among `choices`, or null when there is
    /// nothing at its number or it selects nothing.
    public NumberedSelection? Selecting(NumberedChoices choices) =>
        Selects is { } target && Number is { } number && target.Choose(choices, number - 1) is { } choice
            ? new(this, target, choice.SpaceId, choice.TabId) : null;

    #endregion

    #region Actions - Availability

    /// Whether a window whose facts are `facts` can run the command now.
    public bool IsAvailable(WindowCommandFacts facts) => IsAvailable(facts, page: null);

    /// Whether a window whose facts are `facts` and live page facts are `page`
    /// can run the command now.
    public bool IsAvailable(WindowCommandFacts facts, CommandPageFacts? page) {
        ArgumentNullException.ThrowIfNull(facts);
        return availableWhen(facts, page);
    }

    /// Runs the command within `execution`.
    internal void Perform(CommandExecution execution) => perform(execution);

    private static bool ShowingSpace(WindowCommandFacts facts, CommandPageFacts? _) => facts.ShowsSpace;

    private static bool ShowingWebPage(WindowCommandFacts facts, CommandPageFacts? page) =>
        page is not null ? page.HasDocument : facts.ShownTab?.Surface.ShowsPage == true;

    private static bool ShowingSplit(WindowCommandFacts facts, CommandPageFacts? _) => facts.CardCount > 1;

    #endregion

    #region Actions - Catalog

    /// The Mac and iPad, which share one set of keys.
    private static IReadOnlyList<DevicePlatform> ApplePlatforms => [DevicePlatform.Desktop, DevicePlatform.Mobile];

    /// The same keys on every platform. Command is each platform's shortcut
    /// key, so most commands read the same on Windows.
    private static IReadOnlyList<ShortcutDefault> Everywhere(KeyCombination keys) =>
        [.. DevicePlatform.All.Select(platform => new ShortcutDefault(platform, keys, YieldsToOverrides: false))];

    /// `keys` on the Mac and iPad, and on Windows `windows`: the keys its
    /// browsers use for the command, or none where the Apple keys would be the
    /// system's there or would type a character on some keyboards.
    private static IReadOnlyList<ShortcutDefault> ElseOnWindows(KeyCombination keys, KeyCombination? windows) => [
        .. ApplePlatforms.Select(platform => new ShortcutDefault(platform, keys, YieldsToOverrides: false)),
        .. windows is null ? [] : new[] { new ShortcutDefault(DevicePlatform.Windows, windows, YieldsToOverrides: false) }
    ];

    private static KeyCombination Character(string character, ShortcutModifiers modifiers) => new(character, false, modifiers);

    private static KeyCombination Special(ShortcutSpecialKey key, ShortcutModifiers modifiers) => new(key.Name, true, modifiers);

    private static string Digit(int number) => number.ToString(CultureInfo.InvariantCulture);

    #endregion
}
