using CrestCore.Application;

namespace CrestCore.Contracts;

/// The compiled lists Crest can retire from a shared WebKit store.
public sealed record UnusedContentRuleLists(IReadOnlyList<string> Installed) : Query<IReadOnlyList<string>> {
    #region Actions - Answering

    internal override IReadOnlyList<string> Answer(CrestApp app) => app.Filters.UnusedRules(Installed);

    #endregion
}
