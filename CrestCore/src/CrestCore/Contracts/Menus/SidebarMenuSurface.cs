namespace CrestCore.Contracts;

/// What the surface that shows a sidebar menu can do for its rows, which only
/// the platform knows. A surface that says nothing picks items for the
/// sidebar's selection where the platform's menus select.
/// `PinnedRoom` decides nothing: a window's pins take the room it reports
/// (see `ReportWindowRoom`).
public sealed record SidebarMenuSurface(bool SelectsItems = true, int? PinnedRoom = null) {
    #region Static Variables

    /// A surface that does everything, as a row or a choice that names none.
    internal static readonly SidebarMenuSurface Full = new();

    #endregion
}
