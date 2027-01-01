using System.Reflection;

using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Native;

using Xunit;

using static CrestCore.Tests.SessionFixtures;
using static CrestCore.Tests.SettingsFixtures;

namespace CrestCore.Tests;

/// The Settings pages the core describes: what the engines and the operating
/// system gate, that every commit a page carries changes its own row's value
/// and no other, and that a group that resets together puts back exactly the
/// rows that moved.
public sealed class SettingsPageTests {
    #region Actions - Engines and the Operating System

    [Fact]
    public void TranslationRowsNeedAnEngineThatTranslatesAndAutomaticTranslationNeedsTheSystem() {
        using var withoutTranslation = SettingsDevice(DevicePlatform.Desktop, capabilities: []);
        TranslateAutomatically(withoutTranslation);
        var general = SettingsPage(withoutTranslation, SettingsDestination.General);
        Assert.DoesNotContain(general.Sections, section => section.Section == SettingsSection.Translation);
        Assert.DoesNotContain(general.Sections, section => section.Section == SettingsSection.TranslationLanguages);

        using var olderSystem = SettingsDevice(DevicePlatform.Desktop);
        TranslateAutomatically(olderSystem);
        var answer = olderSystem.Query(new SettingsPageContent(SettingsDestination.General, olderSystem.Workspace, SystemFeatures: []));
        Assert.Equal([SettingsItem.OffersTranslation], Section(answer, SettingsSection.Translation).Rows.Select(row => row.Item));
        Assert.DoesNotContain(answer.Sections, section => section.Section == SettingsSection.TranslationLanguages);

        var edit = new SettingsPageEdit(SettingsDestination.General, olderSystem.Workspace, Guid.Empty,
            new SetAppPreferenceSwitch(olderSystem.Workspace, AppPreferenceSwitch.AutomaticallyTranslates, IsOn: false));
        Assert.Null(olderSystem.Query(edit).Change);
        var supported = edit with { SystemFeatures = [OperatingSystemFeature.AutomaticTranslation] };
        Assert.IsType<SettingsImmediateCommit>(olderSystem.Query(supported).Change);
    }

    #endregion

    #region Actions - Commits

    [Fact]
    public void RenderedPageEditsFollowTheActiveRowsAndKeepTheirConfirmations() {
        using var device = SettingsDevice(DevicePlatform.Desktop);
        SettingsCommit? On(SettingsDestination page, Intent edit) =>
            device.Query(new SettingsPageEdit(page, device.Workspace, Guid.Empty, edit)).Change;

        var feedback = new OpenSupportLink(SupportLink.Feedback);
        Assert.IsType<SettingsImmediateCommit>(On(SettingsDestination.About, feedback));
        Assert.Null(On(SettingsDestination.General, feedback));
        var setup = new OpenSetup(SetupEntry.Rerun);
        Assert.IsType<SettingsImmediateCommit>(On(SettingsDestination.Advanced, setup));
        Assert.Null(On(SettingsDestination.General, setup));
        Assert.Null(On(SettingsDestination.Advanced, new OpenSetup(SetupEntry.FirstRun)));

        var accent = new SetAppearanceAccent(null);
        Assert.IsType<SettingsImmediateCommit>(On(SettingsDestination.LookAndFeel, accent));
        Assert.Null(On(SettingsDestination.Tabs, accent));
        Assert.IsType<SettingsConfirmedCommit>(On(SettingsDestination.LookAndFeel, new ResetDeviceAppearance()));
        Assert.Null(On(SettingsDestination.Search, new ResetDeviceAppearance()));
        Assert.Null(On(SettingsDestination.Links, new AddLinkRoute(Guid.NewGuid(), Guid.NewGuid())));
        Assert.Null(On(SettingsDestination.Search, new RestorePaletteSectionOrder(device.Workspace)));
    }

    [Theory]
    [MemberData(nameof(SettingsPlatforms), MemberType = typeof(SettingsFixtures))]
    public void EveryCommitOnTheGeneralAndTabsPagesChangesItsOwnRowAndNoOther(string platformName) {
        var platform = DevicePlatform.Named(platformName)!;
        using var device = SettingsDevice(platform);
        var refresh = typeof(SettingsPageContent).GetCustomAttribute<RefreshedByAttribute<SettingsDestination>>()!;
        // Links open where new tabs do until they have a place of their own.
        device.Send(new ChooseLinkTabPosition(device.Workspace, NewTabPosition.Top));
        foreach (var destination in new[] { SettingsDestination.General, SettingsDestination.Tabs }) {
            // Reopening tabs is turned on last, since it hides what Crest opens with.
            var rows = SettingsPage(device, destination).Sections.SelectMany(section => section.Rows)
                .Where(row => row.Control is not SettingsSurfaceControl)
                .OrderBy(row => row.Item == SettingsItem.ReopensLoadedTabs);
            foreach (var row in rows) {
                // A switch is turned the other way, and each option of a menu
                // is chosen in turn, from the page as it stands each time.
                int commits = row.Control is SettingsMenuControl menu ? menu.Options.Count : 1;
                for (int index = 0; index < commits; index++) {
                    var before = RowValues(device);
                    var current = Row(SettingsPage(device, destination), row.Item);
                    var (commit, expected) = Commit(current.Control, index);
                    var changes = device.Send(Assert.IsType<SettingsImmediateCommit>(commit).Intent);

                    var after = RowValues(device);
                    if (!Equals(before[row.Item], after[row.Item]))
                        Assert.Contains(changes, change => refresh.Includes(destination, change.GetType()));
                    Assert.Equal(expected, after[row.Item]);
                    Assert.All(before.Keys.Where(item => item != row.Item && after.ContainsKey(item)),
                        item => Assert.Equal(before[item], after[item]));
                }
            }
        }
    }

    [Fact]
    public void EachAppPreferenceSwitchSetsItsOwnValueAndLeavesTheOthers() {
        using var device = SettingsDevice(DevicePlatform.Desktop);
        foreach (var choice in AppPreferenceSwitch.All) {
            var before = device.Authority.Preferences(device.Authority.Current);
            bool wasOn = choice.IsOn(before);

            device.Send(new SetAppPreferenceSwitch(device.Workspace, choice, !wasOn));

            var after = device.Authority.Preferences(device.Authority.Current);
            Assert.NotEqual(wasOn, choice.IsOn(after));
            Assert.Equal(before, choice.Setting(after, wasOn));
        }
    }

    /// A private workspace keeps no app preferences of its own, so it follows
    /// the persistent session's, as Ask before quitting does when the private
    /// window quits.
    [Fact]
    public void APrivateWorkspaceFollowsThePersistentSessionsAppPreferences() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var persistent = Guid.NewGuid();
        app.Device.AttachPersistent(TestWorkspaces.Session(TwoSpaceSession()), legacySelection: null, persistent);
        // A private workspace starts with no app preferences, as its template does.
        var privateSeed = TwoSpaceSession();
        privateSeed.AsObject().Remove("appPreferences");
        var privateWorkspace = TestWorkspaces.Open(app, privateSeed, WorkspaceKind.Private);
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, privateWorkspace, Saved: false, null, null, [], RestoresTabs: true));
        var quit = new ConfirmQuit(window, privateWorkspace);
        Assert.Contains(new CloseReady(window, Allowed: true), app.Send(quit));

        app.Send(new SetAppPreferenceSwitch(persistent, AppPreferenceSwitch.ConfirmsQuit, IsOn: true));
        var asked = Assert.Single(app.Send(quit).OfType<QuitConfirmationAsked>());
        var cancel = new AnswerQuitConfirmation(asked.PromptId, Quits: false, StopsAsking: true);
        Assert.Contains(new CloseReady(window, Allowed: false), app.Send(new AnswerWindowPrompt(window, cancel)));

        asked = Assert.Single(app.Send(quit).OfType<QuitConfirmationAsked>());
        var accept = new AnswerQuitConfirmation(asked.PromptId, Quits: true, StopsAsking: true);
        Assert.Contains(new CloseReady(window, Allowed: true), app.Send(new AnswerWindowPrompt(window, accept)));
        var owner = app.Workspace(persistent);
        Assert.False(owner.Preferences(owner.Current).ConfirmsQuit);
        Assert.Contains(new CloseReady(window, Allowed: true), app.Send(quit));
    }

    [Fact]
    public void AConfirmedCommitReachesThePlatformWithItsTextsAndTheIntentItSendsBack() {
        using var device = SettingsDevice(DevicePlatform.Desktop);
        SettingsCommit commit = new SettingsConfirmedCommit(new SettingsItemTitleText(SettingsItem.ConfirmsQuit),
            new SettingsFootnoteText(SettingsFootnote.LocalPages), new SettingsLiteralText("Turn On"), IsDestructive: true,
            new SetAppPreferenceSwitch(device.Workspace, AppPreferenceSwitch.ConfirmsQuit, IsOn: true));

        var writer = new WireWriter();
        ContractCodec.WriteSettingsCommit(writer, commit);
        var reader = new WireReader(writer.WrittenSpan.ToArray());
        var received = Assert.IsType<SettingsConfirmedCommit>(ContractCodec.ReadSettingsCommit(reader));
        reader.EnsureEnd();

        Assert.Equal(commit, received);
        device.Send(received.Intent);
        Assert.True(device.Authority.Preferences(device.Authority.Current).ConfirmsQuit);
    }

    #endregion

    #region Actions - Group Resets

    /// A group that resets together answers a Reset only while one of its
    /// rows has moved off its default; sending it puts every moved row back,
    /// after which the group and its rows answer none.
    [Fact]
    public void AGroupThatResetsTogetherPutsBackEveryRowThatMoved() {
        using var device = SettingsDevice(DevicePlatform.Desktop);
        var group = new PeekSlidersGroup(device.Workspace);
        Assert.Null(device.Query(group).Reset);

        var refresh = typeof(SettingsPageContent).GetCustomAttribute<RefreshedByAttribute<SettingsDestination>>()!;
        var changes = device.Send(new SetAppearanceNumber(AppearanceNumber.PeekSize, 0.9));
        Assert.Contains(changes, change => refresh.Includes(SettingsDestination.Links, change.GetType()));
        device.Send(new SetAppearanceNumber(AppearanceNumber.PeekOpenLength, 500));
        var moved = device.Query(group);
        var reset = Assert.IsType<SettingsSequenceCommit>(moved.Reset);
        Assert.Equal(moved.Rows.Select(row => row.Reset), reset.Commits);

        foreach (var commit in reset.Commits) device.Send(Assert.IsType<SettingsImmediateCommit>(commit).Intent);
        var restored = device.Query(group);
        Assert.Equal([1.0, 240.0], restored.Rows.Select(row => Assert.IsType<SettingsNumberControl>(row.Control).Value));
        Assert.All(restored.Rows, row => Assert.Null(row.Reset));
        Assert.Null(restored.Reset);
    }

    #endregion

    #region Actions - Fixtures

    /// Peek's two sliders as one group that resets together, answered for
    /// `WorkspaceId` as a page answers its groups.
    private sealed record PeekSlidersGroup(Guid WorkspaceId) : Query<SettingsPageSection> {
        #region Static Variables

        private static readonly SettingsSectionDescription Description = new(SettingsSection.Peek, [
            new NumberRowDescription(SettingsItem.PeekSize, AppearanceNumber.PeekSize, SettingsReadout.Percent),
            new NumberRowDescription(SettingsItem.PeekOpenLength, AppearanceNumber.PeekOpenLength, SettingsReadout.Milliseconds)
        ], offersReset: true);

        #endregion

        #region Actions - Answering

        internal override SettingsPageSection Answer(CrestApp app) =>
            Description.Section(SettingsPageContext.Create(app, WorkspaceId, OperatingSystemFeature.All))!;

        #endregion
    }

    /// Turns automatic translation on, so its languages show where they are
    /// offered.
    private static void TranslateAutomatically(TestDevice device) =>
        device.Send(new SetAppPreferenceSwitch(device.Workspace, AppPreferenceSwitch.AutomaticallyTranslates, IsOn: true));

    /// The value every switch and menu row of both pages shows now: a switch
    /// on or off, and the index of a menu's chosen option.
    private static Dictionary<SettingsItem, string> RowValues(TestDevice device) =>
        new[] { SettingsDestination.General, SettingsDestination.Tabs }
            .SelectMany(destination => SettingsPage(device, destination).Sections.SelectMany(section => section.Rows))
            .Where(row => row.Control is not SettingsSurfaceControl)
            .ToDictionary(row => row.Item, row => Commit(row.Control, index: null).Expected);

    /// What changing a control commits, and the value its row shows after:
    /// turning a switch the other way, or choosing the menu option at
    /// `index`. With no index it answers the value the control shows now.
    private static (SettingsCommit? Commit, string Expected) Commit(SettingsControl control, int? index) {
        if (control is SettingsSwitchControl toggle)
            return index is null ? (null, toggle.IsOn.ToString()) : (toggle.Toggle, (!toggle.IsOn).ToString());
        var options = Assert.IsType<SettingsMenuControl>(control).Options;
        return index is { } chosen
            ? (options[chosen].Select, chosen.ToString())
            : (null, options.ToList().FindIndex(option => option.IsSelected).ToString());
    }

    #endregion
}
