namespace CrestCore.Contracts;

/// What the surface that shows a sidebar menu can do for its rows, which only
/// the platform knows. A surface that says nothing edits names, icons and
/// colors in place, picks items for the sidebar's selection where the
/// platform's menus select, and has room for every pin the session takes.
/// `PinnedRoom` is how many more pinned tabs the window's layout has room
/// for, or null when it sets no limit of its own.
public sealed record SidebarMenuSurface(bool EditsInPlace = true, bool SelectsItems = true, int? PinnedRoom = null) {
    #region Static Variables

    /// A surface that does everything, as a row or a choice that names none.
    internal static readonly SidebarMenuSurface Full = new();

    #endregion

    #region Actions - Pins

    /// Whether the window has room for `count` more pinned tabs.
    internal bool HasRoom(int count) => PinnedRoom is not { } room || count <= room;

    #endregion
}
