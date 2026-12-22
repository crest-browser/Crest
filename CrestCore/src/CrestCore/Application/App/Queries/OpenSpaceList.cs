using CrestCore.Application;

namespace CrestCore.Contracts;

/// Where the Space Selector's list stands once grown out of its control,
/// as `Facts` place it.
public sealed record OpenSpaceList(LayoutSpaceListFacts Facts) : Query<LayoutSpaceList> {
    #region Actions - Answering

    internal override LayoutSpaceList Answer(CrestApp app) => LayoutSpaceSelector.List(Facts);

    #endregion
}
