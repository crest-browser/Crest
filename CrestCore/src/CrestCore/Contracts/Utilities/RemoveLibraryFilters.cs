namespace CrestCore.Contracts;

/// Removes one chip by value, or resets the view when no chip is named.
/// An earlier edit may have returned new instances of the same chips.
public sealed record RemoveLibraryFilters(LibraryChip? Chip) : LibraryFilterEdit {
    #region Actions - Editing

    internal override IReadOnlyList<LibraryChip> ApplyTo(EditedLibraryFilters draft) =>
        Chip is null ? [] : [.. draft.Chips.Where(other => other != Chip)];

    #endregion
}
