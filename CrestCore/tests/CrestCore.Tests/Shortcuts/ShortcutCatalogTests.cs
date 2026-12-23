using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

namespace CrestCore.Tests;

/// The shortcut catalog and the rules for the person's choices: stored
/// names, defaults, conflicts, yielding defaults and which keys make a chord.
public sealed class ShortcutCatalogTests {
    /// Every command name persisted overrides are keyed by.
    private static readonly string[] Commands = [
        "newWindow", "newBlankWindow", "newTab", "newQuickWindow", "newPrivateWindow", "closeTabOrWindow", "closeWindow",
        "openLocation", "back", "forward", "reloadPage", "stopLoading", "reloadFromOrigin", "toggleSelectedTabPinned",
        "duplicateTab", "reopenClosedTab", "clearUnpinnedTabs", "archiveTab", "previousTab", "nextTab", "mostRecentTab",
        "selectTab1", "selectTab2", "selectTab3", "selectTab4", "selectTab5", "selectTab6", "selectTab7", "selectTab8",
        "selectTab9", "previousSpace", "nextSpace", "selectSpace1", "selectSpace2", "selectSpace3", "selectSpace4",
        "selectSpace5", "selectSpace6", "selectSpace7", "selectSpace8", "selectSpace9", "toggleReaderMode",
        "toggleContentBlocking", "blockElement", "showBlockedElements", "findInPage", "zoomIn", "zoomOut", "actualSize", "copyPageLink", "copyPageLinkAsMarkdown",
        "sharePage", "exportPDF", "saveWebArchive", "printPage", "toggleSidebar", "showHistory", "showArchive",
        "showDownloads", "webInspectorInstructions", "splitWithNextTab", "focusNextSplitCard", "focusPreviousSplitCard",
        "removeTabFromSplit", "separateSplitTabs", "moveSplitCardLeft", "moveSplitCardRight", "toggleDeveloperToolbar",
        "toggleTranslationToolbar", "openFile", "findNext", "findPrevious", "capturePage",
        "mostRecentTabBackward", "clearSiteCookies", "clearSiteCache", "toggleSelectedTabSaved", "openNextExtension",
        "clearAllTabs", "collapseAllFolders", "copyPageTitle", "showPageQRCode", "openPageInPrivateWindow",
        "returnToSavedAddress", "showSpaces", "customizeLayout", "togglePageOnly", "reloadOrStop",
        "showSiteControls", "toggleLibrary", "listExtensions"
    ];

    /// The names Site Controls stored the actions on top under, and a layout
    /// its buttons, and the command each one finds.
    private static readonly (string Former, string Name)[] FormerNames = [
        ("copyLink", "copyPageLink"), ("copyLinkAsMarkdown", "copyPageLinkAsMarkdown"), ("copyTitle", "copyPageTitle"),
        ("showQRCode", "showPageQRCode"), ("share", "sharePage"), ("print", "printPage"), ("pinTab", "toggleSelectedTabPinned"),
        ("saveTab", "toggleSelectedTabSaved"), ("openInPrivateWindow", "openPageInPrivateWindow"),
        ("reloadIgnoringCache", "reloadFromOrigin"), ("showTranslationControls", "toggleTranslationToolbar"),
        ("downloads", "showDownloads"), ("clearCookies", "clearSiteCookies"), ("clearCache", "clearSiteCache"),
        ("showDeveloperToolbar", "toggleDeveloperToolbar"), ("reload", "reloadOrStop"), ("sidebarButton", "toggleSidebar"),
        ("siteControls", "showSiteControls"), ("library", "toggleLibrary"), ("spaceManager", "showSpaces"),
        ("archive", "showArchive"), ("history", "showHistory"), ("extensions", "listExtensions")
    ];

    private static readonly IReadOnlyList<BrowserCommand> Offered = BrowserCommand.All;

    private static ShortcutChord Key(string character, int modifiers) => ShortcutChord.Character(character, modifiers);

    private static ShortcutChord? Default(string command, DevicePlatform platform) =>
        BrowserCommand.Named(command)?.DefaultShortcut(platform) is { } fallback ? ShortcutChord.Of(fallback.Keys) : null;

    /// Persisted overrides name a special key by its name.
    [Fact]
    public void EverySpecialKeyKeepsTheNameOverridesArePersistedUnder() => Assert.Equal([
        "tab", "leftArrow", "rightArrow", "upArrow", "downArrow", "escape", "returnKey", "delete", "forwardDelete", "home", "end",
        "pageUp", "pageDown", "space", "f1", "f2", "f3", "f4", "f5", "f6", "f7", "f8", "f9", "f10", "f11", "f12", "f13", "f14",
        "f15", "f16", "f17", "f18", "f19", "f20"
    ], ShortcutSpecialKey.All.Select(key => key.Name));

    /// Every name that ever shipped, in a stored shortcut, on the row on top
    /// of Site Controls or in a layout, still finds its command.
    [Fact]
    public void EveryNameThatEverShippedStillFindsItsCommand() {
        Assert.Equal(Commands.Order(StringComparer.Ordinal), BrowserCommand.All.Select(command => command.Name).Order(StringComparer.Ordinal));
        Assert.All(Commands, name => Assert.Equal(name, BrowserCommand.Named(name)?.Name));
        Assert.Same(BrowserCommand.ShowWebInspector, BrowserCommand.Named("webInspectorInstructions"));
        Assert.All(FormerNames, stored => Assert.Equal(stored.Name, BrowserCommand.Named(stored.Former)?.Name));
    }

    /// A focused page sees every other command's keys first, as in other
    /// browsers, so only opening, closing and switching tabs and windows stay
    /// out of its reach.
    [Fact]
    public void OnlyOpeningClosingAndSwitchingTabsAndWindowsAreReservedFromPages() => Assert.Equal([
        "newTab", "closeTabOrWindow", "reopenClosedTab", "previousTab", "nextTab", "mostRecentTab", "mostRecentTabBackward",
        "newWindow", "newBlankWindow", "newQuickWindow", "newPrivateWindow", "closeWindow"
    ], BrowserCommand.All.Where(command => command.IsReservedFromPages).Select(command => command.Name));

    [Theory]
    [InlineData("desktop")]
    [InlineData("mobile")]
    [InlineData("windows")]
    public void EveryDefaultIsAChordAKeyboardCanPress(string platform) => Assert.All(
        Commands.Select(command => Default(command, DevicePlatform.Named(platform)!)).OfType<ShortcutChord>(),
        chord => Assert.True(chord.IsValid));

    /// Control is the Windows key on Windows, whose chords are the system's.
    [Fact]
    public void NoWindowsDefaultHoldsTheWindowsKey() => Assert.All(
        BrowserCommand.All.Select(command => command.DefaultShortcut(DevicePlatform.Windows)).OfType<ShortcutDefault>(),
        shortcut => Assert.False(shortcut.Keys.Modifiers.HasFlag(ShortcutModifiers.Control)));

    [Theory]
    [InlineData("newQuickWindow", "newBlankWindow", "n", ShortcutChord.Command | ShortcutChord.Option)]
    [InlineData("newTab", "newQuickWindow", "n", ShortcutChord.Command | ShortcutChord.Option | ShortcutChord.Shift)]
    [InlineData("newTab", "findNext", "g", ShortcutChord.Command)]
    [InlineData("newTab", "findPrevious", "g", ShortcutChord.Command | ShortcutChord.Shift)]
    [InlineData("newTab", "capturePage", "2", ShortcutChord.Command | ShortcutChord.Shift)]
    [InlineData("newTab", "openNextExtension", "e", ShortcutChord.Command)]
    [InlineData("newTab", "archiveTab", "e", ShortcutChord.Command | ShortcutChord.Shift)]
    public void MacDefaultsAddedLaterYieldToAPersistedCustomChord(string owner, string displaced, string key, int modifiers) {
        var overrides = ShortcutOverrides.Restore([new(owner, Key(key, modifiers)), new("showHistory", null)]);
        var bindings = overrides.Bindings(Offered, DevicePlatform.Desktop).ToDictionary(binding => binding.Command.Name);
        Assert.Equal(Key(key, modifiers).Keys, bindings[owner].Keys);
        Assert.Null(bindings[displaced].Keys);
        Assert.False(bindings[displaced].IsCustomized);
        Assert.Null(bindings["showHistory"].Keys);
        Assert.True(bindings["showHistory"].IsCustomized);
        Assert.Equal(Key(key, modifiers), overrides.Resetting(BrowserCommand.Named(owner)!)
            .Effective(BrowserCommand.Named(displaced)!, Offered, DevicePlatform.Desktop));
    }

    /// Control-Shift-Tab arrives after people could have customised shortcuts,
    /// so it stays unbound while a person holds its keys.
    [Fact]
    public void TheBackwardMostRecentTabDefaultYieldsToAPersistedCustomChord() {
        var keys = BrowserCommand.MostRecentTabBackward.DefaultShortcut(DevicePlatform.Desktop)!.Keys;
        var overrides = ShortcutOverrides.Restore([new("newTab", ShortcutChord.Of(keys))]);
        var bindings = overrides.Bindings(Offered, DevicePlatform.Desktop).ToDictionary(binding => binding.Command.Name);
        Assert.Null(bindings["mostRecentTabBackward"].Keys);
        Assert.NotNull(BrowserCommand.MostRecentTabBackward.DefaultShortcut(DevicePlatform.Mobile));
    }
}
