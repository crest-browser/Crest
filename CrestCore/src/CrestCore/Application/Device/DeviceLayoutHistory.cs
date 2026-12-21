using CrestCore.Contracts;

namespace CrestCore.Application;

/// The changes made to the device's layout while the app runs, which Undo
/// takes back and Redo makes again: each the layout it replaced, the latest
/// last. A new change clears what was taken back. It lasts while the app
/// runs and is never saved.
internal sealed class DeviceLayoutHistory {
    #region Static Variables

    /// How many changes Undo goes back through.
    private const int Limit = 50;

    #endregion

    #region Variables

    /// The layouts the changes replaced, the latest last.
    private readonly List<DeviceLayout> undoable = [];

    /// The layouts Undo replaced, the latest last.
    private readonly List<DeviceLayout> redoable = [];

    /// What the history holds, as the platforms show it.
    internal LayoutHistory State => new(CanUndo: undoable.Count > 0, CanRedo: redoable.Count > 0);

    #endregion

    #region Actions - Recording

    /// Notes a change that replaced `before`.
    internal void Record(DeviceLayout before) {
        undoable.Add(before);
        if (undoable.Count > Limit) undoable.RemoveAt(0);
        redoable.Clear();
    }

    /// The layout Undo puts back in place of `shown`, which Redo then makes
    /// again, or null when there is none.
    internal DeviceLayout? Undo(DeviceLayout shown) => Step(undoable, redoable, shown);

    /// The layout Redo puts back in place of `shown`, which Undo then takes
    /// back again, or null when there is none.
    internal DeviceLayout? Redo(DeviceLayout shown) => Step(redoable, undoable, shown);

    private static DeviceLayout? Step(List<DeviceLayout> from, List<DeviceLayout> to, DeviceLayout shown) {
        if (from.Count == 0) return null;
        var layout = from[^1];
        from.RemoveAt(from.Count - 1);
        to.Add(shown);
        return layout;
    }

    #endregion
}
