using CrestCore.Application;

namespace CrestCore.Contracts;

/// How a rail's Space switcher stands `Spaces` Spaces one above the other.
public sealed record MeasureSpaceColumn(int Spaces) : Query<LayoutSpaceColumn> {
    #region Actions - Answering

    internal override LayoutSpaceColumn Answer(CrestApp app) => LayoutSpaceSwitcher.Column(Spaces);

    #endregion
}
