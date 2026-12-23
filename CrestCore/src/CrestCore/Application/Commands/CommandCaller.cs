using CrestCore.Contracts;

namespace CrestCore.Application;

/// Who asked for what a command turn runs: a command named outright, as a key
/// or a button names one, or a row chosen from a menu.
/// `Choice`: The row the person chose, or null for a command named outright.
/// `Surface`: What the surface that showed the menu can do now, when it said.
internal sealed record CommandCaller(MenuChoice? Choice, SidebarMenuSurface? Surface) {
    #region Static Variables

    /// A command named outright. The platform asked the pages it closes, where
    /// it asks them itself, before it named the command.
    internal static readonly CommandCaller Direct = new(Choice: null, Surface: null);

    #endregion

    #region Variables

    /// Whether the person chose a menu's row.
    internal bool ChoseRow => Choice is not null;

    #endregion

    #region Actions - Reading

    /// The window that hears what a turn at `place` asks of the platform. A
    /// command is for the window its context names, though the core may not
    /// know it, as closing a window it never opened is. A row is for its
    /// window only while that is open, and for the application after that.
    internal Guid? WindowAt(CommandPlace place) => ChoseRow ? place.Window?.Id : place.Context.WindowId;

    #endregion
}
