using CrestCore.Application;
using CrestCore.Contracts;

namespace CrestCore.Tests;

/// A sync engine that carries records between one device's core and a
/// `PretendCloud`, holding nothing but the core's bookmark, and that can fail
/// in every way a network does. It decides nothing itself, so what two devices
/// end up with is the core's doing.
internal sealed class PretendEngine(CrestApp app, PretendCloud cloud, Random random) {
    #region Variables

    /// Loses connections, repeats and delays answers, and refuses records.
    internal bool IsUnreliable { get; set; }

    /// What to run while an answer is under way, as a person keeps browsing.
    internal Action WhileWaiting { get; set; } = () => { };

    /// Whether the cloud refuses `record` for a reason of its own.
    internal Func<SyncRecord, bool> Refuses { get; set; } = _ => false;

    private long Bookmark => app.Query(new CloudTransport()).EngineState is { } state ? BitConverter.ToInt64(state) : 0;

    #endregion

    #region Actions - Syncing

    /// Hands the core what the cloud saved since its bookmark.
    internal void Download() {
        long bookmark = Bookmark;
        while (cloud.After(bookmark, random.Next(1, 12)) is { Count: > 0 } page) {
            var arrived = new TakeCloudArrivals([.. page.Select(held => held.Record)], [.. page.Select(PretendCloud.Fields)]);
            app.Send(arrived);
            if (Happens(6)) app.Send(arrived);
            if (Happens(8)) return;
            bookmark = page[^1].Save;
            app.Send(new SaveCloudEngineState(BitConverter.GetBytes(bookmark)));
            if (Happens(4)) WhileWaiting();
            if (Happens(8)) return;
        }
        app.Send(new SettleCloudArrivals());
    }

    /// Makes every move of one exchange, and answers them, ending it early when
    /// a connection is lost.
    internal IReadOnlyList<SyncMove> Exchange(int most) {
        List<SyncMove> moves = [];
        var move = Move(new BeginSyncExchange(Everything: false));
        while (true) {
            moves.Add(move);
            if (move == SyncMove.Finish || move == SyncMove.Pause) return moves;
            if (move == SyncMove.Download) Download();
            else if (move == SyncMove.DownloadEverything) app.Send(new TakeWholeCloud([.. cloud.Records.Select(held => held.Record)]));
            else while (Upload(most) > 0) if (Happens(6)) break;
            if (Happens(5)) {
                app.Send(new EndSyncExchange());
                return moves;
            }
            move = Move(new ContinueSyncExchange());
        }
    }

    private SyncMove Move(SyncEngineIntent intent) => app.Send(intent).OfType<SyncMoveDecided>().Single().Move;

    /// Sends the next records the core offers, and answers how many it offered.
    internal int Upload(int most) {
        var offered = app.Send(new OfferUploads(most)).OfType<UploadsOffered>().Single().Uploads;
        if (offered.Count == 0) return 0;
        if (Happens(8)) return offered.Count;
        List<SavedUpload> saved = [];
        List<NewerCloudCopy> newer = [];
        List<SyncRecordReference> missing = [];
        List<SyncRecordReference> refused = [];
        foreach (var (record, over) in offered) {
            var reference = PretendCloud.Reference(record);
            if (Refuses(record) || Happens(12)) {
                refused.Add(reference);
                continue;
            }
            var held = cloud.Holding(reference);
            if (held is null && over is not null) missing.Add(reference);
            else if (held is not null && (over is null || BitConverter.ToInt64(over.Fields) != held.Save))
                newer.Add(new(reference, held.Record, PretendCloud.Fields(held)));
            else saved.Add(new(new(reference, record.Version), PretendCloud.Fields(cloud.Save(record))));
        }
        if (Happens(4)) WhileWaiting();
        // The cloud did its part and the answer is lost.
        if (Happens(8)) return offered.Count;
        var answer = new SettleUploads(saved, newer, missing, refused);
        app.Send(answer);
        if (Happens(8)) app.Send(answer);
        return offered.Count;
    }

    private bool Happens(int oneIn) => IsUnreliable && random.Next(oneIn) == 0;

    #endregion
}
