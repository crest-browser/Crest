using CrestCore.Contracts;

namespace CrestCore.Application;

/// The changes made to the device's layout while the app runs, which Undo
/// takes back and Redo makes again: each the layout it replaced and the
/// settings it followed then, the latest last. A new change clears what was
/// taken back. It lasts while the app runs and is never saved.
internal sealed class DeviceLayoutHistory {
    #region Types

    /// How the layout stood before a change: the layout windows showed, and
    /// the settings an untouched one follows, which turning the layout round
    /// or resetting it changes too: whether the person kept the sidebar on
    /// the window's right, and where the address bar stood.
    internal sealed record Step(DeviceLayout Layout, bool SidebarOnRight, AddressBarPlacement AddressBarPlacement);

    #endregion

    #region Static Variables

    /// How many changes Undo goes back through.
    private const int Limit = 50;

    #endregion

    #region Variables

    /// How the layout stood before each change, the latest last.
    private readonly List<Step> undoable = [];

    /// How the layout stood before each Undo, the latest last.
    private readonly List<Step> redoable = [];

    /// Whether it holds a change to take back, and one to make again.
    internal bool CanUndo => undoable.Count > 0;
    internal bool CanRedo => redoable.Count > 0;

    #endregion

    #region Actions - Recording

    /// Notes a change made over `before`.
    internal void Record(Step before) {
        undoable.Add(before);
        if (undoable.Count > Limit) undoable.RemoveAt(0);
        redoable.Clear();
    }

    /// How Undo puts the layout back in place of `shown`, which Redo then
    /// makes again, or null when there is nothing to take back.
    internal Step? Undo(Step shown) => Moved(undoable, redoable, shown);

    /// How Redo puts the layout back in place of `shown`, which Undo then
    /// takes back again, or null when there is nothing to make again.
    internal Step? Redo(Step shown) => Moved(redoable, undoable, shown);

    private static Step? Moved(List<Step> from, List<Step> to, Step shown) {
        if (from.Count == 0) return null;
        var step = from[^1];
        from.RemoveAt(from.Count - 1);
        to.Add(shown);
        return step;
    }

    #endregion
}
