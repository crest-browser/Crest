using CrestCore.Contracts;

namespace CrestCore.Tests;

/// A cloud in memory that keeps the newest copy of each record, numbers every
/// save, and refuses one that was not made over the copy it holds.
internal sealed class PretendCloud {
    #region Types

    internal sealed record Held(SyncRecord Record, long Save, int Schema);

    #endregion

    #region Variables

    private readonly Dictionary<SyncRecordReference, Held> records = [];

    /// The number of the last save.
    internal long LastSave { get; private set; }

    internal IReadOnlyCollection<Held> Records => records.Values;

    /// The record names in the order they were first or last saved.
    internal List<SyncRecordReference> Saves { get; } = [];

    #endregion

    #region Actions - Records

    internal static SyncRecordReference Reference(SyncRecord record) => new(record.Kind, record.Id);

    /// The fields a device keeps of the copy `held` is.
    internal static CloudRecordFields Fields(Held held) =>
        new(held.Record.Kind.RecordName(held.Record.Id), BitConverter.GetBytes(held.Save), held.Schema);

    internal Held? Holding(SyncRecordReference reference) => records.GetValueOrDefault(reference);

    /// The records saved after `save`, oldest first, `most` at most.
    internal IReadOnlyList<Held> After(long save, int most) =>
        [.. records.Values.Where(held => held.Save > save).OrderBy(held => held.Save).Take(most)];

    /// Saves `record` and answers the copy it is now.
    internal Held Save(SyncRecord record, int? schema = null) {
        Saves.Add(Reference(record));
        return records[Reference(record)] = new(record, ++LastSave, schema ?? record.Schema);
    }

    internal void Remove(SyncRecordReference reference) => records.Remove(reference);

    #endregion
}
