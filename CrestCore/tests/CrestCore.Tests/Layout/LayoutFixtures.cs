using CrestCore.Application;
using CrestCore.Contracts;

namespace CrestCore.Tests;

/// The device's window layout as its core announces it and its store keeps it.
internal static class LayoutFixtures {
    #region Static Variables

    /// How a Mac draws pieces at the standard sizes, with two Spaces.
    internal static readonly LayoutDrawingFacts Drawing =
        new(HeldWidth: 26, HeldHeight: 26, SpanningHeight: 74, WidgetsHeight: 64, TabRowPitch: 38, SpaceCount: 2);

    #endregion

    #region Actions - Reading

    internal static DeviceLayout Layout(IReadOnlyList<Change> changes) => changes.OfType<DeviceLayoutChanged>().Last().Layout;

    /// The layout document the store holds.
    internal static string StoredLayout(StorageDirectory directory) {
        using var store = SqliteConnection.Open(directory.File, Sqlite.OpenReadOnly);
        return store.KeptLayout()!;
    }

    #endregion

    #region Actions - Storing

    /// Puts `document` in the store in place of its layout.
    internal static void StoreLayout(StorageDirectory directory, string document) {
        using var store = SqliteConnection.Open(directory.File, Sqlite.OpenReadWrite);
        store.Execute($"INSERT OR REPLACE INTO device_layout(id, document) VALUES(0, '{document.Replace("'", "''", StringComparison.Ordinal)}')");
    }

    #endregion
}
