namespace CrestCore.Contracts;

/// The person's local calendar supplies the midnight after the last day,
/// which can be more or less than 24 hours after its start.
public sealed record SetLibraryDateRange(DateTimeOffset Start, DateTimeOffset Until) : LibraryFilterEdit {
    #region Actions - Editing

    internal override IReadOnlyList<LibraryChip> ApplyTo(EditedLibraryFilters draft) =>
        draft.Adding(Start < Until ? new(LibraryField.Date, null, "", false, Start, Until) : null);

    #endregion
}
