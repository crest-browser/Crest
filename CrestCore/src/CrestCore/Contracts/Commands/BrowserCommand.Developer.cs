using CrestCore.Application;

using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    public static readonly BrowserCommand ToggleDeveloperToolbar = new(Kinds.ToggleDeveloperToolbar,
        name: "toggleDeveloperToolbar", CommandSection.Developer, title: "Show or Hide Developer Toolbar",
        symbol: "macbook.and.iphone", shortcuts: ElseOnWindows(Character("i", Command | Shift), Character("m", Command | Shift)),
        searchTerms: "developer toolbar viewport preview responsive custom size", menuTitle: "Show Developer Toolbar",
        whenPageUsesKeys: ShortcutPreference.UseBoth,
        supportedOn: platform => platform.SupportsDeveloperToolbar,
        actsOnPage: true,
        pageToggle: (platform, facts, page) => {
            if (facts is null) return null;
            bool canShow = facts.HasDocument || (platform.Pages.SupportsFailureCapture && page?.Live.Failure is not null);
            return new(facts.IsDeveloperModeEnabled ? MenuLabel.HideDeveloperToolbar : MenuLabel.ShowDeveloperToolbar,
                "macbook.and.iphone", facts.IsDeveloperModeEnabled, canShow);
        },
        formerNames: ["showDeveloperToolbar"],
        needs: [CommandNeed.ShownPage],
        agents: AgentAccess.NotOffered,
        perform: turn => {
            if (turn.Place.ShownPage is { } page) turn.Request(new ToggleDeveloperToolbar(page.Id));
        });

    public static readonly BrowserCommand ToggleDevelopmentSite = new(Kinds.ToggleDevelopmentSite,
        name: "toggleDevelopmentSite", CommandSection.Developer, title: "Treat Site as Local or Not",
        symbol: "wrench.and.screwdriver", searchTerms: "developer local development dev staging site domain toolbar",
        menuTitle: "Treat as Local Site",
        supportedOn: platform => platform.SupportsDeveloperToolbar,
        actsOnPage: true, faced: DevelopmentSiteFace,
        needs: [CommandNeed.ShownPage, CommandNeed.NotPrivate, CommandNeed.DevelopmentSite],
        agents: AgentAccess.NotOffered,
        perform: turn => {
            if (turn.Place.Workspace is not { } workspace || turn.Place.DevelopmentHost is not { } host) return;
            var listed = turn.Place.ListedDevelopmentHost;
            turn.TryCommit(new SetDevelopmentSite(turn.App.Device.AppPreferenceOwner(workspace), listed ?? host, IsListed: listed is null),
                announces: true);
        });

    // The stored name is the one this command shipped with. Windows inspects
    // pages with F12, as its browsers do.
    public static readonly BrowserCommand ShowWebInspector = new(Kinds.ShowWebInspector, name: "webInspectorInstructions",
        CommandSection.Developer, title: "Show Web Inspector", symbol: "hammer",
        shortcuts: ElseOnWindows(Character("i", Command | Option), Special(ShortcutSpecialKey.F12, ShortcutModifiers.None)),
        searchTerms: "developer tools inspect element webkit safari", whenPageUsesKeys: ShortcutPreference.UseBoth,
        supportedOn: platform => platform.SupportsDeveloperTools, actsOnPage: true,
        needs: [CommandNeed.Document, CommandNeed.ShownEngine(EngineCapability.Inspector)],
        agents: AgentAccess.NotOffered,
        perform: turn => {
            if (turn.Place.ShownPage is { } page) turn.Request(new ShowWebInspector(page.Id));
        });

    #endregion

    #region Actions - Faces

    /// Naming the shown page's site as development work, or taking it off,
    /// marked while a named site covers it.
    private static CommandFace? DevelopmentSiteFace(CommandPlace place) {
        if (place.DevelopmentHost is null) return null;
        bool listed = place.ListedDevelopmentHost is not null;
        return new(new MenuLabelTitle(listed ? MenuLabel.StopTreatingAsLocalSite : MenuLabel.TreatAsLocalSite),
            listed ? "wrench.and.screwdriver.fill" : ToggleDevelopmentSite.Symbol, listed);
    }

    #endregion
}
