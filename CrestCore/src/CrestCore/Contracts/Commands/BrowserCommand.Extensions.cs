using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    // Each press opens the next extension's popup, the pinned ones from left to
    // right and then the others, and the press after the last closes it. It
    // came after people could customize, so it yields to keys someone chose.
    public static readonly BrowserCommand OpenNextExtension = new(Kinds.OpenNextExtension, name: "openNextExtension",
        CommandSection.Extensions, title: "Open Next Extension", symbol: "puzzlepiece.extension",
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

    #endregion
}
