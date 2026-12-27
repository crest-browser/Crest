using System.Security.Cryptography;

using CrestCore.Contracts;

namespace CrestCore.Application;

/// `session.sqlite`, where every version before the library kept the whole
/// session. It stays beside the library so that one of them opens with what
/// the person had up to a day ago, and what they change there comes back; see
/// `CrestApp.TakeBack`. The library writes the copy as a restored checkpoint:
/// under a device identity of its own, so the two never write one version
/// twice, and asking the cloud for a full pull.
internal sealed class OlderVersionCopy {
    #region Types

    /// What an older version left in the copy: the session with its journal,
    /// the device records of each part it changed, and what the library knew
    /// of the copy before, if anything.
    internal sealed record Change(StoredSession Stored, DeviceRecords Device, IReadOnlyList<DevicePart> DeviceParts, OlderVersionStamp? Before);

    #endregion

    #region Static Variables

    public const string FileName = "session.sqlite";

    /// Beside a session file whose cloud cursor no longer describes it, which
    /// makes the version that opens it start over from a full pull.
    internal const string CloudRecoverySuffix = ".cloud-recovery";

    #endregion

    #region Variables

    private readonly string path;

    public bool Exists => File.Exists(path);

    #endregion

    #region Constructors

    public OlderVersionCopy(string directory) => path = Path.Combine(directory, FileName);

    #endregion

    #region Actions - Moving

    /// Moves the session file into a new library in `folder` when there is one
    /// and this is the first version that keeps a library. The file stays as it
    /// is: it is the first copy an older version opens. Answers what it held.
    /// Throws `Rejected` or `StorageException`, leaving no library.
    public StoredSession? MoveInto(LibraryFolder folder) {
        if (!Exists) return null;
        Dictionary<string, byte[]> parts;
        StoredSession stored;
        OlderVersionStamp stamp;
        using (var source = SqliteConnection.OpenStored(path)) {
            int version = source.ReadUserVersion();
            if (version > SessionStorage.StorageVersion) throw new Rejected(new StorageFromNewerApp());
            if (version < 0) throw new Rejected(new StorageUnreadable(StorageFailure.Damaged));
            if (version < SessionStorage.StorageVersion) return null;
            parts = source.Parts().ToDictionary(part => part, part => source.Read(part)!, StringComparer.Ordinal);
            stored = StoredSession.Decode(parts);
            stamp = Stamp(source, DateTimeOffset.UtcNow, stored.Session, stored.Journal);
        }
        folder.Move(path, stored, parts.Where(part => VaultDeletionReceipt.Decode(part.Key, part.Value) is not null).ToDictionary(StringComparer.Ordinal), stamp);
        return stored;
    }

    /// Puts `checkpoint`, a whole session an older version kept, in place of
    /// the session file under a new device identity, and asks for a full pull.
    /// The file is moved nowhere before `begin`, which runs once a copy of the
    /// checkpoint is ready and the file is preserved in `preserved`. Throws
    /// `Rejected`, `StorageException` or an IO failure.
    public void Restore(string checkpoint, string preserved, Action begin) {
        string candidate = Path.Combine(Path.GetDirectoryName(path)!, Guid.NewGuid().ToString("D").ToUpperInvariant() + ".sqlite");
        try {
            NativeSyncJournal journal;
            using (var source = SqliteConnection.OpenStored(checkpoint)) {
                if (source.ReadUserVersion() != SessionStorage.StorageVersion
                    || StoredSession.Decode(source.Parts().ToDictionary(part => part, part => source.Read(part)!, StringComparer.Ordinal))
                        is not { Session: not null, Journal: { } stored })
                    throw new Rejected(new RecoveryCheckpointUnusable(StorageFailure.Damaged));
                journal = stored;
            }
            File.Copy(checkpoint, candidate);
            using (var copy = SqliteConnection.Open(candidate, Sqlite.OpenReadWrite))
                copy.Write(StoragePart.Journal.Name, journal.Recovered(Guid.NewGuid()).Read());
            Preserve(preserved);
            begin();
            File.WriteAllBytes(path + CloudRecoverySuffix, []);
            foreach (string sidecar in SessionStorage.WithSidecars(path).Skip(1)) File.Delete(sidecar);
            File.Move(candidate, path, overwrite: true);
        } finally {
            foreach (string left in SessionStorage.WithSidecars(candidate)) File.Delete(left);
        }
    }

    /// Copies the session file as it is, WAL included, into `preserved`.
    public void Preserve(string preserved) {
        SessionStorage.CreateDirectory(preserved);
        foreach (string file in SessionStorage.WithSidecars(path).Where(File.Exists)) File.Copy(file, Path.Combine(preserved, Path.GetFileName(file)));
    }

    #endregion

    #region Actions - Reading

    /// Whether the session file holds a session this version can move.
    public bool HoldsSession() {
        if (!Exists) return false;
        using var source = SqliteConnection.OpenStored(path);
        return source.ReadUserVersion() == SessionStorage.StorageVersion && source.Read(StoragePart.Core.Name) is not null;
    }

    /// The copy as it is now, holding `session` and `journal`. Throws
    /// `StorageException`.
    public OlderVersionStamp Stamp(DateTimeOffset now, SessionState? session, NativeSyncJournal? journal) {
        using var source = SqliteConnection.OpenStored(path);
        return Stamp(source, now, session, journal);
    }

    /// What an older version changed in the copy since `before`, and the copy
    /// as it is now; a null change when it is as the library left it, or when
    /// what is there can't be read, which leaves no copy either.
    public (Change? Change, OlderVersionStamp? Now) Changed(OlderVersionStamp? before, WindowButtonsRule buttons, DateTimeOffset now) {
        if (!Exists || before is not null && Matches(before)) return (null, before);
        try {
            using var source = SqliteConnection.OpenStored(path);
            if (source.ReadUserVersion() != SessionStorage.StorageVersion) return (null, null);
            var parts = source.Parts().ToDictionary(part => part, part => source.Read(part)!, StringComparer.Ordinal);
            var stored = StoredSession.Decode(parts);
            var stamp = Stamp(source, now, stored.Session, stored.Journal);
            if (before is not null && Same(before.Parts, stamp.Parts)) return (null, stamp with { At = before.At, Unsynced = before.Unsynced, Owed = before.Owed });
            DevicePart[] changed = [.. DevicePart.All.Where(part => before is not null && part.TableNames.Any(table =>
                stamp.Parts.GetValueOrDefault(table) != before.Parts.GetValueOrDefault(table)))];
            return (new(stored, source.ReadDevice(buttons), changed, before), stamp with { Owed = true });
        } catch (Exception error) when (error is StorageException or Rejected or IOException or UnauthorizedAccessException) {
            return (null, null);
        }
    }

    private bool Matches(OlderVersionStamp stamp) => new FileInfo(path) is var file && file.Length == stamp.Length
        && file.LastWriteTimeUtc.Ticks == stamp.ModifiedAt && new FileInfo(path + SessionStorage.WalSuffix) is not { Exists: true, Length: > 0 };

    private static bool Same(IReadOnlyDictionary<string, string> first, IReadOnlyDictionary<string, string> second) =>
        first.Count == second.Count && first.All(part => second.GetValueOrDefault(part.Key) == part.Value);

    private OlderVersionStamp Stamp(SqliteConnection source, DateTimeOffset now, SessionState? session, NativeSyncJournal? journal) {
        var file = new FileInfo(path);
        var parts = source.Parts().ToDictionary(part => part, part => Digest(source.Read(part)!), StringComparer.Ordinal);
        foreach (var (table, digest) in DevicePart.All.SelectMany(source.DigestDevice)) parts[table] = digest;
        return new(now, file.Length, file.LastWriteTimeUtc.Ticks, parts, Unsynced(session, journal), Owed: false);
    }

    private static string Digest(byte[] data) => Convert.ToHexString(SHA256.HashData(data));

    /// The items of `session` that `journal` holds no live record of, by the
    /// name one would have.
    private static HashSet<string> Unsynced(SessionState? session, NativeSyncJournal? journal) => session is null ? [] :
        [.. session.Spaces.SelectMany(space => LibraryListKind.Synced.SelectMany(kind => kind.Items(space).Select(item => kind.RecordName(item))))
            .Where(name => journal?.HoldsLive(name) != true)];

    #endregion

    #region Actions - Writing

    /// Writes `session`, `journal` and `device` over the copy, in one
    /// transaction, and answers the copy as it is then. Rows an older session
    /// held are wiped, not only unlinked. A copy that can't be opened as a
    /// session file is replaced. Throws `StorageException`.
    public OlderVersionStamp Refresh(SessionState session, NativeSyncJournal journal, DeviceRecords device, CloudTransportRecord? transport,
        IReadOnlyDictionary<string, byte[]> receipts, DateTimeOffset now) {
        File.WriteAllBytes(path + CloudRecoverySuffix, []);
        try {
            Write(session, journal, device, transport, receipts);
        } catch (StorageException error) when (error.Reason == StorageFailure.Damaged) {
            foreach (string file in SessionStorage.WithSidecars(path)) File.Delete(file);
            Write(session, journal, device, transport, receipts);
        }
        return Stamp(now, session, journal);
    }

    /// Writes only `device` over the copy, or answers null when it is not as
    /// `stamp` has it. Throws `StorageException`.
    public OlderVersionStamp? RefreshDevice(DeviceRecords device, OlderVersionStamp stamp) {
        if (!Exists || !Matches(stamp)) return null;
        var parts = new Dictionary<string, string>(stamp.Parts, StringComparer.Ordinal);
        using (var target = SqliteConnection.Open(path, Sqlite.OpenReadWrite)) {
            target.InTransaction(() => {
                target.CreateDeviceTables();
                target.WriteDevice(Left(device), null);
            });
            foreach (var (table, digest) in DevicePart.All.SelectMany(target.DigestDevice)) parts[table] = digest;
        }
        var file = new FileInfo(path);
        return stamp with { Length = file.Length, ModifiedAt = file.LastWriteTimeUtc.Ticks, Parts = parts };
    }

    /// `device` as an older version is to find it: that version never ended
    /// while this one reopened its windows' pages, so it has nothing to ask
    /// about, even when this one ends without closing the library.
    private static DeviceRecords Left(DeviceRecords device) => device with { ReopeningPages = false };

    private void Write(SessionState session, NativeSyncJournal journal, DeviceRecords device, CloudTransportRecord? transport,
        IReadOnlyDictionary<string, byte[]> receipts) {
        using var target = SqliteConnection.Open(path, Sqlite.OpenReadWrite | Sqlite.OpenCreate);
        if (target.ReadUserVersion() > SessionStorage.StorageVersion) throw new StorageException(StorageFailure.Damaged, "The copy is not an older session.");
        target.Execute("PRAGMA journal_mode=WAL");
        target.Execute("PRAGMA synchronous=FULL");
        target.Execute("PRAGMA secure_delete=ON");
        var checkpoint = new NativeSessionCheckpoint(session);
        var parts = session.Spaces.ToDictionary(space => StoragePart.History(space.Id).Name, space => checkpoint.History(space.Id), StringComparer.Ordinal);
        parts[StoragePart.Core.Name] = checkpoint.Core();
        parts[StoragePart.Journal.Name] = journal.Recovered(Guid.NewGuid()).Read();
        foreach (var (part, data) in receipts) parts[part] = data;
        target.InTransaction(() => {
            target.CreateSessionTables();
            foreach (string gone in target.Parts().Where(part => !parts.ContainsKey(part)).ToArray()) target.Remove(gone);
            foreach (var (part, data) in parts)
                if (target.Read(part) is not { } held || !held.AsSpan().SequenceEqual(data)) target.Write(part, data);
            target.WriteDevice(Left(device), null);
            if (transport is not null) target.WriteCloudTransport(transport.Recovering());
            target.WriteCloudFields(clearing: true, [], []);
            target.Execute($"PRAGMA user_version={SessionStorage.StorageVersion}");
        });
        target.Execute("PRAGMA wal_checkpoint(TRUNCATE)");
    }

    #endregion
}
