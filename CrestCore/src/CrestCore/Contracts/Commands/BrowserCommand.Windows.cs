using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    public static readonly BrowserCommand NewWindow = new(Kinds.NewWindow, name: "newWindow", CommandSection.Windows,
        title: "New Window", symbol: "macwindow.badge.plus", shortcuts: Everywhere(Character("n", Command)), paletteRest: 1,
        reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new OpenNormalWindow(run.ShownSpace?.Id, InitialUrl: null)));

    public static readonly BrowserCommand NewBlankWindow = new(Kinds.NewBlankWindow, name: "newBlankWindow",
        CommandSection.Windows, title: "New Blank Window", symbol: "macwindow.badge.plus",
        shortcuts: [new(DevicePlatform.Desktop, Character("n", Command | Option), YieldsToOverrides: true)],
        searchTerms: "temporary disposable unsynced window",
        supportedOn: platform => platform.SupportsBlankWindows,
        availableWhen: (facts, _) => facts.ShowsSpace && !facts.IsPrivate, reservedFromPages: true,
        perform: run => {
            if (run.ShownSpace is { } space && !run.IsPrivate && !run.IsShownSpaceLocked)
                run.Request(new OpenBlankWindow(space.Id));
        });

    // The Mac moves the Quick Window one modifier up to make room for the blank window.
    public static readonly BrowserCommand NewQuickWindow = new(Kinds.NewQuickWindow, name: "newQuickWindow",
        CommandSection.Windows, title: "New Quick Window", symbol: "macwindow.badge.plus",
        shortcuts: [
            new(DevicePlatform.Desktop, Character("n", Command | Option | Shift), YieldsToOverrides: true),
            new(DevicePlatform.Mobile, Character("n", Command | Option), YieldsToOverrides: false)
        ],
        searchTerms: "little arc quick lookup",
        availableWhen: ShowingSpace, reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new OpenQuickWindow(run.ShownSpace?.Id, InitialUrl: null)));

    public static readonly BrowserCommand NewPrivateWindow = new(Kinds.NewPrivateWindow, name: "newPrivateWindow",
        CommandSection.Windows, title: "New Private Window", symbol: "eyeglasses",
        shortcuts: Everywhere(Character("n", Command | Shift)), searchTerms: "incognito private browsing",
        reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new OpenPrivateWindow(InitialUrl: null)));

    public static readonly BrowserCommand CloseWindow = new(Kinds.CloseWindow, name: "closeWindow", CommandSection.Windows,
        title: "Close Window", symbol: "xmark.rectangle", shortcuts: Everywhere(Character("w", Command | Shift)),
        reservedFromPages: true, runsWithoutWindow: true,
        perform: run => run.Request(new CloseHostWindow()));

    #endregion
}
