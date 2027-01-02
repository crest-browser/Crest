using CrestCore.Application;
using CrestCore.Contracts;

using Xunit;

using static CrestCore.Tests.SessionFixtures;
using static CrestCore.Tests.StorageFixtures;
using static CrestCore.Tests.SyncFixtures;

namespace CrestCore.Tests;

/// The contract every sync engine speaks: the core decides what is sent, in
/// what order and what the cloud's answer means, so an engine that only
/// carries records keeps devices the same.
[Collection(nameof(WallClockStorage))]
public sealed class SyncEngineTests {
    #region Actions - Tests

    /// Each seed is one story of edits on several devices while connections
    /// drop, answers are lost, late or repeated, and records are refused.
    [Theory]
    [InlineData(1, 2)]
    [InlineData(2, 2)]
    [InlineData(3, 3)]
    [InlineData(4, 3)]
    public void DevicesEndUpTheSameThroughAnEngineThatFails(int seed, int count) {
        var random = new Random(seed);
        var cloud = new PretendCloud();
        var document = SavedSession().Document;
        var devices = Enumerable.Range(0, count).Select(_ => new PretendDevice(document, cloud, random)).ToArray();
        try {
            foreach (var device in devices) device.Engine.IsUnreliable = true;
            for (int step = 0; step < 120; step++) {
                var device = devices[random.Next(count)];
                switch (random.Next(4)) {
                    case 0: device.Edit($"Step {step}"); break;
                    case 1: device.Engine.Download(); break;
                    case 2: device.Engine.Exchange(random.Next(1, 9)); break;
                    default: device.Engine.Upload(random.Next(1, 9)); break;
                }
            }

            foreach (var device in devices) device.Engine.IsUnreliable = false;
            Settle(devices, cloud);

            foreach (var device in devices) {
                Assert.Equal(devices[0].Content(), device.Content());
                Assert.Empty(device.App.Query(new PendingUploads()).Records);
            }
        } finally {
            foreach (var device in devices) device.Dispose();
        }
    }

    [Fact]
    public void WhatAPersonSeesFirstIsSentFirst() {
        using var device = new PretendDevice(SavedSession().Document, new PretendCloud(), new Random(5));

        var kinds = Offer(device, 1000).Uploads.Select(upload => upload.Record.Kind).ToArray();

        Assert.Contains(SyncRecordKind.Tab, kinds);
        Assert.Contains(SyncRecordKind.History, kinds);
        Assert.Equal(kinds.OrderBy(kind => kind.SentLast), kinds);
        Assert.Equal(2, Offer(device, 2).Uploads.Count);
        Assert.Equal(kinds.Length, Offer(device, 2).Waiting);
    }

    [Fact]
    public void ARecordTheCloudLostIsSentAsNew() {
        var cloud = new PretendCloud();
        using var device = new PretendDevice(SavedSession().Document, cloud, new Random(6));
        while (device.Engine.Upload(50) > 0) { }
        var tab = device.Tab;
        cloud.Remove(tab);
        device.Rename("Renamed after the cloud lost it");

        device.Engine.Upload(50);
        Assert.Null(cloud.Holding(tab));
        Assert.Null(Assert.Single(Offer(device, 50).Uploads).Over);
        device.Engine.Upload(50);

        Assert.NotNull(cloud.Holding(tab));
        Assert.Empty(Offer(device, 50).Uploads);
    }

    /// A newer build's record stands, whether its fields arrived first or the
    /// cloud answers with it.
    [Fact]
    public void ACopyANewerBuildWroteIsNeverReplaced() {
        var cloud = new PretendCloud();
        using var device = new PretendDevice(SavedSession().Document, cloud, new Random(7));
        while (device.Engine.Upload(50) > 0) { }
        var held = cloud.Holding(device.Tab)!;
        var newest = cloud.Save(held.Record with { Schema = SyncRecordBody.NewestSchema + 1 });
        device.Rename("Written by an older build");

        Assert.Equal(1, device.Engine.Upload(50));
        Assert.Empty(Offer(device, 50).Uploads);
        device.Rename("And again");
        Assert.Empty(Offer(device, 50).Uploads);

        Assert.Same(newest, cloud.Holding(device.Tab));
        Assert.False(device.App.Query(new CloudTransport()).RequiresFullPull);
    }

    [Fact]
    public void ACopyTheEngineCannotReadIsLeftUntilTheRecordChanges() {
        var cloud = new PretendCloud();
        using var device = new PretendDevice(SavedSession().Document, cloud, new Random(8));
        while (device.Engine.Upload(50) > 0) { }
        device.Rename("Mine");
        var fields = PretendCloud.Fields(cloud.Holding(device.Tab)!) with { SchemaVersion = null };

        var unread = new SettleUploads([], [new(device.Tab, Record: null, fields)], [], []);

        Assert.Single(Offer(device, 50).Uploads);
        device.App.Send(unread);
        Assert.Empty(Offer(device, 50).Uploads);

        device.Rename("Mine again");
        Assert.Single(Offer(device, 50).Uploads);
        device.Rename("Mine while the answer was under way");
        device.App.Send(unread);
        Assert.Single(Offer(device, 50).Uploads);
    }

    [Fact]
    public void ThisDevicesCopyGoesOverNewerOnesWhenThePersonChoseIt() {
        var cloud = new PretendCloud();
        var document = SavedSession().Document;
        using var chosen = new PretendDevice(document, cloud, new Random(9));
        using var other = new PretendDevice(document, cloud, new Random(9));
        other.Rename("Theirs");
        while (other.Engine.Upload(50) > 0) { }
        chosen.Rename("Mine");
        chosen.App.Send(new OverwriteCloud([.. cloud.Records.Select(held => held.Record)]));
        chosen.App.Send(new ResetCloudTransport(OverwritesCloud: true));

        while (chosen.Engine.Upload(50) > 0) { }
        Settle([chosen, other], cloud);

        Assert.False(chosen.App.Query(new CloudTransport()).OverwritesCloud);
        Assert.Contains("Mine", chosen.Content(), StringComparison.Ordinal);
        Assert.Equal(chosen.Content(), other.Content());
    }

    /// A long run in one direction never keeps the other waiting, and a record
    /// the cloud always refuses holds up no other.
    [Fact]
    public void DownloadsAndUploadsTakeTurns() {
        var cloud = new PretendCloud();
        var document = SavedSession().Document;
        var visits = document["session"]!["spaces"]![0]!["history"]!.AsArray();
        for (int visit = 0; visit < SyncExchange.TurnSize; visit++) {
            var added = visits[0]!.DeepClone();
            added["id"] = Guid.NewGuid().ToString().ToUpperInvariant();
            added["url"] = $"https://example.com/{visit}";
            visits.Add(added);
        }
        using var device = new PretendDevice(document, cloud, new Random(10));
        var refused = device.Tab;
        device.Engine.Refuses = record => PretendCloud.Reference(record) == refused;

        Assert.Equal(0, Progress(device)?.Sent);
        // With no bookmark, a download tells first what to save over.
        Assert.Equal([SyncMove.Download, SyncMove.Upload, SyncMove.Download, SyncMove.Upload, SyncMove.Finish], device.Engine.Exchange(200));
        Assert.Equal(refused, Assert.Single(device.App.Query(new PendingUploads()).Records));
        Assert.True(Progress(device)?.Sent > SyncExchange.TurnSize);

        // With one, what the person did goes first.
        device.Engine.Refuses = _ => false;
        Assert.Equal([SyncMove.Upload, SyncMove.Download, SyncMove.Finish], device.Engine.Exchange(200));
        Assert.Null(Progress(device));
    }

    [Fact]
    public void AnExchangeRecoversWithEverythingOrWaitsForTheDecision() {
        var cloud = new PretendCloud();
        using var device = new PretendDevice(SavedSession().Document, cloud, new Random(11));
        device.Engine.Exchange(200);
        var unreadable = cloud.Holding(device.Tab)!.Record with { Body = [1] };
        Assert.Throws<Rejected>(() => device.App.Send(new TakeWholeCloud([unreadable])));

        Assert.Empty(Offer(device, 50).Uploads);
        Assert.Equal([SyncMove.DownloadEverything, SyncMove.Download, SyncMove.Finish], device.Engine.Exchange(200));
        device.App.Send(new ObserveCloudAccountChange(CloudAccountTransition.SwitchAccounts));
        device.Rename("Left here");
        Assert.Empty(Offer(device, 50).Uploads);
        Assert.Equal([SyncMove.Pause], device.Engine.Exchange(200));
    }

    #endregion

    #region Actions - Fixtures

    private static UploadsOffered Offer(PretendDevice device, int most) =>
        device.App.Send(new OfferUploads(most)).OfType<UploadsOffered>().Single();

    private static SyncUploadProgress? Progress(PretendDevice device) =>
        device.App.SyncExchange.Progress(device.App.Query(new PendingUploads()).Records.Count);

    /// Lets every device send and take everything until nothing changes.
    private static void Settle(IReadOnlyList<PretendDevice> devices, PretendCloud cloud) {
        long before;
        int rounds = 0;
        do {
            Assert.True(++rounds < 30, "The devices never agree.");
            before = cloud.LastSave;
            foreach (var device in devices) {
                Assert.Equal(SyncMove.Finish, device.Engine.Exchange(50)[^1]);
            }
        } while (cloud.LastSave != before);
        foreach (var device in devices) device.Engine.Download();
    }

    #endregion
}
