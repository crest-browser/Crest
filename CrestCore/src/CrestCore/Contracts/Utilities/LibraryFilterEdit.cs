namespace CrestCore.Contracts;

/// A change to one view's filters, applied to the latest draft in order.
[ContractUnion]
public abstract record LibraryFilterEdit {
    #region Abstract Methods

    internal abstract IReadOnlyList<LibraryChip> ApplyTo(EditedLibraryFilters draft);

    #endregion

    #region Actions - Editing

    /// A field can keep several alternatives. A new date replaces any date,
    /// and reversing an existing filter replaces it rather than keeping both.
    internal virtual bool Replaces(LibraryChip old, LibraryChip added) =>
        old.Field == added.Field && (added.Field.OffersRange || added.Field.SameValue(old, added));

    #endregion
}
