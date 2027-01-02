using CrestCore.Application;

namespace CrestCore.Contracts;

/// The content rule lists a page that blocks applies now. Before any filter
/// list arrives they hold Crest's own baseline rules; `ContentRuleListsChanged`
/// names the next ones.
public sealed record ContentRuleLists : Query<ContentRuleListSet> {
    #region Actions - Answering

    // A first conversion announces the rules through the app before its worker ends.
    internal override bool AnsweredUnderLock => false;

    internal override ContentRuleListSet Answer(CrestApp app) => app.Filters.Rules();

    #endregion
}
