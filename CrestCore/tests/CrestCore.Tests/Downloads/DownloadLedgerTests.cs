using CrestCore.Application;
using CrestCore.Contracts;
using CrestCore.Domain;

using Xunit;

namespace CrestCore.Tests;

public sealed class DownloadLedgerTests {
    private static readonly Guid Work = Guid.NewGuid(), Personal = Guid.NewGuid();
    private static readonly DateTimeOffset Epoch = StoredSessionCodec.ReferenceEpoch;
    private static readonly TimeSpan Day = TimeSpan.FromDays(1);

    private static Guid Begin(DownloadLedger ledger, Guid profile, string filename = "file.pdf", DateTimeOffset? createdAt = null,
        bool acknowledged = false) => ledger.Begin(Guid.NewGuid(), profile, filename, createdAt ?? Epoch, acknowledged).Id;

    [Fact]
    public void TaskbarProgressWeightsDownloadsAcrossProfilesAndClearsWhenTheyStop() {
        using var app = new CrestApp(new AppConfiguration(null, DevicePlatform.Windows));
        var work = Guid.NewGuid();
        var personal = Guid.NewGuid();
        app.Send(new BeginDownload(work, Work, "work.pdf", Epoch, IsAcknowledged: false));
        app.Send(new BeginDownload(personal, Personal, "personal.pdf", Epoch, IsAcknowledged: false));
        app.Send(new SetDownloadDestination(work, Path.Combine(Path.GetTempPath(), "work.pdf"), "work.pdf"));
        app.Send(new SetDownloadDestination(personal, Path.Combine(Path.GetTempPath(), "personal.pdf"), "personal.pdf"));
        app.Send(new RecordDownloadTransfer(work, new(50, 100, null, null, false), 0.5));

        Assert.Equal(new TaskbarDownloadProgress(2, true, null), app.Query(new TaskbarDownloads()));
        app.Send(new RecordDownloadTransfer(personal, new(50, 300, null, null, false), 1.0 / 6));
        Assert.Equal(new TaskbarDownloadProgress(2, true, 0.25), app.Query(new TaskbarDownloads()));

        Assert.Equal(0.50, app.Query(new DownloadBadge(Work)).Progress);
        app.Send(new RecordDownloadTransfer(work, new(long.MaxValue, long.MaxValue, null, null, false), 1));
        Assert.Equal(1.0, app.Query(new DownloadBadge(Work)).Progress);
        app.Send(new FinishDownload(work, long.MaxValue));
        Assert.Equal(new TaskbarDownloadProgress(1, true, 0.17), app.Query(new TaskbarDownloads()));
        Assert.Null(app.Query(new DownloadBadge(Work)).Progress);
        app.Send(new CancelDownload(personal, "Canceled."));
        Assert.Equal(new TaskbarDownloadProgress(0, false, null), app.Query(new TaskbarDownloads()));
    }

    [Fact]
    public void ExpiryIsProfileScopedStrictAndNeverRemovesLiveTransfers() {
        var ledger = new DownloadLedger();
        DateTimeOffset now = Epoch + 1_000 * Day;
        TimeSpan lifetime = 30 * Day;
        var expired = Begin(ledger, Work, createdAt: now - lifetime - TimeSpan.FromSeconds(1));
        ledger.Finish(expired, null);
        var boundary = Begin(ledger, Work, createdAt: now - lifetime);
        ledger.Cancel(boundary, "Canceled.");
        var active = Begin(ledger, Work, createdAt: now - lifetime - TimeSpan.FromSeconds(1));
        var blocked = Begin(ledger, Work, createdAt: now - lifetime - TimeSpan.FromSeconds(1));
        ledger.BlockAutomaticDownload(blocked);
        var otherProfile = Begin(ledger, Personal, createdAt: Epoch);
        ledger.Finish(otherProfile, null);

        var removed = ledger.RemoveExpired([new(Work, lifetime)], now);

        Assert.Equal([blocked, expired], removed.Select(item => item.Id));
        Assert.Equal([otherProfile, active, boundary], ledger.Items.Select(item => item.Id));
    }

    [Fact]
    public void TheShortestRetentionOfSpacesSharingAProfileWinsAndForeverKeepsRecords() {
        var ledger = new DownloadLedger();
        DateTimeOffset now = Epoch + 1_000 * Day;
        var weekOld = Begin(ledger, Work, createdAt: now - 8 * Day);
        ledger.Finish(weekOld, null);
        var ancient = Begin(ledger, Personal, createdAt: Epoch);
        ledger.Finish(ancient, null);

        Assert.Empty(ledger.RemoveExpired([new(Work, 30 * Day), new(Work, null), new(Personal, null)], now));
        Assert.Equal([weekOld], ledger.RemoveExpired([new(Work, 30 * Day), new(Work, 7 * Day), new(Work, null)], now).Select(item => item.Id));
        Assert.Equal([ancient], ledger.Items.Select(item => item.Id));
        Assert.IsType<InvalidRetentionLifetime>(Assert.Throws<Rejected>(() => ledger.RemoveExpired([new(Work, -Day)], now)).Rejection);
    }
}
