using CrestCore.Application;

namespace CrestCore.Contracts;

/// Where the Extensions list stands once grown out of its button, as `Facts`
/// place it, its rows `ContentHeight` tall in all.
public sealed record OpenExtensionsList(LayoutButtonListFacts Facts, double ContentHeight) : Query<LayoutPlateListPlacement> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override LayoutPlateListPlacement Answer(CrestApp app) => new LayoutExtensionsList(Facts, ContentHeight).Placed();

    #endregion
}
