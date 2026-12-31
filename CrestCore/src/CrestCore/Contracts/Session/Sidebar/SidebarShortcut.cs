using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

#region Types

/// What the sidebar takes a key for while it has the keyboard. The window
/// answers whether the action had a target before a command takes the key.
[ContractUnion(HasVisitor = true)]
public abstract record SidebarKeyAction;

/// Moves from the row with keyboard focus, or the selection's own focus.
public sealed record MoveSidebarFocus(StepRow Step) : SidebarKeyAction;

/// Opens the focused tab or toggles the focused folder.
public sealed record ActivateSidebarFocus : SidebarKeyAction;

/// Takes the rows the window lists now.
public sealed record PickAllSidebarRows : SidebarKeyAction;

/// Releases the picks. Escape also cancels a drag.
public sealed record ClearSidebarPicks(bool CancelsDrag) : SidebarKeyAction;

/// Runs the same action as choosing the row in the selection's menu.
public sealed record ApplySelectionMenuAction(SelectionMenuAction Action) : SidebarKeyAction;

#endregion

/// A chord the sidebar answers before the window's commands, matching
/// `Keys` after leaving out any `Ignored` modifiers the person held.
public sealed record SidebarShortcut(KeyCombination Keys, ShortcutModifiers Ignored, SidebarKeyAction Action) {
    #region Actions - Bindings

    /// The selection's keys, in the same reading direction as the command
    /// catalog. A Mac keeps moving with Option or Control held. On Windows
    /// Alt and the Windows key belong to the system.
    internal static IReadOnlyList<SidebarShortcut> For(DevicePlatform platform, InterfaceLayoutDirection direction) {
        var extra = platform.HasCommandKey ? Option | Control : None;
        var any = extra | Command | Shift;
        List<SidebarShortcut> keys = [
            new(new(ShortcutSpecialKey.Escape.Name, true, None), any, new ClearSidebarPicks(CancelsDrag: true)),
            new(new(ShortcutSpecialKey.ReturnKey.Name, true, None), any, new ActivateSidebarFocus()),
            new(new("a", false, Command), extra, new PickAllSidebarRows()),
            new(new("a", false, Command | Shift), extra, new ClearSidebarPicks(CancelsDrag: false)),
            new(new("c", false, Command), None, new ApplySelectionMenuAction(SelectionMenuAction.CopyLinks)),
            new(new("d", false, Command), None, new ApplySelectionMenuAction(SelectionMenuAction.Duplicate)),
            DeleteWith(ShortcutSpecialKey.Delete),
        ];
        if (!platform.HasCommandKey) keys.Add(DeleteWith(ShortcutSpecialKey.ForwardDelete));

        void Move(ShortcutSpecialKey key, bool backwards, bool toEdge = false) {
            foreach (var held in new[] { None, Shift, Command, Command | Shift }) {
                var step = new StepRow(null, backwards, toEdge || held.HasFlag(Command), held.HasFlag(Shift));
                keys.Add(new(new(key.Name, true, held), extra, new MoveSidebarFocus(step)));
            }
        }
        Move(ShortcutSpecialKey.UpArrow, backwards: true);
        Move(ShortcutSpecialKey.DownArrow, backwards: false);
        Move(ShortcutSpecialKey.LeftArrow, backwards: direction.LeftOffset < 0);
        Move(ShortcutSpecialKey.RightArrow, backwards: direction.RightOffset < 0);
        Move(ShortcutSpecialKey.Home, backwards: true, toEdge: true);
        Move(ShortcutSpecialKey.End, backwards: false, toEdge: true);
        return keys.AsReadOnly();
    }

    private static SidebarShortcut DeleteWith(ShortcutSpecialKey key) =>
        new(new(key.Name, true, Command), None, new ApplySelectionMenuAction(SelectionMenuAction.Delete));

    #endregion
}
