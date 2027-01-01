namespace CrestCore.Contracts;

#region Types

/// An extension to reinstall from the Web Store, once in each destination Space.
public sealed record ImportExtensionInstall(string ExtensionId, string Name, IReadOnlyList<Guid> SpaceIds);

#endregion

/// The review of what one browser brings, one Space at a time: each Space's
/// choices, the pinned tabs that move to a saved folder because their
/// destination holds no more, the Space the person is looking at, and what the
/// read left out. `BrowserTitle` names a browser setup found by looking, which
/// `Source` only stands for.
public sealed partial record SetupImportReview(ImportSource Source, IReadOnlyList<SetupReviewSpace> Spaces, IReadOnlyList<Guid> OverflowTabIds,
    Guid? ShownSpaceId, IReadOnlyList<ImportLeftOut> LeftOut, string? BrowserTitle = null) {
    #region Variables

    /// The name of the browser the review brings from.
    [Resolved]
    public string Title => BrowserTitle ?? Source.Title;

    internal bool HasIncludedSpaces => Spaces.Any(space => space.Included);

    /// How many Spaces the review brings.
    [Resolved]
    public int IncludedSpaceCount => Spaces.Count(space => space.Included);

    /// How many tabs the review brings.
    [Resolved]
    public int IncludedTabCount => Spaces.Where(space => space.Included).Sum(space => space.IncludedTabIds.Count);

    /// How many saved passwords the review brings.
    [Resolved]
    public int IncludedPasswordCount => Spaces.Where(space => space.Included && space.IncludesPasswords).Sum(space => space.PasswordCount);

    /// The extensions the review installs, each once, in the order the Spaces
    /// bringing them first offer it, with every Space it installs in: each
    /// bringing Space's destination, or the Space itself when it comes in new.
    [Resolved]
    public IReadOnlyList<ImportExtensionInstall> ExtensionInstalls => [.. Spaces
        .SelectMany(space => space.BroughtExtensions.Select(extension => (Extension: extension, Into: space.DestinationId ?? space.Source.Id)))
        .GroupBy(brought => brought.Extension.ExtensionId, StringComparer.Ordinal)
        .Select(group => new ImportExtensionInstall(group.Key, group.First().Extension.Name,
            [.. group.Select(brought => brought.Into).Distinct()]))];

    #endregion

    #region Actions - Presentation

    internal bool Brings(Guid id) => Spaces.Any(space => space.Source.Id == id && space.MakesNewSpace);

    /// Both setup lists follow the first included member of a new group, or the existing group it joins.
    internal IEnumerable<(SetupReviewSpace Space, Guid? Primary)> IncludedSpaces() {
        Dictionary<Guid, Guid> leaders = [];
        foreach (var space in Spaces.Where(space => space.Included)) {
            var primary = space.JoinsGroupOf;
            if (primary is null && !leaders.TryAdd(space.SourceGroupId, space.Source.Id)) primary = leaders[space.SourceGroupId];
            yield return (space, primary);
        }
    }

    #endregion
}
