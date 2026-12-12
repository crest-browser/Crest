using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// How current-tab cleanup travels: a device that was away cleans up from an
/// old copy before it hears from the cloud, and what it archived must never
/// close a tab its Space still keeps on another device.
public sealed partial class BrowserContractsTests {
    #region Actions - Cleanup

    /// A device that was away sweeps at launch, before it hears that another
    /// device used the tab an hour ago. The tab stays open on both, whichever
    /// device's clock is ahead, and neither keeps an archived copy.
    [Theory]
    [InlineData(0)]
    [InlineData(100)]
    public void AStaleDevicesCleanupLeavesATabAnotherDeviceUsedSince(int clockAhead) {
        var (space, used) = (Fixed(1_500), Fixed(1_501));
        var stale = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), used);
        var cloud = CloudHolding(stale, 1_590);
        using var inUse = new SyncingDevice(CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(1), used), cloud(1_591));
        using var away = new SyncingDevice(stale, ClockAhead(cloud(1_592), by: clockAhead));

        away.Edit(workspace => new SweepExpiredRecords(workspace));
        Assert.Contains(used, ArchivedIds(SpaceIn(away.Session, space)!["archivedTabs"]));
        Settle(inUse, away);

        foreach (var device in new[] { inUse, away }) AssertOpen(device, space, used);
    }

    /// The person chose to never archive tabs while a device was away under
    /// the twelve hours every Space starts with. That device sweeps every tab
    /// it knows before it hears of the choice, though nobody used them since,
    /// and its archives and deletions reach the others in separate batches,
    /// in either order. Every tab stays open, and the device that was away
    /// opens them again.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void ACleanupUnderASettingTheSpaceLeftKeepsEveryTabOpen(bool archivesFirst) {
        var space = Fixed(1_510);
        Guid[] tabs = [.. Enumerable.Range(1_511, 12).Select(Fixed)];
        var stale = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), tabs);
        var cloud = CloudHolding(stale, 1_593);
        using var inUse = new SyncingDevice(stale, cloud(1_594));
        using var away = new SyncingDevice(stale, ClockAhead(cloud(1_595), by: 100));
        inUse.Edit(workspace => new SetBrowsingPreferences(workspace, space, CurrentTabCleanup.Never, ContentBlockingPolicy.Balanced,
            StoredSessionCodec.DefaultBrowsingPreferences.DataRetention));

        away.Edit(workspace => new SweepExpiredRecords(workspace));
        var swept = Pending(away.Journal).ToLookup(record => record["tombstone"] is null);
        away.MarkUploaded();
        Assert.Equal(tabs.Length, swept[false].Count());
        foreach (var batch in archivesFirst ? new[] { true, false } : [false, true]) {
            inUse.Merge(swept[batch]);
            AssertOpen(inUse, space, tabs);
        }
        Settle(inUse, away);

        foreach (var device in new[] { inUse, away }) AssertOpen(device, space, tabs);
    }

    /// A tab nobody used for as long as its Space asks is archived on every
    /// device by the first that sweeps it, whatever the others last did with it.
    [Fact]
    public void ACleanupArchivesATabNobodyUsedForTheSpacesLifetimeEverywhere() {
        var (space, idle) = (Fixed(1_530), Fixed(1_531));
        var known = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), idle);
        var cloud = CloudHolding(known, 1_596);
        using var other = new SyncingDevice(CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(13), idle), cloud(1_597));
        using var sweeping = new SyncingDevice(known, cloud(1_598));

        sweeping.Edit(workspace => new SweepExpiredRecords(workspace));
        Settle(other, sweeping);

        foreach (var device in new[] { other, sweeping }) {
            var held = SpaceIn(device.Session, space)!;
            Assert.DoesNotContain(idle, Ids(held["tabs"]));
            Assert.Contains(idle, ArchivedIds(held["archivedTabs"]));
        }
    }

    /// A device that takes a cleanup's archive before the deletion that comes
    /// with it passes the deletion on as a cleanup's, not as a close, so a third
    /// device still weighs it by when the tab was used there.
    [Fact]
    public void ACleanupStaysACleanupOnTheDevicesItReaches() {
        var (space, idle) = (Fixed(1_535), Fixed(1_536));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), idle);
        var cloud = CloudHolding(session, 1_605);
        using var receiving = new SyncingDevice(session, cloud(1_606));
        using var sweeping = new SyncingDevice(session, cloud(1_607));

        sweeping.Edit(workspace => new SweepExpiredRecords(workspace));
        receiving.Merge(sweeping.Journal.Record(SyncRecordKind.Archive, idle)!);

        Assert.Equal(SyncDeletionReason.Retention.Name,
            receiving.Journal.Record(SyncRecordKind.Tab, idle)!["tombstone"]!["reason"]!.GetValue<string>());
    }

    /// A device that kept a tab from a stale cleanup took its archive record
    /// back. The cleanup's deletion of the tab still arrives there later, from
    /// a build that passes it on as a close, or dated by a merge long after the
    /// cleanup, and at a later version. The tab stays open and is written past
    /// the deletion: closing it would leave it in neither the sidebar nor the
    /// archive. A close the person makes afterwards still closes it.
    [Theory]
    [InlineData("superseded")]
    [InlineData("retention")]
    public void ATabKeptFromACleanupOutlivesItsLateDeletionUntilThePersonClosesIt(string reason) {
        var (space, kept, away) = (Fixed(1_537), Fixed(1_538), Fixed(1_608));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(13), kept);
        using var inUse = new SyncingDevice(session, CloudHolding(session, 1_609)(1_610));
        var tab = TabValue(TabOf(kept, activated: HoursAgo(24 * 5)), space);
        JsonObject Archived(double at, string why, ulong clock) => SavedRecord(SyncRecordKind.Archive,
            new JsonObject { ["tab"] = tab.DeepClone(), ["archivedAt"] = At(at), ["reason"] = why }, clock, away);

        inUse.Merge(Archived(HoursAgo(3), "autoCleanup", 1_000));
        AssertOpen(inUse, space, kept);
        inUse.Merge(TombstoneRecord(SyncRecordKind.Tab, kept, space, 2_000, away, SyncDeletionReason.Named(reason)!, HoursAgo(0)));
        AssertOpen(inUse, space, kept);
        Assert.Contains(Name(SyncRecordKind.Tab, kept), inUse.Journal.Pending);
        Assert.True(SyncVersionOf(inUse.Journal.Version(Name(SyncRecordKind.Tab, kept))).Clock > 2_000);

        inUse.Merge(TombstoneRecord(SyncRecordKind.Tab, kept, space, 3_001, away, SyncDeletionReason.Superseded, HoursAgo(0)),
            Archived(HoursAgo(0), "closed", 3_000));
        var held = SpaceIn(inUse.Session, space)!;
        Assert.DoesNotContain(kept, Ids(held["tabs"]));
        Assert.Contains(kept, ArchivedIds(held["archivedTabs"]));
    }

    /// Closing a tab is the person's word, not cleanup's: it closes on every
    /// device though another used it an hour ago and the Space never archives.
    [Fact]
    public void ATabThePersonClosedClosesEverywhereHoweverRecentlyItWasUsed() {
        var (space, closed) = (Fixed(1_540), Fixed(1_541));
        var session = CleanupSession(space, CurrentTabCleanup.Never, HoursAgo(1), closed);
        var cloud = CloudHolding(session, 1_599);
        using var other = new SyncingDevice(session, cloud(1_600));
        using var closing = new SyncingDevice(session, cloud(1_601));

        closing.Edit(workspace => new CloseTab(workspace, closing.Open(space, closed), space, closed));
        Settle(other, closing);

        foreach (var device in new[] { other, closing }) {
            var held = SpaceIn(device.Session, space)!;
            Assert.DoesNotContain(closed, Ids(held["tabs"]));
            Assert.Contains(closed, ArchivedIds(held["archivedTabs"]));
        }
    }

    /// Cleanup only ever takes open tabs, so one another device pinned before
    /// hearing of the sweep stays pinned, however long nobody used it.
    [Fact]
    public void AStaleDevicesCleanupLeavesATabAnotherDevicePinned() {
        var (space, pinned) = (Fixed(1_550), Fixed(1_551));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), pinned);
        var cloud = CloudHolding(session, 1_602);
        using var pinning = new SyncingDevice(session, cloud(1_603));
        using var away = new SyncingDevice(session, ClockAhead(cloud(1_604), by: 100));

        pinning.Edit(workspace => new MoveTab(workspace, space, pinned, TabPlacement.Pinned, null, null, LeavesSplit: false));
        away.Edit(workspace => new SweepExpiredRecords(workspace));
        Settle(pinning, away);

        foreach (var device in new[] { pinning, away }) {
            AssertOpen(device, space, pinned);
            Assert.Equal("pinned", SpaceIn(device.Session, space)!["tabs"]!.AsArray()
                .Single(tab => StoredSessionCodec.Identity(tab!["id"]) == pinned)!["placement"]!.GetValue<string>());
        }
    }

    #endregion

    #region Actions - Cleanup fixtures

    private static double HoursAgo(double hours) => DateTimeOffset.UtcNow.AddHours(-hours).ToUnixTimeSeconds();

    /// A session of one Space that archives open tabs as `cleanup` says,
    /// holding `tabs`, last used `activated` seconds after 1970.
    private static JsonObject CleanupSession(Guid space, CurrentTabCleanup cleanup, double activated, params Guid[] tabs) {
        var held = SpaceOf(space, Fixed(1_589), tabs: tabs.Select(tab => TabOf(tab, url: $"https://example.com/{tab:N}", activated: activated)));
        held["browsingPreferences"] = StoredSessionCodec.Encode(
            StoredSessionCodec.DefaultBrowsingPreferences with { CurrentTabCleanup = cleanup });
        return SessionOf(held);
    }

    /// Asserts that `device` holds each of `tabs` open in `space`, and none of
    /// them in its archive.
    private static void AssertOpen(SyncingDevice device, Guid space, params Guid[] tabs) {
        var held = SpaceIn(device.Session, space)!;
        Assert.Empty(tabs.Except(Ids(held["tabs"])));
        Assert.Empty(tabs.Intersect(ArchivedIds(held["archivedTabs"])));
    }

    #endregion
}
