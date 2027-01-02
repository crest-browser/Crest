using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.PageFixtures;
using static CrestCore.Tests.SessionFixtures;

namespace CrestCore.Tests;

/// The recent tabs a window holds while a Most Recent Tab shortcut is held:
/// each platform only reports its keys and draws what the core says, so what a
/// key, a release or a closed tab does is the same everywhere.
public sealed class HeldRecentTabsTests {
    #region Fixtures

    public static TheoryData<string> Platforms { get; } = [DevicePlatform.Desktop.Name, DevicePlatform.Windows.Name];

    /// A window that showed five tabs, the last on screen, and its hold.
    private sealed class Holding : IDisposable {
        internal OrderSpace Tabs { get; } = new();
        internal TestDevice Device { get; }
        internal Guid Window { get; }
        internal HeldRecentTabs? Held { get; private set; }
        /// The modifier the platform's Most Recent Tab shortcut holds.
        internal ShortcutModifiers Control { get; }
        internal Guid? Shown => Device.Tab(Window, Tabs.Space);
        internal Guid? Highlighted => Held?.Items[Held.Highlighted].FocusedTabId;

        internal Holding(string platform) {
            var named = DevicePlatform.Named(platform)!;
            Control = named.HasCommandKey ? ShortcutModifiers.Control : ShortcutModifiers.Command;
            Device = new(Tabs.Session, platform: named);
            Window = Device.Open(Tabs.Space, (Tabs.Space, Tabs.C1));
            Load(Device, Window, Tabs.Space, Tabs.C1);
            foreach (var tab in new[] { Tabs.C2, Tabs.C3, Tabs.C5, Tabs.P1 }) {
                Device.Clock.Now = Device.Clock.Now.AddSeconds(1);
                Send(new ShowTab(Window, Tabs.Space, tab));
                Load(Device, Window, Tabs.Space, tab);
            }
        }

        internal void Send(Intent intent) {
            foreach (var change in Device.Send(intent).OfType<HeldRecentTabsChanged>()) Held = change.Held;
        }

        internal void Begin(BrowserCommand? command = null, InterfaceLayoutDirection? direction = null) =>
            Send(new HoldRecentTabs(Window, command ?? BrowserCommand.MostRecentTab, direction ?? InterfaceLayoutDirection.LeftToRight));

        internal void Press(ShortcutSpecialKey key, ShortcutModifiers with = ShortcutModifiers.None) =>
            Send(new PressHeldRecentTabsKey(Window, new(key.Name, true, Control | with), IsRepeat: false));

        internal void Press(string key, ShortcutModifiers with = ShortcutModifiers.None) =>
            Send(new PressHeldRecentTabsKey(Window, new(key, false, Control | with), IsRepeat: false));

        internal void Down(ShortcutModifiers down) => Send(new ChangeHeldRecentTabsModifiers(Window, down));

        public void Dispose() => Device.Dispose();
    }

    #endregion

    #region Actions - Keys

    /// A quick press goes to the tab used before without showing the list, and
    /// Shift is no held key: letting go of it leaves the hold on.
    [Theory]
    [MemberData(nameof(Platforms))]
    public void LettingGoOfTheHeldKeyShowsTheHighlightedTab(string platform) {
        using var holding = new Holding(platform);
        holding.Begin();
        Assert.Equal((false, 1), (holding.Held!.IsShown, holding.Held.Highlighted));
        holding.Down(ShortcutModifiers.None);
        Assert.Null(holding.Held);
        Assert.Equal(holding.Tabs.C5, holding.Shown);

        holding.Begin(BrowserCommand.MostRecentTabBackward);
        Assert.Equal(holding.Tabs.C1, holding.Highlighted);
        holding.Down(holding.Control);
        Assert.NotNull(holding.Held);
        holding.Down(ShortcutModifiers.Shift);
        Assert.Equal(holding.Tabs.C1, holding.Shown);
    }

    /// Tab steps with Shift turning it around, the arrows step as the window
    /// reads, a number reaches its item, Return chooses and Escape cancels.
    [Theory]
    [MemberData(nameof(Platforms))]
    public void EachKeyMovesTheHighlightOrEndsTheHold(string platform) {
        using var holding = new Holding(platform);
        var tabs = holding.Tabs;
        holding.Begin();
        holding.Press("x");
        Assert.False(holding.Held!.IsShown);
        holding.Press(ShortcutSpecialKey.Tab);
        Assert.Equal((true, tabs.C3), (holding.Held!.IsShown, holding.Highlighted));
        holding.Press(ShortcutSpecialKey.Tab, ShortcutModifiers.Shift);
        Assert.Equal(tabs.C5, holding.Highlighted);
        holding.Press(ShortcutSpecialKey.LeftArrow);
        holding.Press(ShortcutSpecialKey.UpArrow);
        Assert.Equal(tabs.C1, holding.Highlighted);
        holding.Press("3");
        Assert.Equal(tabs.C3, holding.Highlighted);
        holding.Press("9");
        Assert.Equal(tabs.C3, holding.Highlighted);
        holding.Press(ShortcutSpecialKey.Escape);
        Assert.Equal((null, tabs.P1), (holding.Held, holding.Shown));

        holding.Begin(direction: InterfaceLayoutDirection.RightToLeft);
        holding.Press(ShortcutSpecialKey.LeftArrow);
        Assert.Equal(tabs.C3, holding.Highlighted);
        holding.Press(ShortcutSpecialKey.ReturnKey);
        Assert.Equal((null, tabs.C3), (holding.Held, holding.Shown));
    }

    /// Keys the person chose step as the ones Crest starts with do, and keys
    /// without a modifier to hold begin no hold.
    [Theory]
    [MemberData(nameof(Platforms))]
    public void AShortcutThePersonChoseStepsToo(string platform) {
        using var holding = new Holding(platform);
        holding.Send(new AssignShortcut(BrowserCommand.MostRecentTab, new("j", false, holding.Control | ShortcutModifiers.Option)));
        holding.Begin();
        Assert.Equal(holding.Control | ShortcutModifiers.Option, holding.Held!.Modifiers);
        holding.Press("j", ShortcutModifiers.Option);
        Assert.Equal(holding.Tabs.C3, holding.Highlighted);
        holding.Press("j", ShortcutModifiers.Option | ShortcutModifiers.Shift);
        Assert.Equal(holding.Tabs.C5, holding.Highlighted);
        holding.Down(holding.Control);
        Assert.Equal(holding.Tabs.C5, holding.Shown);

        holding.Send(new AssignShortcut(BrowserCommand.MostRecentTab, new(ShortcutSpecialKey.F8.Name, true, ShortcutModifiers.Shift)));
        holding.Begin();
        Assert.Null(holding.Held);
    }

    #endregion

    #region Actions - Showing

    /// The list shows by itself once the keys were held long enough, and not
    /// at all while the person turned it off.
    [Theory]
    [MemberData(nameof(Platforms))]
    public void TheListShowsOnceTheHoldLasts(string platform) {
        using var holding = new Holding(platform);
        holding.Begin();
        holding.Device.Clock.Advance(TimeSpan.FromSeconds(1));
        holding.Down(holding.Control);
        Assert.True(holding.Held!.IsShown);
        holding.Send(new ReleaseHeldRecentTabs(holding.Window));
        Assert.Equal((null, holding.Tabs.P1), (holding.Held, holding.Shown));

        holding.Send(new SetAppPreferenceSwitch(holding.Device.Workspace, AppPreferenceSwitch.ShowsRecentTabs, false));
        holding.Begin();
        Assert.Null(holding.Held);
    }

    #endregion

    #region Actions - Tabs

    /// A tab that goes while the list is held leaves it. The others keep their
    /// order, nothing joins them, and the highlight moves to the next one.
    [Theory]
    [MemberData(nameof(Platforms))]
    public void ATabThatGoesLeavesTheHeldList(string platform) {
        using var holding = new Holding(platform);
        var tabs = holding.Tabs;
        holding.Begin();
        holding.Press("3");
        holding.Send(new DeleteTab(holding.Device.Workspace, holding.Window, tabs.Space, tabs.C3));
        Assert.Equal([tabs.P1, tabs.C5, tabs.C2, tabs.C1], holding.Held!.Items.Select(item => item.FocusedTabId));
        Assert.Equal(tabs.C2, holding.Highlighted);

        holding.Send(new ShowTab(holding.Window, tabs.Space, tabs.C1));
        Assert.Equal([tabs.P1, tabs.C5, tabs.C2, tabs.C1], holding.Held!.Items.Select(item => item.FocusedTabId));
        holding.Press("w");
        Assert.Equal([tabs.P1, tabs.C5, tabs.C1], holding.Held!.Items.Select(item => item.FocusedTabId));
        Assert.Equal(tabs.C1, holding.Highlighted);

        holding.Send(new CloseWindow(holding.Window));
        Assert.Null(holding.Held);
    }

    /// The hold ends when the window comes to show another Space.
    [Theory]
    [MemberData(nameof(Platforms))]
    public void LeavingTheSpaceEndsTheHold(string platform) {
        using var holding = new Holding(platform);
        holding.Begin();
        holding.Send(new ShowSpace(holding.Window, holding.Tabs.Second));
        Assert.Null(holding.Held);
        holding.Down(ShortcutModifiers.None);
        Assert.Equal(holding.Tabs.Second, holding.Device.Space(holding.Window));
    }

    #endregion
}
