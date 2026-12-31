using CrestCore.Application;

namespace CrestCore.Contracts;

#region Types

/// The rows an accepted drop produced in the receiving Space, with the row
/// the pointer followed. Selection holds the new picks and endpoints in
/// the source window, or an empty selection when the lift left its Space.
public sealed record SidebarLiftPlaced(Guid WorkspaceId, Guid WindowId, Guid SpaceId, Guid ProfileId,
    IReadOnlyList<CarryRowId> Rows, SidebarSelection Selection, Guid? LeadId) : Change;

#endregion

/// Places a prepared sidebar lift at `Destination` after checking its selection
/// and destination on the same basis as the resulting drop edit.
public sealed record PlaceSidebarLift(Guid WorkspaceId, Guid WindowId, Guid SpaceId, TabSelection Selection,
    SidebarLandingPlace Destination, SidebarLiftSource? Source = null, bool Picking = false) : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        ArgumentNullException.ThrowIfNull(Selection);
        ArgumentNullException.ThrowIfNull(Destination);
        var drop = Destination.Drop(this, workspace, turn);
        var lift = workspace.Lifting(turn.Basis, WindowId, SpaceId, Selection);
        if (Source is not null && Source.Item.SourceIn(lift.Work.Space) != Source) throw new Rejected(new SelectionChanged());
        var edit = drop.Edit(workspace, turn, lift);
        if (Source is null) return edit;
        edit ??= new(turn.Basis, null);
        var events = edit.Events ?? SessionTabEvents.None;
        var landing = new SessionSidebarLanding(this, lift.Work.Selected.Roots, edit.Next);
        return edit with { Events = events with { Landing = landing } };
    }

    #endregion
}
