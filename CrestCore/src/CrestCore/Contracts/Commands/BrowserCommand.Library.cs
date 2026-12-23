using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    // Closes whichever of the Library's lists is open, not only its own.
    public static readonly BrowserCommand ToggleLibrary = new(Kinds.ToggleLibrary, name: "toggleLibrary",
        CommandSection.Library, title: "Library", symbol: "books.vertical", offersInPalette: false,
        offersInShortcuts: false, supportedOn: platform => platform.SupportsLayoutEditor,
        perform: run => run.Request(new ToggleLibrary()));

    // Ctrl+Y is Redo on Windows, which shows history on Ctrl+H.
    public static readonly BrowserCommand ShowHistory = new(Kinds.ShowHistory, name: "showHistory", CommandSection.Library,
        title: "Show History", symbol: "clock.arrow.circlepath", shortcuts: ElseOnWindows(Character("y", Command), Character("h", Command)),
        searchTerms: "visited pages history", paletteRest: 3, whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => run.Request(new ToggleUtility(UtilitySurface.History)));

    public static readonly BrowserCommand ShowArchive = new(Kinds.ShowArchive, name: "showArchive", CommandSection.Library,
        title: "Show Archive", symbol: "archivebox", searchTerms: "closed tabs archive", availableWhen: ShowingSpace,
        perform: run => run.Request(new ToggleUtility(UtilitySurface.Archive)));

    public static readonly BrowserCommand ShowDownloads = new(Kinds.ShowDownloads, name: "showDownloads",
        CommandSection.Library, title: "Show Downloads", symbol: "arrow.down.circle",
        shortcuts: ElseOnWindows(Character("j", Command | Shift), Character("j", Command)),
        searchTerms: "download files transfers", paletteRest: 4, whenPageUsesKeys: ShortcutPreference.UseBoth,
        formerNames: ["downloads"],
        perform: run => {
            if (run.SupportsEngineCapability(EngineCapability.Downloads))
                run.Request(new ToggleUtility(UtilitySurface.Downloads));
        });

    #endregion
}
