using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// Only the active draft of the window's Library travels back to its presenter.
public sealed record LibraryDraft(LibraryVisit Visit, Guid SpaceId, Guid ProfileId, UtilitySurface Surface,
    string SearchText, IReadOnlyList<LibraryChip> Chips);

public sealed record LibraryDraftChanged(LibraryDraft Draft) : Change;

#endregion

/// Work on a window's open Library. The view identity prevents an outgoing
/// field, filter editor or sheet from editing or closing its replacement.
public abstract record WindowLibraryIntent(Guid WindowId, Guid ViewId) : TurnIntent {
    #region Abstract Methods

    internal abstract void Apply(WindowLibrary library, LibraryDraft draft);

    #endregion

    #region Actions - Library

    internal sealed override void Run(CoreTurn turn) {
        if (Apply(turn.App.Device) is { } updated)
            turn.Changes.Publish(new LibraryDraftChanged(updated));
    }

    /// A website menu and the list's own controls both edit the current
    /// draft, returning the result only to the caller.
    internal LibraryDraft? Apply(Device device) {
        if (device.OpenWindow(WindowId) is not { } window) return null;
        lock (device.Gate) {
            if (window.Library.Current is not { } draft || draft.Visit.ViewId != ViewId) return null;
            Apply(window.Library, draft);
            return window.Library.Current;
        }
    }

    #endregion
}
