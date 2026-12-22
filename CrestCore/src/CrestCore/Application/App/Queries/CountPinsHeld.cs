using CrestCore.Application;

namespace CrestCore.Contracts;

/// How many pinned tabs `Layout` has room for, where `Facts` say what the
/// window knows: every one a Space may pin where it shows none, and until
/// the person customizes their layout.
public sealed record CountPinsHeld(DeviceLayout Layout, LayoutEditFacts Facts) : Query<int> {
    #region Variables

    internal override bool AnsweredUnderLock => false;

    #endregion

    #region Actions - Answering

    internal override int Answer(CrestApp app) => Layout.PinsHeld(Facts);

    #endregion
}
