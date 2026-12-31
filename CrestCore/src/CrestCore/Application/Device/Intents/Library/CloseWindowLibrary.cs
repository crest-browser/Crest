using CrestCore.Application;

namespace CrestCore.Contracts;

/// Putting the Library away discards every search and filter in this window.
public sealed record CloseWindowLibrary(Guid WindowId, Guid ViewId) : WindowLibraryIntent(WindowId, ViewId) {
    #region Actions - Library

    internal override void Apply(WindowLibrary library, LibraryDraft draft) =>
        library.Close();

    #endregion
}
