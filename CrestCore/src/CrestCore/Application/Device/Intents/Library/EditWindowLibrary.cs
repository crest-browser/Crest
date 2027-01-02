using CrestCore.Application;

namespace CrestCore.Contracts;

/// Edits the latest filters even when another edit is still on its way back to the host.
public sealed record EditWindowLibrary(Guid WindowId, Guid ViewId, LibraryChip? Editing, LibraryFilterEdit Edit) : WindowLibraryIntent(WindowId, ViewId) {
    #region Actions - Library

    internal override void Apply(WindowLibrary library, LibraryDraft draft) =>
        library.Update(draft with { Chips = new EditedLibraryFilters(draft.Surface, draft.Chips, Editing, Edit).Result });

    #endregion
}
