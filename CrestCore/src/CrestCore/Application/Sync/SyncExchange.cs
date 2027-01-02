using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// The core's side of an exchange with a sync engine: whether it downloads or
/// sends next, which records go next, and what the cloud's answer means for
/// them. It keeps nothing on disk of its own: the journal holds what waits,
/// and `CloudTransportStore` the rest.
internal sealed class SyncExchange {
    #region Static Variables

    /// How many records one question to the journal names.
    private const int Chunk = 200;
    /// How many records one turn of an exchange sends before the engine looks
    /// for new ones in the cloud, so neither direction waits for a long run of
    /// the other.
    internal const int TurnSize = 1_000;
    /// The least records a run of uploads has for its progress to be shown.
    private const int LeastShown = 200;
    /// How long a record the cloud refused waits outside an exchange.
    private static readonly TimeSpan RefusalWait = TimeSpan.FromMinutes(1);

    #endregion

    #region Variables

    private readonly CrestApp app;
    private readonly CloudTransportStore transport;
    private readonly IClock clock;
    private readonly Lock gate = new();
    /// The version each record was last offered at, until the cloud answers.
    private readonly Dictionary<SyncRecordReference, SyncVersion> sent = [];
    /// Records whose copy in the cloud this build cannot read, each at the
    /// version the cloud refused for it. One edited since is offered once
    /// more, in case the cloud's copy is gone.
    private readonly Dictionary<SyncRecordReference, SyncVersion> yielded = [];
    /// Records the cloud refused for a reason of its own, and when each is
    /// offered again.
    private readonly Dictionary<SyncRecordReference, DateTimeOffset> refused = [];

    /// The move the engine makes in the exchange under way, or null outside one.
    private SyncMove? move;
    /// Whether this exchange downloaded everything, and looked for changes.
    private bool tookEverything;
    private bool hasDownloaded;
    /// How many more records the upload turn offers, and how many of the ones
    /// it offered the cloud answered for.
    private int allowance;
    private int answered;
    /// How many records reached the cloud since the last time none waited.
    private int uploaded;

    #endregion

    #region Constructors

    public SyncExchange(CrestApp app, CloudTransportStore transport, IClock clock) {
        ArgumentNullException.ThrowIfNull(app);
        ArgumentNullException.ThrowIfNull(transport);
        ArgumentNullException.ThrowIfNull(clock);
        this.app = app;
        this.transport = transport;
        this.clock = clock;
    }

    #endregion

    #region Actions - Turns

    /// Starts an exchange; see `BeginSyncExchange`.
    internal IReadOnlyList<Change> Begin(bool everything) {
        // An overwrite whose records all uploaded before no longer holds.
        transport.Handle(new SettleCloudOverwrite(), app.JournalHoldsUploads);
        var state = app.Query(new CloudTransport());
        lock (gate) {
            refused.Clear();
            tookEverything = hasDownloaded = false;
            uploaded = 0;
        }
        if (state.AwaitsAccountDecision) return Decided(SyncMove.Pause);
        if (everything || state.RequiresFullPull) return Decided(SyncMove.DownloadEverything);
        // With no bookmark, or this device's copy going over the cloud's, only a
        // download tells what to save over.
        if (state.EngineState is null || state.OverwritesCloud) return Decided(SyncMove.Download);
        // What the person did here goes before a download that may be long.
        return Decided(Waiting() > 0 ? SyncMove.Upload : SyncMove.Download);
    }

    /// Goes on once the engine finished its move; see `ContinueSyncExchange`.
    internal IReadOnlyList<Change> Continue() {
        SyncMove? finished;
        bool endedEarly;
        lock (gate) {
            finished = move;
            tookEverything |= finished == SyncMove.DownloadEverything;
            hasDownloaded |= finished == SyncMove.Download;
            // Nothing answered in a whole turn: the same records would only
            // be sent once more.
            endedEarly = allowance > 0 || answered == 0;
        }
        IReadOnlyList<Change> receipts = finished == SyncMove.Download ? transport.SettlingArrivals() : [];
        var state = app.Query(new CloudTransport());
        if (state.AwaitsAccountDecision) return [.. receipts, .. Decided(SyncMove.Pause)];
        if (state.RequiresFullPull) {
            if (tookEverything) throw new Rejected(new SyncDownloadIncomplete());
            return [.. receipts, .. Decided(SyncMove.DownloadEverything)];
        }
        var next = finished == SyncMove.Upload
            ? endedEarly && hasDownloaded ? SyncMove.Finish : SyncMove.Download
            : finished == SyncMove.DownloadEverything ? SyncMove.Download
            : Waiting() > 0 ? SyncMove.Upload : SyncMove.Finish;
        return [.. receipts, .. Decided(next)];
    }

    /// Forgets the exchange under way; see `EndSyncExchange`.
    internal IReadOnlyList<Change> End() {
        lock (gate) move = null;
        return [new CloudTransportChanged(app.Query(new CloudTransport()))];
    }

    private IReadOnlyList<Change> Decided(SyncMove next) {
        lock (gate) {
            move = next == SyncMove.Finish || next == SyncMove.Pause ? null : next;
            allowance = TurnSize;
            answered = 0;
        }
        return [new SyncMoveDecided(next), new CloudTransportChanged(app.Query(new CloudTransport()))];
    }

    private int Waiting() {
        app.SettleSync();
        return app.Query(new PendingUploads()).Records.Count;
    }

    /// How far a run of uploads worth showing has come, `waiting` records
    /// being left, or null.
    internal SyncUploadProgress? Progress(int waiting) {
        lock (gate) return waiting > 0 && uploaded + waiting >= LeastShown ? new(uploaded, uploaded + waiting) : null;
    }

    #endregion

    #region Actions - Sending

    /// The next records to send, `most` at most; see `OfferUploads`.
    internal IReadOnlyList<Change> Offer(int most) {
        app.SettleSync();
        // The cloud sent what waits after the copies this device would save over.
        var receipts = transport.SettlingArrivals();
        lock (gate) {
            // An engine that also sends when it likes sends as it likes.
            if (move == SyncMove.Upload) most = Math.Min(most, allowance);
        }
        if (Paused()) return [.. receipts, new UploadsOffered([], Waiting: 0)];
        var waiting = app.Query(new PendingUploads()).Records;
        var offered = new List<OfferedUpload>();
        int left = 0;
        foreach (var part in waiting.OrderBy(reference => reference.Kind.SentLast).Chunk(Chunk)) {
            if (offered.Count >= most) break;
            foreach (var upload in Uploads(part)) {
                if (IsLeftAlone(upload)) left++;
                else if (offered.Count < most) offered.Add(upload);
            }
        }
        lock (gate) {
            if (move == SyncMove.Upload) allowance -= offered.Count;
            foreach (var upload in offered) sent[new(upload.Record.Kind, upload.Record.Id)] = upload.Record.Version;
        }
        return [.. receipts, new UploadsOffered(offered, waiting.Count - left)];
    }

    /// Each of `references` the journal sends, with the server fields kept of it.
    private IEnumerable<OfferedUpload> Uploads(IReadOnlyList<SyncRecordReference> references) {
        var records = app.Query(new RecordsToUpload(references)).Records;
        var kept = app.Query(new CloudFieldsOf([.. records.Select(record => record.Kind.RecordName(record.Id))])).Records
            .ToDictionary(fields => fields.RecordName, StringComparer.Ordinal);
        return records.Select(record => new OfferedUpload(record, kept.GetValueOrDefault(record.Kind.RecordName(record.Id))));
    }

    /// Whether the cloud's copy of the record is one this build must not
    /// replace, or the cloud refused the record a moment ago.
    private bool IsLeftAlone(OfferedUpload upload) {
        if (upload.Over?.SchemaVersion > SyncRecordBody.NewestSchema) return true;
        var reference = new SyncRecordReference(upload.Record.Kind, upload.Record.Id);
        lock (gate) {
            if (refused.TryGetValue(reference, out var until) && clock.Now < until) return true;
            return yielded.TryGetValue(reference, out var version) && version == upload.Record.Version;
        }
    }

    /// Whether nothing is sent until a full download or the person's decision.
    private bool Paused() => app.Query(new CloudTransport()) is { RequiresFullPull: true } or { AwaitsAccountDecision: true };

    #endregion

    #region Actions - Settling

    /// Takes the cloud's answer to an upload; see `SettleUploads`.
    internal IReadOnlyList<Change> Settle(SettleUploads answer) {
        // A copy the journal wrote again since it was sent still waits.
        if (answer.Saved.Count > 0) app.Handle(new AcknowledgeUploads([.. answer.Saved.Select(saved => saved.Record)]));
        var state = app.Query(new CloudTransport());
        // This device's copy goes over whatever the cloud holds, so a newer one
        // only says what to save over.
        IEnumerable<CloudRecordFields> over = state.OverwritesCloud ? answer.Newer.Select(newer => newer.Fields) : [];
        var changes = transport.Changing(() => transport.KeepFields(
            [.. answer.Saved.Select(saved => saved.Fields), .. over],
            [.. answer.Missing.Select(missing => missing.Kind.RecordName(missing.Id))]));
        Note(answer, waiting: app.Query(new PendingUploads()).Records.Count);
        if (state.OverwritesCloud) return transport.Handle(new SettleCloudOverwrite(), app.JournalHoldsUploads);
        if (answer.Newer.Count == 0) return changes;
        return Taking(answer.Newer);
    }

    /// Notes which records the cloud answered for, `waiting` being left.
    private void Note(SettleUploads answer, int waiting) {
        lock (gate) {
            foreach (var saved in answer.Saved) sent.Remove(saved.Record.Record);
            foreach (var missing in answer.Missing) sent.Remove(missing);
            foreach (var reference in answer.Refused) refused[reference] = clock.Now + RefusalWait;
            answered += answer.Saved.Count + answer.Newer.Count + answer.Missing.Count + answer.Refused.Count;
            uploaded = waiting == 0 ? 0 : uploaded + answer.Saved.Count;
        }
    }

    /// Has the session take the copies of `newer` it can read, and leaves this
    /// device's copies of the others where they are.
    private IReadOnlyList<Change> Taking(IReadOnlyList<NewerCloudCopy> newer) {
        var arrived = transport.Arriving([.. newer.Select(copy => copy.Record).OfType<SyncRecord>()], [.. newer.Select(copy => copy.Fields)]);
        IReadOnlyList<Change> taken = [.. arrived, .. transport.SettlingArrivals()];
        var unread = newer.Where(copy => copy.Record is null).Select(copy => copy.Reference)
            .Concat(taken.OfType<SyncRecordsSkipped>().SelectMany(skipped => skipped.Records)).ToArray();
        lock (gate) {
            // An edit made while the answer was under way is another version,
            // which is offered.
            foreach (var reference in unread) {
                if (sent.TryGetValue(reference, out var version)) yielded[reference] = version;
            }
        }
        return taken;
    }

    #endregion
}
