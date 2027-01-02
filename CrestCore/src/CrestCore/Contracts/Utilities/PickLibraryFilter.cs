namespace CrestCore.Contracts;

/// A choice from the filter editor or a row's website menu. Only Website
/// replaces every website filter. Excluding a site keeps the other sites.
public sealed record PickLibraryFilter(LibraryChip Chip, bool FromWebsiteMenu) : LibraryFilterEdit {
    #region Actions - Editing

    internal override IReadOnlyList<LibraryChip> ApplyTo(EditedLibraryFilters draft) =>
        draft.Adding(FromWebsiteMenu && !Chip.Field.SuggestsHosts ? null : Chip);

    internal override bool Replaces(LibraryChip old, LibraryChip added) =>
        FromWebsiteMenu && !added.Excluded && old.Field == added.Field || base.Replaces(old, added);

    #endregion
}
