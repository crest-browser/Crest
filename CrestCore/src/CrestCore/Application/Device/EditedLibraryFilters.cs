namespace CrestCore.Contracts;

/// The current view's filters after choosing one from its editor or a row's
/// menu. An edit for another view or a chip that has gone changes nothing.
internal sealed record EditedLibraryFilters(UtilitySurface Surface, IReadOnlyList<LibraryChip> Chips,
    LibraryChip? Editing, LibraryFilterEdit Edit) {
    #region Variables

    internal IReadOnlyList<LibraryChip> Result =>
        Editing is not null && !Chips.Contains(Editing) ? Chips : Edit.ApplyTo(this);

    #endregion

    #region Actions - Editing

    internal IReadOnlyList<LibraryChip> Adding(LibraryChip? added) {
        if (added is null || !Surface.Fields.Contains(added.Field) || !added.Field.Accepts(added)) return Chips;
        return [.. Chips.Where(chip => chip != Editing && !Edit.Replaces(chip, added)), added];
    }

    #endregion
}
