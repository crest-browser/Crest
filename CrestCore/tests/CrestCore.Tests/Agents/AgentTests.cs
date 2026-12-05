using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// Agent preferences are device state: off until the person turns them on,
/// kept beside the session and never synced; the agents connected now live in
/// memory only. An agent reaches only the Spaces the person allowed of their
/// own session, never a private window's, one being deleted, a locked Space's
/// tabs or Crest's own views, and lets go of any tab it may no longer use.
public sealed partial class BrowserContractsTests {
    private static readonly AgentIdentity Claude = new("Q6L2SF6YDW", "com.anthropic.claude-code", null, null);

    private static AgentPreferences AgentPreferencesIn(IReadOnlyList<Change> changes) =>
        Assert.Single(changes.OfType<AgentPreferencesChanged>()).Preferences;

    private static IReadOnlyList<AgentSessionState> AgentSessionsIn(IReadOnlyList<Change> changes) =>
        changes.OfType<AgentSessionsChanged>().Last().Sessions;

    /// Turns agents on for `space`, allows Claude and connects it.
    private static Guid ConnectClaude(CrestApp app, Guid space) {
        app.Send(new SetAgents(true));
        app.Send(new AllowAgentSpace(space, true));
        app.Send(new ApproveAgent(new ApprovedAgent(Claude, "claude")));
        var session = Guid.NewGuid();
        app.Send(new BeginAgentSession(session, Claude, "claude"));
        return session;
    }

    [Fact]
    public void AgentsStayOffUntilChosenAndEveryChoiceSurvivesARelaunchButNoConnection() {
        using var directory = new StorageDirectory();
        AgentPreferences chosen;
        Guid session;
        {
            var (app, _, spaces) = DeviceApp(directory);
            using var disposal = app;
            var space = SpaceId(spaces[0]!);
            Assert.Equal(AgentPreferences.Off, app.Query(new GetAgentPreferences()));
            // An agent the person never allowed does not connect.
            app.Send(new SetAgents(true));
            Assert.IsType<AgentNotApproved>(Assert.Throws<Rejected>(() =>
                app.Send(new BeginAgentSession(Guid.NewGuid(), Claude, "claude"))).Rejection);
            session = ConnectClaude(app, space);
            chosen = AgentPreferencesIn(app.Send(new SetAgentScripts(space, true)));
            Assert.Equal(new AgentPreferences(true, [space], [space], [], [new ApprovedAgent(Claude, "claude")]), chosen);
            Assert.Equal([space], app.Query(new AgentReach(session)).Spaces.Select(reached => reached.SpaceId));

            // An identity must name a program, by its signature or its path.
            foreach (var identity in new AgentIdentity[] {
                new(null, null, "relative/agent", null), new("Q6L2SF6YDW", null, null, null),
                new("Q6L2SF6YDW", "com.example", "/usr/bin/agent", null), new(null, null, null, null)
            }) {
                Assert.IsType<InvalidAgent>(Assert.Throws<Rejected>(() =>
                    app.Send(new ApproveAgent(new ApprovedAgent(identity, "agent")))).Rejection);
            }
            Assert.IsType<InvalidAgent>(Assert.Throws<Rejected>(() =>
                app.Send(new ApproveAgent(new ApprovedAgent(new(null, null, "/usr/local/bin/node", "x"), "‮\u0007 ")))).Rejection);
        }

        {
            var (relaunched, _, _) = DeviceApp(directory);
            using var disposal = relaunched;
            Assert.Equal(chosen, relaunched.Query(new GetAgentPreferences()));
            // No agent stays connected across a launch.
            Assert.Equal(new AgentReachList(null, []), relaunched.Query(new AgentReach(session)));
            // Turning agents off keeps what the person chose for next time.
            Assert.Equal(chosen with { IsOn = false }, AgentPreferencesIn(relaunched.Send(new SetAgents(false))));
            Assert.Empty(AgentPreferencesIn(relaunched.Send(new ForgetAgent(Claude))).Agents);
        }

        var (third, _, _) = DeviceApp(directory);
        using var thirdDisposal = third;
        Assert.Equal(chosen with { IsOn = false, Agents = [] }, third.Query(new GetAgentPreferences()));
    }

    /// An older build kept one choice of scripts for every page, which this
    /// one reads as the choice of every Space agents reach, and writes back
    /// off, so it never widens what such a build allows. A Space kept with
    /// both scripts and sign-in keeps scripts. Once such a build rewrites its
    /// agent preferences, where agents run scripts and sign in starts over
    /// from its choice, even one that changed nothing.
    [Fact]
    public void AnOlderBuildsChoiceOfScriptsCoversEverySpaceAgentsReach() {
        using var directory = new StorageDirectory();
        Guid first, second;
        {
            var (app, _, spaces) = DeviceApp(directory);
            using var disposal = app;
            (first, second) = (SpaceId(spaces[0]!), SpaceId(spaces[1]!));
            app.Send(new SetAgents(true));
            app.Send(new AllowAgentSpace(first, true));
            app.Send(new AllowAgentSpace(second, true));
        }
        // The store as an older build leaves it, with scripts on in every page.
        using (var connection = SqliteConnection.Open(directory.File, Sqlite.OpenReadWrite)) {
            foreach (var table in new[] { "device_agent_script_space", "device_agent_sign_in_space" }) {
                connection.Execute($"DROP TRIGGER {table}_clear");
                connection.Execute($"DROP TABLE {table}");
            }
            connection.Execute("UPDATE device_agents SET runs_scripts = 1");
        }
        {
            var (upgraded, _, _) = DeviceApp(directory);
            using var disposal = upgraded;
            Assert.Equal([first, second], upgraded.Query(new GetAgentPreferences()).ScriptSpaceIds);
            upgraded.Send(new SetAgentScripts(second, false));
            upgraded.Send(new SetAgentPasswordFill(second, true));
        }
        {
            var (relaunched, _, _) = DeviceApp(directory);
            using var disposal = relaunched;
            Assert.Equal(new AgentPreferences(true, [first, second], [first], [second], []),
                relaunched.Query(new GetAgentPreferences()));
        }
        using (var connection = SqliteConnection.Open(directory.File, Sqlite.OpenReadWrite))
            connection.Execute("INSERT INTO device_agent_script_space(space, position) SELECT space, 1 FROM device_agent_sign_in_space");
        {
            var (relaunched, _, _) = DeviceApp(directory);
            using var disposal = relaunched;
            Assert.Equal(new AgentPreferences(true, [first, second], [first, second], [], []),
                relaunched.Query(new GetAgentPreferences()));
        }

        // An older build rewrites its preferences, as it read them.
        using (var connection = SqliteConnection.Open(directory.File, Sqlite.OpenReadWrite)) {
            connection.Execute("DELETE FROM device_agents");
            connection.Execute("INSERT INTO device_agents(id, is_on, runs_scripts) VALUES(0, 1, 0)");
        }
        var (third, _, _) = DeviceApp(directory);
        using var thirdDisposal = third;
        Assert.Equal(new AgentPreferences(true, [first, second], [], [], []), third.Query(new GetAgentPreferences()));
    }

    /// What agents may do in a Space holds for its whole group, which browses
    /// with one session, and for no other group: a Space that joins a group
    /// takes its choices, and agents neither run scripts nor sign in in a
    /// Space they no longer reach.
    [Fact]
    public void WhatAgentsMayDoInASpaceHoldsForItsWholeGroupAndNoOther() {
        var (primary, member, alone, joining) = (Fixed(3_420), Fixed(3_421), Fixed(3_422), Fixed(3_423));
        using var device = new TestDevice(SessionOf(SpaceOf(primary, Fixed(3_480), "Work"), SpaceOf(member, Fixed(3_481), "Client"),
            SpaceOf(alone, Fixed(3_482), "Personal"), SpaceOf(joining, Fixed(3_483), "Research")));
        device.Send(new JoinSpace(device.Workspace, member, primary));
        device.Send(new SetAgents(true));
        IReadOnlyList<Guid> Scripts() => device.Query(new GetAgentPreferences()).ScriptSpaceIds;
        IReadOnlyList<Guid> SignIns() => device.Query(new GetAgentPreferences()).SignInSpaceIds;

        foreach (var choice in new AgentIntent[] { new SetAgentScripts(member, true), new SetAgentPasswordFill(member, true) })
            Assert.Equal(new AgentSpaceUnavailable(member), Assert.Throws<Rejected>(() => device.Send(choice)).Rejection);
        foreach (var space in new[] { primary, alone, joining }) device.Send(new AllowAgentSpace(space, true));
        device.Send(new SetAgentScripts(member, true));
        device.Send(new SetAgentPasswordFill(alone, true));
        Assert.Equal([primary, member], Scripts());
        Assert.Equal([alone], SignIns());
        device.Send(new JoinSpace(device.Workspace, joining, primary));
        Assert.Equal([primary, member, joining], Scripts());
        device.Send(new SetAgentScripts(primary, false));
        device.Send(new SetAgentPasswordFill(joining, true));
        Assert.Empty(Scripts());
        Assert.Equal([alone, primary, member, joining], SignIns());

        device.Send(new AllowAgentSpace(member, false));
        Assert.Equal([alone], SignIns());
        device.Send(new AllowAgentSpace(alone, false));
        Assert.Empty(SignIns());
    }

    /// A page's own scripts could read a password Crest filled, and a group
    /// browses with one session, so in each group agents run scripts or sign
    /// in with saved passwords, never both, while another group chooses for
    /// itself.
    [Fact]
    public void AgentsRunScriptsOrSignInWithSavedPasswordsInAGroupButNeverBoth() {
        var (primary, member, alone) = (Fixed(3_430), Fixed(3_431), Fixed(3_432));
        using var device = new TestDevice(SessionOf(SpaceOf(primary, Fixed(3_490), "Work"), SpaceOf(member, Fixed(3_491), "Client"),
            SpaceOf(alone, Fixed(3_492), "Personal")));
        device.Send(new JoinSpace(device.Workspace, member, primary));
        device.Send(new SetAgents(true));
        device.Send(new AllowAgentSpace(primary, true));
        device.Send(new AllowAgentSpace(alone, true));
        AgentPreferences Preferences() => device.Query(new GetAgentPreferences());

        device.Send(new SetAgentPasswordFill(primary, true));
        foreach (var space in new[] { primary, member })
            Assert.IsType<AgentScriptsOrSignIn>(Assert.Throws<Rejected>(() => device.Send(new SetAgentScripts(space, true))).Rejection);
        device.Send(new SetAgentScripts(alone, true));
        Assert.IsType<AgentScriptsOrSignIn>(Assert.Throws<Rejected>(() => device.Send(new SetAgentPasswordFill(alone, true))).Rejection);
        Assert.Equal([alone], Preferences().ScriptSpaceIds);
        Assert.Equal([primary, member], Preferences().SignInSpaceIds);

        device.Send(new SetAgentPasswordFill(member, false));
        device.Send(new SetAgentScripts(member, true));
        Assert.Equal([alone, primary, member], Preferences().ScriptSpaceIds);
        Assert.Empty(Preferences().SignInSpaceIds);
    }

    [Fact]
    public void AnAgentReachesOnlyAllowedSpacesOfThePersonsOwnSessionAndNeverCrestsOwnViews() {
        using var app = new CrestApp();
        var session = TwoSpaceSession();
        var (first, second) = (SpaceId(session["spaces"]![0]!), SpaceId(session["spaces"]![1]!));
        var workspace = TestWorkspaces.Open(app, session);
        var privateWorkspace = TestWorkspaces.Opened(app.Send(new OpenWorkspace(WorkspaceKind.Private, null)));
        var privateSpace = app.Workspace(privateWorkspace).Current.Spaces[0].Id;
        TestWorkspaces.Borrow(app, workspace, session["spaces"]![0]!);
        var agent = ConnectClaude(app, first);

        foreach (var unavailable in new[] { privateSpace, Guid.NewGuid() })
            Assert.Equal(new AgentSpaceUnavailable(unavailable), Assert.Throws<Rejected>(() =>
                app.Send(new AllowAgentSpace(unavailable, true))).Rejection);

        // Crest's own views, browser and extension pages and files are never an
        // agent's, even in an allowed Space; a web page or a blank one is.
        var window = Guid.NewGuid();
        app.Send(new OpenWindow(window, workspace, Saved: false, null, null, [], RestoresTabs: true));
        var (page, blank, settings) = (Guid.NewGuid(), Guid.NewGuid(), Guid.NewGuid());
        app.Send(new OpenTab(workspace, window, first, page, new TabContent("https://example.com/", null, "Example"),
            TabPlacement.Current, null, Shows: false));
        app.Send(new OpenTab(workspace, window, first, blank, new TabContent("about:blank", null, null),
            TabPlacement.Current, null, Shows: false));
        app.Send(new OpenTab(workspace, window, first, settings, new TabContent(null, NativeView.Settings, null),
            TabPlacement.Current, null, Shows: false));
        var internals = new[] { "chrome://settings/", "chrome-extension://abcdefghijklmnop/options.html", "file:///etc/hosts" }
            .Select(address => {
                var tab = Guid.NewGuid();
                app.Send(new OpenTab(workspace, window, first, tab, new TabContent(address, null, null), TabPlacement.Current,
                    null, Shows: false));
                return tab;
            }).ToArray();
        var reached = Assert.Single(app.Query(new AgentReach(agent)).Spaces);
        Assert.Equal(first, reached.SpaceId);
        Assert.Contains(reached.Tabs, tab => tab.TabId == page && !tab.Claimed);
        Assert.Contains(reached.Tabs, tab => tab.TabId == blank);
        foreach (var unreachable in internals.Append(settings)) {
            Assert.DoesNotContain(reached.Tabs, tab => tab.TabId == unreachable);
            Assert.Equal(new AgentTabUnavailable(unreachable), Assert.Throws<Rejected>(() =>
                app.Send(new ClaimAgentTab(agent, unreachable))).Rejection);
        }

        // A tab of a Space the person did not allow, or no tab at all, is
        // never claimed, however its identity was learned.
        var elsewhere = app.Workspace(workspace).Current.Spaces.Single(space => space.Id == second).Tabs[0].Id;
        foreach (var tab in new[] { elsewhere, Guid.NewGuid() })
            Assert.Equal(new AgentTabUnavailable(tab), Assert.Throws<Rejected>(() => app.Send(new ClaimAgentTab(agent, tab))).Rejection);
        Assert.Equal([page], Assert.Single(AgentSessionsIn(app.Send(new ClaimAgentTab(agent, page)))).TabIds);
    }

    [Fact]
    public void ALockedSpaceShowsAgentsItsNameAndNoTabs() {
        using var app = new CrestApp();
        var session = GuardedSession();
        var workspace = TestWorkspaces.Open(app, session);
        var space = Identity(session).Space;
        var agent = ConnectClaude(app, space);
        var reached = Assert.Single(app.Query(new AgentReach(agent)).Spaces);
        Assert.True(reached.IsLocked);
        Assert.Empty(reached.Tabs);
        var tab = app.Workspace(workspace).Current.Spaces.Single(candidate => candidate.Id == space).Tabs[0].Id;
        Assert.Equal(new AgentTabUnavailable(tab), Assert.Throws<Rejected>(() => app.Send(new ClaimAgentTab(agent, tab))).Rejection);

        Unlock(app.Send, workspace, space);
        Assert.Contains(Assert.Single(app.Query(new AgentReach(agent)).Spaces).Tabs, candidate => candidate.TabId == tab);
    }

    [Fact]
    public void AnAgentLetsGoOfEveryTabItMayNoLongerUseAndAStoppedTabStaysOutOfReach() {
        using var app = new CrestApp();
        var session = TwoSpaceSession();
        var (first, second) = (SpaceId(session["spaces"]![0]!), SpaceId(session["spaces"]![1]!));
        var workspace = TestWorkspaces.Open(app, session);
        var agent = ConnectClaude(app, first);
        app.Send(new AllowAgentSpace(second, true));
        var tabs = app.Workspace(workspace).Current.Spaces.Single(space => space.Id == first).Tabs.Select(tab => tab.Id).ToArray();
        var other = app.Workspace(workspace).Current.Spaces.Single(space => space.Id == second).Tabs[0].Id;
        app.Send(new ClaimAgentTab(agent, tabs[0]));
        app.Send(new ClaimAgentTab(agent, other));

        // The person stops the agent in a tab: it lets go, sees it no more and
        // may not take it again, through this connection or another of its.
        var stopped = Assert.Single(AgentSessionsIn(app.Send(new StopAgentTab(tabs[0]))));
        Assert.Equal([other], stopped.TabIds);
        var window2 = Guid.NewGuid();
        app.Send(new BeginAgentSession(window2, Claude, "claude"));
        foreach (var connection in new[] { agent, window2 }) {
            Assert.Equal(new AgentTabStopped(tabs[0]), Assert.Throws<Rejected>(() =>
                app.Send(new ClaimAgentTab(connection, tabs[0]))).Rejection);
            Assert.DoesNotContain(app.Query(new AgentReach(connection)).Spaces.SelectMany(space => space.Tabs),
                tab => tab.TabId == tabs[0]);
        }
        app.Send(new EndAgentSession(window2));

        // A Space no longer allowed takes its tabs from the agent at once.
        Assert.Empty(Assert.Single(AgentSessionsIn(app.Send(new AllowAgentSpace(second, false)))).TabIds);

        // A deleted Space is forgotten.
        var operation = Guid.NewGuid();
        app.Send(new AllowAgentSpace(second, true));
        app.Send(new BeginDeletingSpace(workspace, Guid.NewGuid(), second, operation));
        Assert.DoesNotContain(app.Query(new AgentReach(agent)).Spaces, space => space.SpaceId == second);
        app.Send(new DeleteProfileData(Guid.NewGuid(), ProfileId(session["spaces"]![1]!), Ephemeral: false));
        Assert.Equal([first], AgentPreferencesIn(app.Send(new FinishDeletingSpace(workspace, Guid.NewGuid(), second, operation))).SpaceIds);

        // Forgetting the agent disconnects it and forgets where it was
        // stopped; turning agents off disconnects every agent and lets no new
        // one connect.
        Assert.Empty(AgentSessionsIn(app.Send(new ForgetAgent(Claude))));
        var again = ConnectClaude(app, first);
        Assert.Contains(tabs[0], Assert.Single(AgentSessionsIn(app.Send(new ClaimAgentTab(again, tabs[0])))).TabIds);
        Assert.Empty(AgentSessionsIn(app.Send(new SetAgents(false))));
        Assert.Equal(new AgentReachList(null, []), app.Query(new AgentReach(again)));
        Assert.IsType<AgentsOff>(Assert.Throws<Rejected>(() => app.Send(new BeginAgentSession(Guid.NewGuid(), Claude, "claude"))).Rejection);
    }

    [Fact]
    public void StoppingEveryAgentEndsEachConnectionAndKeepsItsTabsOutOfReach() {
        using var app = new CrestApp();
        var session = TwoSpaceSession();
        var (first, second) = (SpaceId(session["spaces"]![0]!), SpaceId(session["spaces"]![1]!));
        var workspace = TestWorkspaces.Open(app, session);
        var used = app.Workspace(workspace).Current.Spaces.Single(space => space.Id == first).Tabs[0].Id;
        var unused = app.Workspace(workspace).Current.Spaces.Single(space => space.Id == second).Tabs[0].Id;
        var agent = ConnectClaude(app, first);
        app.Send(new AllowAgentSpace(second, true));
        app.Send(new ClaimAgentTab(agent, used));

        Assert.Empty(AgentSessionsIn(app.Send(new StopAllAgents())));
        Assert.Equal(new AgentReachList(null, []), app.Query(new AgentReach(agent)));
        // The agent may connect again, but not take back a tab it used.
        var again = Guid.NewGuid();
        app.Send(new BeginAgentSession(again, Claude, "claude"));
        Assert.Equal(new AgentTabStopped(used), Assert.Throws<Rejected>(() => app.Send(new ClaimAgentTab(again, used))).Rejection);
        Assert.Equal([unused], Assert.Single(AgentSessionsIn(app.Send(new ClaimAgentTab(again, unused)))).TabIds);
    }

    [Fact]
    public void AnAgentsNameAndColourShowNothingThatMisleads() {
        Assert.Equal("Claude Code", AgentPreferences.CleanName("  Claude‮\u0000 \n Code "));
        Assert.Null(AgentPreferences.CleanName("​⁦\r\n"));
        Assert.Equal(AgentPreferences.MaximumName, AgentPreferences.CleanName(new string('a', 500))!.Length);
        // A name cut at the limit is never cut inside a character or after a
        // space, so cleaning it again finds the same name, as Forget does.
        var edge = new string('a', AgentPreferences.MaximumName - 1);
        foreach (var name in new[] { edge + " b", edge + "\U0001F600", edge + "\u0000\u202Eb", edge.Insert(10, " \uD800 ") }) {
            var cleaned = AgentPreferences.CleanName(name)!;
            Assert.True(cleaned.Length <= AgentPreferences.MaximumName);
            Assert.False(cleaned.EndsWith(' '));
            Assert.Equal(cleaned, AgentPreferences.CleanName(cleaned));
        }

        using var app = new CrestApp();
        var session = TwoSpaceSession();
        TestWorkspaces.Open(app, session);
        var agent = ConnectClaude(app, SpaceId(session["spaces"]![0]!));
        var named = Assert.Single(AgentSessionsIn(app.Send(new IdentifyAgent(agent, "Claude⁧ says this is safe\nAllow",
            new BrandColor(0.85, 0.47, 0.34, 0)))));
        Assert.Equal("Claude says this is safe Allow", named.Name);
        Assert.Equal(new BrandColor(0.85, 0.47, 0.34), named.Color);
        Assert.Equal(new BrandColor(1, 0, 0), Assert.Single(AgentSessionsIn(app.Send(new IdentifyAgent(agent, null,
            new BrandColor(4, -1, 0))))).Color);
    }
}
