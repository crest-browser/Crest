using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The tabs to describe in sidebar order and how many of them, from the
/// start, a Tidy can sort now. No page titles or addresses travel here.
public sealed record TidySelection(IReadOnlyList<Guid> TabIds, int TidiedCount) {
    #region Variables

    [Resolved]
    public bool CanTidy => TidiedCount > 0;

    #endregion
}

#endregion

/// The loose pages Tidy can describe or sort. The model may start describing
/// before Tidy is offered, and only the first pages of a very large Space
/// take part in one Tidy.
public sealed record TidyCandidates(Guid WorkspaceId, Guid SpaceId, Guid ProfileId) : Query<TidySelection> {
    #region Static Variables

    private const int MinimumDescribed = 4;
    private const int MinimumTidied = 6;
    private const int MaximumTidied = 200;

    #endregion

    #region Actions - Answering

    internal override TidySelection Answer(CrestApp app) {
        if (MenuSpace.Unlocked(app, WorkspaceId, null, SpaceId) is not { } scope
            || scope.Space.ProfileId != ProfileId || !Offered(scope)) return new([], 0);
        var tabs = LoosePages(scope).Select(tab => tab.Id).ToList();
        return new(tabs.Count >= MinimumDescribed ? tabs : [], TidiedCount(tabs.Count));
    }

    internal static bool Offered(MenuSpace scope) => scope.Platform.SupportsTabTidying && !scope.IsPrivate;

    internal static bool CanTidy(MenuSpace scope) => TidiedCount(LoosePages(scope).Take(MinimumTidied).Count()) > 0;

    private static int TidiedCount(int count) => count >= MinimumTidied ? Math.Min(count, MaximumTidied) : 0;

    private static IEnumerable<TabState> LoosePages(MenuSpace scope) => scope.Space.Tabs.Where(tab => tab.IsLooseWebPage);

    #endregion
}
