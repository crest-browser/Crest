using System.Text.Json.Nodes;

using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

namespace CrestCore.Tests;

/// What a synced field a later build added keeps where an earlier build could
/// not hold it: in a session that build saved, and in a copy it wrote.
public sealed partial class BrowserContractsTests {
    #region Actions - Tests

    /// An earlier build kept a group's Tidy mark in its journal, as it keeps
    /// any member it does not know, but saved the group without it. Updating
    /// takes the mark from the journal, so the group uploads nothing it did
    /// not change and still merges a peer's edit, and deleting it still
    /// deletes it on the peer.
    [Fact]
    public void AnUpdateTakesATidyMarkTheEarlierSessionKeptOnlyInItsJournal() {
        var (space, folder, first, second, loose) = (Fixed(1_820), Fixed(1_821), Fixed(1_822), Fixed(1_823), Fixed(1_824));
        var edited = GroupOf(folder, "Reading list");
        edited["isCollapsed"] = true;
        edited["collapseModifiedAt"] = At(900);
        var legacy = SessionOf(SpaceOf(space, Fixed(1_825), folders: [edited], tabs: [
            TabOf(first, folder: folder), TabOf(second, folder: folder), TabOf(loose)
        ]));
        var synced = legacy.DeepClone().AsObject();
        SpaceIn(synced, space)!["folders"]![0]!["madeByTidy"] = true;
        var acknowledged = new JournalUnderTest(Fixed(1_826));
        acknowledged.Stage(synced);
        acknowledged.MarkUploaded();
        using var directory = new StorageDirectory();
        WriteStoredFile(directory.File, Canonical(legacy), acknowledged.Document);
        using var peer = new SyncingDevice(synced, Fixed(1_827));
        peer.MarkUploaded();
        peer.Edit(workspace => new RenameTab(workspace, space, loose, "From the peer"));

        using var app = new CrestApp(new AppConfiguration(directory.Path, DevicePlatform.Desktop));
        var (upgraded, opened) = TestWorkspaces.OpenStored(app);
        Assert.True(Assert.Single(opened.OfType<WorkspaceOpened>().Single().Session.Spaces.Single().Folders).MadeByTidy);
        app.SettleSync();
        app.Send(new MergeSyncRecords([.. Pending(peer.Journal).Select(Cloud)]));

        var stored = StoredSessionCodec.DecodeSession(StoredCore(StoredParts(directory.File))).Spaces.Single();
        var restored = Assert.Single(stored.Folders);
        Assert.Equal((folder, "Reading list", true, true), (restored.Id, restored.Title, restored.IsCollapsed, restored.MadeByTidy));
        Assert.Equal([first, second], stored.Tabs.Where(tab => tab.FolderId == folder).Select(tab => tab.Id));
        Assert.Equal("From the peer", stored.Tabs.Single(tab => tab.Id == loose).CustomTitle);
        Assert.DoesNotContain(new SyncRecordReference(SyncRecordKind.Folder, folder), app.Query(new PendingUploads()).Records);

        app.Send(new DeleteFolder(upgraded, space, folder));
        app.SettleSync();
        var deletion = new JournalUnderTest(app.StoredSync!.Snapshot);
        Assert.NotNull(deletion.Record(SyncRecordKind.Folder, folder)!["tombstone"]);
        var after = SpaceIn(peer.Merge(Pending(deletion)), space)!;
        Assert.Empty(after["folders"]!.AsArray());
        Assert.Equal(3, after["tabs"]!.AsArray().Count);
    }

    /// An earlier build that never held a group's Tidy mark renames the group
    /// and writes it without the mark, beside a member a later build added
    /// that this one does not know. The merge keeps the mark this device
    /// holds and the later build's member, and both ride on the copy this
    /// device writes once the group changes here. That build's explicit
    /// deletion still deletes the group.
    [Fact]
    public void ACopyAnEarlierBuildWroteKeepsTheTidyMarkAndWhatALaterBuildAdded() {
        var (space, group, first, second) = (Fixed(1_830), Fixed(1_831), Fixed(1_832), Fixed(1_833));
        string earlierDevice = Fixed(1_836).ToString("D").ToUpperInvariant();
        var tidied = GroupOf(group, "Reading list");
        tidied["madeByTidy"] = true;
        using var device = new SyncingDevice(SessionOf(SpaceOf(space, Fixed(1_834), folders: [tidied],
            tabs: [TabOf(first, folder: group), TabOf(second, folder: group)])), Fixed(1_835));
        device.MarkUploaded();
        var renamed = device.Journal.Record(SyncRecordKind.Folder, group)!.DeepClone().AsObject();
        var written = renamed["payload"]!["value"]!.AsObject();
        Assert.True(written.Remove("madeByTidy"));
        written["title"] = "Lisbon";
        written["futureNote"] = "kept";
        renamed["version"] = new JsonObject { ["logicalClock"] = device.Journal.Clock + 1, ["deviceID"] = earlierDevice };

        var merged = StoredSessionCodec.DecodeFolder(Assert.Single(SpaceIn(device.Merge(renamed), space)!["folders"]!.AsArray())!);
        Assert.Equal(("Lisbon", true), (merged.Title, merged.MadeByTidy));
        device.Edit(workspace => new RenameFolder(workspace, space, group, "Porto"));
        var held = device.Journal.Value(SyncRecordKind.Folder, group)!;
        Assert.Equal(("Porto", true, "kept"),
            (held["title"]!.GetValue<string>(), held["madeByTidy"]!.GetValue<bool>(), held["futureNote"]!.GetValue<string>()));
        Assert.Contains(Name(SyncRecordKind.Folder, group), device.Journal.Pending);

        var deleted = new JsonObject {
            ["id"] = renamed["id"]!.DeepClone(),
            ["spaceID"] = renamed["spaceID"]!.DeepClone(),
            ["tombstone"] = new JsonObject { ["reason"] = "explicitDelete", ["deletedAt"] = 800000060.0 },
            ["version"] = new JsonObject { ["logicalClock"] = device.Journal.Clock + 1, ["deviceID"] = earlierDevice }
        };
        var after = SpaceIn(device.Merge(deleted), space)!;
        Assert.Empty(after["folders"]!.AsArray());
        Assert.Equal(2, after["tabs"]!.AsArray().Count);
    }

    #endregion
}
