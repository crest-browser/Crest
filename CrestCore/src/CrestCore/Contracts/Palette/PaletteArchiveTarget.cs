using CrestCore.Application;

namespace CrestCore.Contracts;

/// <summary>Restores an archived tab in the origin Space.</summary>
/// <param name="TabId">The archived tab to restore.</param>
public sealed record PaletteArchiveTarget(Guid TabId) : PalettePickTarget {
    #region Actions - Restoration

    /// Runs the archive's restore path.
    internal override void Apply(CommitPalettePick pick, PaletteCommitContext context) => pick.Restore(TabId, context);

    /// Archived rows do not learn choices.
    internal override bool AllowsMemory(RememberPalettePick remember, PaletteCommitContext context) => false;

    #endregion
}
