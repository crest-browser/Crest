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

    /// The person closed a tab on one device that another had cleaned up. The
    /// one that cleaned it up passes the close on as a close, not as its own
    /// cleanup, so a third that used the tab meanwhile closes it too.
    [Fact]
    public void ACloseStaysACloseOnADeviceThatCleanedTheTabUp() {
        var (space, closed, closing) = (Fixed(1_571), Fixed(1_572), Fixed(1_636));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(13), closed);
        using var away = new SyncingDevice(session, CloudHolding(session, 1_637)(1_638));

        away.Edit(workspace => new SweepExpiredRecords(workspace));
        away.MarkUploaded();
        var archived = new JsonObject {
            ["tab"] = TabValue(TabOf(closed, activated: HoursAgo(1)), space),
            ["archivedAt"] = At(HoursAgo(0)),
            ["reason"] = "closed"
        };
        away.Merge(SavedRecord(SyncRecordKind.Archive, archived, 2_000, closing),
            TombstoneRecord(SyncRecordKind.Tab, closed, space, 2_001, closing, SyncDeletionReason.Superseded, HoursAgo(0)));

        Assert.Equal("closed", away.Journal.Record(SyncRecordKind.Archive, closed)!["payload"]!["value"]!["reason"]!.GetValue<string>());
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

    /// A tab pinned or saved long before a device that was away swept it as an
    /// open tab stays where it was put, however its archive record and its
    /// deletion arrive, though nobody used it since.
    [Theory]
    [MemberData(nameof(CleanupArrivals))]
    public void ACleanupLeavesATabPinnedOrSavedLongBeforeIt(string arrival, string reason) {
        foreach (string placement in new[] { "pinned", "saved" }) {
            var (space, put, away) = (Fixed(1_555), Fixed(1_556), Fixed(1_611));
            var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), put);
            var held = FirstSpace(session)["tabs"]![0]!.AsObject();
            (held["placement"], held["positionModifiedAt"]) = (placement, At(HoursAgo(48)));
            using var device = new SyncingDevice(session, CloudHolding(session, 1_612)(1_613));

            MergeCleanup(device, TabValue(TabOf(put, activated: HoursAgo(24 * 5)), space), HoursAgo(1), away, arrival, reason);

            AssertOpen(device, space, put);
            Assert.Equal(placement, SpaceIn(device.Session, space)!["tabs"]!.AsArray()
                .Single(tab => StoredSessionCodec.Identity(tab!["id"]) == put)!["placement"]!.GetValue<string>());
        }
    }

    /// A device that still had a pinned tab in its open tabs swept it, and
    /// another took the archived copy back before this one heard of either. The
    /// tab stays pinned here, since it would be in neither place otherwise.
    [Fact]
    public void ACleanupLeavesAPinnedTabWhoseArchivedCopyIsGone() {
        var (space, pinned, away) = (Fixed(1_567), Fixed(1_568), Fixed(1_629));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), pinned);
        var held = FirstSpace(session)["tabs"]![0]!.AsObject();
        (held["placement"], held["positionModifiedAt"]) = ("pinned", At(HoursAgo(48)));
        using var device = new SyncingDevice(session, CloudHolding(session, 1_630)(1_631));

        device.Merge(TombstoneRecord(SyncRecordKind.Tab, pinned, space, 2_000, away, SyncDeletionReason.Retention, HoursAgo(1)),
            TombstoneRecord(SyncRecordKind.Archive, pinned, space, 2_001, Fixed(1_632), SyncDeletionReason.Superseded, HoursAgo(0)));

        AssertOpen(device, space, pinned);
    }

    /// The person unpinned a tab and cleanup archived it from the open tabs.
    /// A device that was away and still shows it pinned archives it too.
    [Theory]
    [MemberData(nameof(CleanupArrivals))]
    public void ACleanupArchivesATabUnpinnedBeforeItWhereItIsStillPinned(string arrival, string reason) {
        var (space, unpinned, away) = (Fixed(1_557), Fixed(1_558), Fixed(1_614));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), unpinned);
        var held = FirstSpace(session)["tabs"]![0]!.AsObject();
        (held["placement"], held["positionModifiedAt"]) = ("pinned", At(HoursAgo(48)));
        using var device = new SyncingDevice(session, CloudHolding(session, 1_615)(1_616));

        MergeCleanup(device, TabValue(TabOf(unpinned, activated: HoursAgo(24 * 5), positioned: HoursAgo(2)), space), HoursAgo(1), away, arrival,
            reason);

        AssertArchived(device, space, unpinned);
    }

    /// A cleanup the Space would not have made leaves its tab open however its
    /// archive record and its deletion arrive, also from a build that passes a
    /// cleanup it received on as a close.
    [Theory]
    [MemberData(nameof(CleanupArrivals))]
    public void AStaleCleanupLeavesATabInWhateverOrderItArrives(string arrival, string reason) {
        var (space, used, away) = (Fixed(1_559), Fixed(1_560), Fixed(1_617));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(1), used);
        using var device = new SyncingDevice(session, CloudHolding(session, 1_618)(1_619));

        MergeCleanup(device, TabValue(TabOf(used, activated: HoursAgo(24 * 5)), space), HoursAgo(0), away, arrival, reason);

        AssertOpen(device, space, used);
        Assert.Contains(Name(SyncRecordKind.Tab, used), device.Journal.Pending);
    }

    /// The person closed on another device a tab this one had taken back out of
    /// the archive. It closes here too, also when its deletion arrives first.
    [Fact]
    public void ATabTakenBackFromTheArchiveClosesWhenAnotherDeviceClosesIt() {
        var (space, closed, other) = (Fixed(1_561), Fixed(1_562), Fixed(1_620));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(1), closed);
        using var device = new SyncingDevice(session, CloudHolding(session, 1_621)(1_622));
        var tab = TabValue(TabOf(closed, activated: HoursAgo(24 * 5)), space);
        JsonObject Archived(double at, string why, ulong clock) => SavedRecord(SyncRecordKind.Archive,
            new JsonObject { ["tab"] = tab.DeepClone(), ["archivedAt"] = At(at), ["reason"] = why }, clock, other);

        device.Merge(Archived(HoursAgo(0.5), "autoCleanup", 1_000));
        AssertOpen(device, space, closed);
        device.MarkUploaded();
        device.Merge(TombstoneRecord(SyncRecordKind.Tab, closed, space, 2_001, other, SyncDeletionReason.Superseded, HoursAgo(0)));
        device.Merge(Archived(HoursAgo(0), "closed", 2_000));

        AssertArchived(device, space, closed);
    }

    /// The person closed on one device a tab another had taken back out of the
    /// archive, while it showed a page that never syncs, such as a file. No
    /// archive record says so. The tab still closes on both, and both stop
    /// writing, whether the person took it back or this device did for a
    /// cleanup its Space would not have made.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void ATabClosedOnAPageThatNeverSyncsClosesWhereItWasTakenBack(bool restored) {
        var (space, closed) = (Fixed(1_567), Fixed(1_568));
        var session = CleanupSession(space, CurrentTabCleanup.Never, HoursAgo(1), closed);
        var cloud = CloudHolding(session, 1_629);
        using var device = new SyncingDevice(session, cloud(1_630));
        using var known = new SyncingDevice(session, cloud(1_633));
        if (restored) {
            device.Edit(workspace => new CloseTab(workspace, device.Open(space, closed), space, closed));
            Settle(device, known);
            device.Edit(workspace => new RestoreArchivedTab(workspace, device.Open(space, closed), space, closed));
        } else device.Merge(SavedRecord(SyncRecordKind.Archive, new JsonObject {
            ["tab"] = TabValue(TabOf(closed, activated: HoursAgo(24 * 5)), space),
            ["archivedAt"] = At(HoursAgo(0)),
            ["reason"] = "autoCleanup"
        }, 1_000, Fixed(1_634)));
        Settle(device, known);
        var elsewhere = known.Session;
        FirstSpace(elsewhere)["tabs"]!.AsArray().Single(tab => StoredSessionCodec.Identity(tab!["id"]) == closed)!["url"] = "file:///notes.pdf";
        using var other = new SyncingDevice(elsewhere, known.Journal);

        other.Edit(workspace => new CloseTab(workspace, other.Open(space, closed), space, closed));
        for (var sent = 0; sent < SyncTabCleanups.MaximumOutlived; sent++) {
            device.Merge(Pending(other.Journal));
            other.MarkUploaded();
            other.Merge(Pending(device.Journal));
            device.MarkUploaded();
        }
        Settle(device, other);

        foreach (var synced in new[] { device, other }) Assert.DoesNotContain(closed, Ids(SpaceIn(synced.Session, space)!["tabs"]));
    }

    /// A deletion whose archive record never comes keeps the tab's record
    /// beside it for a month and no longer.
    [Fact]
    public void ATabsRecordLeavesItsDeletionOnceItsArchiveRecordIsOverdue() {
        var (space, closed) = (Fixed(1_569), Fixed(1_570));
        var session = CleanupSession(space, CurrentTabCleanup.Never, HoursAgo(1), closed);
        var journal = CloudHolding(session, 1_635)(1_636);
        FirstSpace(session)["tabs"] = new JsonArray();
        var (arrived, month) = (HoursAgo(0), NativeSyncJournal.KeepsBeforeDeletion.TotalSeconds);

        journal.Merge([TombstoneRecord(SyncRecordKind.Tab, closed, space, 1_000, Fixed(1_637), SyncDeletionReason.Superseded, arrived)], arrived);
        foreach (var (later, keeps) in new[] { (month, true), (month + 1, false) }) {
            journal.Stage(session, SyncDeletionReason.Superseded, arrived + later);
            var deletion = journal.Record(SyncRecordKind.Tab, closed)!;
            Assert.NotNull(deletion["tombstone"]);
            Assert.Equal(keeps, deletion.ContainsKey("beforeDeletion"));
        }
        Assert.DoesNotContain(Name(SyncRecordKind.Tab, closed), journal.Pending);
    }

    /// A device that was away renames a Space under the cleanup it left. The
    /// cleanup the person chose meanwhile stays, with the new name, also when
    /// an earlier build that doesn't date the choice made it.
    [Theory]
    [InlineData(true)]
    [InlineData(false)]
    public void ACleanupTheSpaceChoseOutlivesAStaleDevicesEditOfTheSpace(bool dated) {
        var (space, kept) = (Fixed(1_563), Fixed(1_564));
        var stale = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(24 * 5), kept);
        var chosen = dated ? stale : CleanupSession(space, CurrentTabCleanup.Never, HoursAgo(24 * 5), kept);
        using var inUse = new SyncingDevice(chosen, CloudHolding(chosen, 1_623)(1_624));
        using var away = new SyncingDevice(stale, ClockAhead(CloudHolding(stale, 1_623)(1_625), by: 100));

        if (dated)
            inUse.Edit(workspace => new SetBrowsingPreferences(workspace, space, CurrentTabCleanup.Never, ContentBlockingPolicy.Balanced,
                StoredSessionCodec.DefaultBrowsingPreferences.DataRetention));
        away.Edit(workspace => new SetSpaceIdentity(workspace, space, "Renamed", "sparkles", SpaceAccent.Indigo));
        Settle(inUse, away);

        foreach (var device in new[] { inUse, away }) {
            var held = SpaceIn(device.Session, space)!;
            Assert.Equal("Renamed", held["name"]!.GetValue<string>());
            Assert.Equal(CurrentTabCleanup.Never.Name, held["browsingPreferences"]!["currentTabCleanupPolicy"]!.GetValue<string>());
        }
    }

    /// The person goes back to the cleanup every Space starts with, from one an
    /// earlier build didn't date. Every device takes it.
    [Fact]
    public void GoingBackToTheStartingCleanupReachesADeviceWithAnUndatedChoice() {
        var (space, tab) = (Fixed(1_569), Fixed(1_570));
        var session = CleanupSession(space, CurrentTabCleanup.Never, HoursAgo(1), tab);
        var cloud = CloudHolding(session, 1_633);
        using var changed = new SyncingDevice(session, cloud(1_634));
        using var other = new SyncingDevice(session, cloud(1_635));

        changed.Edit(workspace => new SetBrowsingPreferences(workspace, space, CurrentTabCleanup.After12Hours, ContentBlockingPolicy.Balanced,
            StoredSessionCodec.DefaultBrowsingPreferences.DataRetention));
        Settle(changed, other);

        foreach (var device in new[] { changed, other })
            Assert.Equal(CurrentTabCleanup.After12Hours.Name,
                SpaceIn(device.Session, space)!["browsingPreferences"]!["currentTabCleanupPolicy"]!.GetValue<string>());
    }

    /// A tab cleaned up everywhere stays closed once its archived copy goes,
    /// whether that ran out of time or the person deleted it.
    [Theory]
    [InlineData("retention")]
    [InlineData("explicitDelete")]
    public void ATabCleanedUpStaysClosedOnceItsArchivedCopyGoes(string reason) {
        var (space, gone, away) = (Fixed(1_565), Fixed(1_566), Fixed(1_626));
        var session = CleanupSession(space, CurrentTabCleanup.After12Hours, HoursAgo(13), gone);
        using var device = new SyncingDevice(session, CloudHolding(session, 1_627)(1_628));

        device.Merge(TombstoneRecord(SyncRecordKind.Tab, gone, space, 2_000, away, SyncDeletionReason.Superseded, HoursAgo(0)),
            TombstoneRecord(SyncRecordKind.Archive, gone, space, 2_001, away, SyncDeletionReason.Named(reason)!, HoursAgo(0)));

        var held = SpaceIn(device.Session, space)!;
        Assert.DoesNotContain(gone, Ids(held["tabs"]));
        Assert.DoesNotContain(gone, ArchivedIds(held["archivedTabs"]));
    }

    #endregion

    #region Actions - Cleanup fixtures

    /// Each way a cleanup's archive record and its deletion reach a device, and
    /// the reason the deletion gives: earlier builds pass a cleanup they
    /// received on as a close.
    public static TheoryData<string, string> CleanupArrivals { get; } = new() {
        { "together", "retention" }, { "together", "superseded" },
        { "archive first", "retention" }, { "archive first", "superseded" },
        { "deletion first", "retention" }, { "deletion first", "superseded" }
    };

    /// Merges the cleanup of `tab`, a tab's value as the device `away` knew it,
    /// archived `at` seconds after 1970, into `device` in the order `arrival`
    /// names, the deletion given for `reason`.
    private static void MergeCleanup(SyncingDevice device, JsonObject tab, double at, Guid away, string arrival, string reason) {
        var (id, space) = (StoredSessionCodec.Identity(tab["id"]), StoredSessionCodec.Identity(tab["spaceID"]));
        var archived = SavedRecord(SyncRecordKind.Archive,
            new JsonObject { ["tab"] = tab, ["archivedAt"] = At(at), ["reason"] = "autoCleanup" }, 1_000, away);
        var deleted = TombstoneRecord(SyncRecordKind.Tab, id, space, 2_000, away, SyncDeletionReason.Named(reason)!, at);
        JsonObject[][] batches = arrival switch {
            "together" => [[archived, deleted]],
            "archive first" => [[archived], [deleted]],
            _ => [[deleted], [archived]]
        };
        foreach (var batch in batches) device.Merge(batch);
    }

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

    /// Asserts that `device` holds `tab` in the archive of `space` and not open.
    private static void AssertArchived(SyncingDevice device, Guid space, Guid tab) {
        var held = SpaceIn(device.Session, space)!;
        Assert.DoesNotContain(tab, Ids(held["tabs"]));
        Assert.Contains(tab, ArchivedIds(held["archivedTabs"]));
    }

    #endregion
}
