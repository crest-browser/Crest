namespace CrestCore.Contracts;

/// Return in the editor takes the text just typed even before suggestions arrive.
public sealed record TypeLibraryFilter(LibraryField Field, string Text, bool Excluded) : LibraryFilterEdit {
    #region Actions - Editing

    internal override IReadOnlyList<LibraryChip> ApplyTo(EditedLibraryFilters draft) =>
        draft.Adding(Field.Typed(Text, Excluded));

    #endregion
}
