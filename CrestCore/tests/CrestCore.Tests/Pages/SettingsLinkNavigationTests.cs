using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// A settings link typed or opened anywhere Crest takes an address opens
/// Settings in the main window showing the Space, on any engine, and loads,
/// navigates and opens nothing; Chromium's own `crest://` pages still load.
public sealed partial class BrowserContractsTests {
    private const string SuperCopyLink = "crest://preferences/lookAndFeel/addressField#cleansCopiedLinks";

    /// An app with one engine, showing or not showing internal pages, and a
    /// window over the saved session's first Space.
    private static (CrestApp App, Engine Engine, RecordingEngine Binding, Guid Workspace, Guid Window, Guid Space) SettingsLinkApp(
        bool showsInternalPages) {
        var session = SavedSession().Document["session"]!;
        var space = SpaceId(session["spaces"]![0]!);
        var app = new CrestApp();
        var binding = new RecordingEngine();
        IReadOnlyList<EngineCapability> capabilities = showsInternalPages
            ? [.. EngineCapability.Required, EngineCapability.InternalPages]
            : EngineCapability.Required;
        var engine = app.RegisterEngine(new EngineRegistration(EngineKind.WebKit, capabilities, IsDefault: true), binding.Run);
        var workspace = TestWorkspaces.Open(app, session);
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, workspace, Saved: false, null, space, [], RestoresTabs: true));
        return (app, engine, binding, workspace, window, space);
    }

    private static PlatformActionRequested SettingsLinkRequest(Guid? window) =>
        new(window, new OpenSettingsLink(SettingsLink.Read(SuperCopyLink)!));

    [Fact]
    public void NavigatingAPageToASettingsLinkOpensSettingsInTheMainWindowAndLeavesThePage() {
        var (app, engine, binding, workspace, window, space) = SettingsLinkApp(showsInternalPages: false);
        using var disposal = app;
        var (_, page) = LiveTab(app, engine, workspace, window, space);
        var quick = Guid.NewGuid();
        app.Send(new OpenPage(quick, workspace, space, null, window, TransientPresentation.QuickWindow));
        app.Report(engine, new PageCreated(quick));
        app.Drain();
        int issued = binding.Commands.Count;

        // A Quick Window's link goes to the main window showing its Space.
        foreach (var target in new[] { page, quick })
            Assert.Equal([SettingsLinkRequest(window)], app.Send(new Navigate(target, SuperCopyLink)));
        Assert.Equal(issued, binding.Commands.Count);
    }

    [Fact]
    public void NavigatingATabOrOpeningAnAddressToASettingsLinkOpensSettingsAndChangesNoTab() {
        var (app, _, _, workspace, window, space) = SettingsLinkApp(showsInternalPages: false);
        using var disposal = app;
        app.Drain();
        var before = app.Workspace(workspace).Current;
        var tab = before.Spaces.Single(held => held.Id == space).Tabs[0].Id;

        Assert.Equal([SettingsLinkRequest(window)], app.Send(new NavigateTab(workspace, space, tab, SuperCopyLink)));
        Assert.Equal([SettingsLinkRequest(window)],
            app.Send(new OpenAddress(workspace, window, space, Guid.NewGuid(), SuperCopyLink)));
        Assert.Same(before, app.Workspace(workspace).Current);
    }

    [Fact]
    public void AChromiumSettingsPageStillLoadsOnAnEngineThatShowsInternalPages() {
        var (app, engine, binding, workspace, window, space) = SettingsLinkApp(showsInternalPages: true);
        using var disposal = app;
        var (_, page) = LiveTab(app, engine, workspace, window, space);

        var changes = app.Send(new Navigate(page, "crest://settings/general"));

        Assert.Equal(new LoadPage(page, "crest://settings/general"), binding.Commands[^1]);
        Assert.DoesNotContain(changes, change => change is PlatformActionRequested);
    }
}
