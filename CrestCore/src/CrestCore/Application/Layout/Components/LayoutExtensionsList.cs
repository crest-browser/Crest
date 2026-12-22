using CrestCore.Contracts;

namespace CrestCore.Application;

/// The Extensions button's list of every extension the shown Space has. Its
/// rows are the engine's, `contentHeight` tall in all.
internal sealed class LayoutExtensionsList(LayoutButtonListFacts facts, double contentHeight) : LayoutPlateList(facts) {
    #region Variables

    protected override double RowHeight => 40;

    protected override double ContentHeight => contentHeight;

    #endregion

    #region Actions - Placing

    /// Where the list stands once grown out of its button.
    internal LayoutPlateListPlacement Placed() => Grown();

    #endregion
}
