using CrestCore.Application;

namespace CrestCore.Contracts;

/// The context menu of a visit's row in the History list of the Space
/// `SpaceId`, as the Mac's `BrowserUtilityListRow` lays it out: removing the
/// address `Address` from the Space's history. A locked Space answers no rows.
public sealed record HistoryRowMenu(Guid WorkspaceId, Guid WindowId, Guid SpaceId, string Address) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) =>
        string.IsNullOrWhiteSpace(Address) || MenuSpace.Unlocked(app, WorkspaceId, WindowId, SpaceId) is null
            ? new([])
            : new MenuBuilder()
                .Add(new MenuActionRow(MenuLabel.Remove.Plain(), new SymbolMenuIcon("trash"),
                    new RemoveHistoryAddressChoice(WorkspaceId, SpaceId, Address), IsDestructive: true))
                .Build();

    #endregion
}
