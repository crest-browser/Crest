using CrestCore.Application;

namespace CrestCore.Contracts;

/// Changes only this view’s search, keeping its latest filters.
public sealed record SearchWindowLibrary(Guid WindowId, Guid ViewId, string Text) : WindowLibraryIntent(WindowId, ViewId) {
    #region Actions - Library

    internal override void Apply(WindowLibrary library, LibraryDraft draft) =>
        library.Update(draft with { SearchText = Text });

    #endregion
}
