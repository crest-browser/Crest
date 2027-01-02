namespace CrestCore.Contracts;

#region Types

/// What a suggested tab showed when the model started. Its full address,
/// including the query and fragment, is only for recognizing a change.
public sealed record TidyPage(Guid TabId, string Title, string Address);

#endregion

/// The pages in the proposed topics as they stood before the model ran.
public sealed record TidySnapshot(Guid ProfileId, IReadOnlyList<TidyPage> Pages) {
    #region Actions - Checking

    /// Leave out any tab whose page or place changed while the model ran,
    /// and any topic left too small. A Space that changed profiles keeps none.
    internal IReadOnlyList<TidyTopic> Unchanged(IReadOnlyList<TidyTopic> topics, SpaceState space) {
        if (space.ProfileId != ProfileId) return [];
        var tabs = space.Tabs.ToDictionary(tab => tab.Id);
        var kept = Pages.Where(page => tabs.TryGetValue(page.TabId, out var tab) && tab.IsLooseWebPage
            && tab.Title == page.Title && tab.Url == page.Address).Select(page => page.TabId).ToHashSet();
        return [.. topics.Select(topic => topic with { TabIds = [.. topic.TabIds.Where(kept.Contains)] })
            .Where(topic => topic.HasEnoughTabs)];
    }

    #endregion
}
