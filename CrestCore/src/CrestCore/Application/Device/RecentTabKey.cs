using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// A key that means something while recent tabs are held, whatever the Most
/// Recent Tab commands are bound to: the arrows and the numbers move the
/// highlight, Return chooses and Escape cancels.
internal sealed class RecentTabKey {
    #region Static Variables

    internal static readonly RecentTabKey Escape = new(ShortcutSpecialKey.Escape, hold => hold.Cancel());

    private static readonly RecentTabKey[] All = [
        Escape,
        new(ShortcutSpecialKey.ReturnKey, hold => hold.Choose()),
        new(ShortcutSpecialKey.LeftArrow, hold => hold.Step(AdjacentDirection.Previous)),
        new(ShortcutSpecialKey.UpArrow, hold => hold.Step(AdjacentDirection.Previous)),
        new(ShortcutSpecialKey.RightArrow, hold => hold.Step(AdjacentDirection.Next)),
        new(ShortcutSpecialKey.DownArrow, hold => hold.Step(AdjacentDirection.Next)),
        .. Enumerable.Range(0, Window.RecentLimit).Select(index =>
            new RecentTabKey(ShortcutChord.Character($"{index + 1}", 0), hold => hold.Reach(index)))
    ];

    #endregion

    #region Variables

    private readonly ShortcutChord key;
    private readonly Action<RecentTabHold> press;

    #endregion

    #region Constructors

    private RecentTabKey(ShortcutChord key, Action<RecentTabHold> press) {
        this.key = key;
        this.press = press;
    }

    private RecentTabKey(ShortcutSpecialKey key, Action<RecentTabHold> press) : this(ShortcutChord.Special(key.Name, 0), press) { }

    #endregion

    #region Actions - Pressing

    /// The key `pressed` is, given without its modifiers, or null for one that
    /// means nothing here.
    internal static RecentTabKey? Pressed(ShortcutChord pressed) => Array.Find(All, candidate => candidate.key == pressed);

    /// Does in `hold` what the key means.
    internal void Press(RecentTabHold hold) => press(hold);

    #endregion
}
