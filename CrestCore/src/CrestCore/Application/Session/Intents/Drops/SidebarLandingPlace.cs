using CrestCore.Application;

namespace CrestCore.Contracts;

/// The semantic destination a measured sidebar aim names. Each case resolves
/// itself to the existing `SidebarDrop` intent on the commit's own basis.
[ContractUnion]
public abstract record SidebarLandingPlace {
    #region Variables

    /// The Space this place takes the lift to, or null for its own.
    internal virtual Guid? OtherSpaceId => null;

    #endregion

    #region Abstract Methods

    /// The `SidebarDrop` intent that lands `placement` at this destination in
    /// `workspace` on `turn`'s basis.
    internal abstract SidebarDrop Drop(PlaceSidebarLift placement, NativeSessionAuthority workspace, SessionTurn turn);

    #endregion

    #region Actions - Landing

    /// The folder the drop made for its rows, if it made one.
    internal virtual Guid? NewFolder(SpaceState space) => null;

    #endregion
}
