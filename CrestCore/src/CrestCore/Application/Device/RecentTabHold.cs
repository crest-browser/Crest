using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

/// One hold of a Most Recent Tab shortcut in a window, from the first press to
/// the release: which of the window's recent tabs is highlighted, whether they
/// show yet, and what each key, release or change of the tabs does.
///
/// The list keeps the order it had when the hold began. An item whose tabs all
/// went leaves it, and nothing joins it. Letting go of the held keys chooses
/// the highlighted item, and Shift is never one of them, since it only turns a
/// step around.
internal sealed class RecentTabHold {
    #region Variables

    /// The window the hold is in, and the Space it showed when the hold began.
    internal Guid WindowId { get; }
    internal Guid SpaceId { get; }
    /// The modifiers whose release ends the hold.
    internal ShortcutModifiers Modifiers { get; }

    /// Whether the hold is over, and the item it chose, if any.
    internal bool HasEnded { get; private set; }
    internal RecentTabItem? Chosen { get; private set; }

    /// The item whose tab was asked to close, until its page answered.
    internal RecentTabItem? Closing { get; private set; }
    /// Whether `Closing` is the only item left.
    internal bool ClosesLast => Closing is not null && items.Count == 1;

    /// Shows the list once the hold lasts, unless it ends first.
    internal IDisposable? Delay { get; set; }

    /// What the window shows of the hold.
    internal HeldRecentTabs State => new([.. items], highlighted, isDue && !isReleased, Closing is not null, Modifiers);

    /// The item on screen when the hold began, which choosing changes nothing.
    private readonly RecentTabItem shown;
    /// The direction each key bound to a Most Recent Tab command steps in
    /// while Shift is up.
    private readonly Dictionary<ShortcutChord, AdjacentDirection> steps;
    private readonly InterfaceLayoutDirection layoutDirection;
    /// The keys that close the highlighted item's tab.
    private readonly ShortcutChord closeKeys;
    private readonly List<RecentTabItem> items;
    private int highlighted;
    /// The hold lasted, or a key moved the highlight.
    private bool isDue;
    /// The keys were let go while a page answered whether it may close.
    private bool isReleased;

    private RecentTabItem? Highlighted => highlighted < items.Count ? items[highlighted] : null;

    #endregion

    #region Constructors

    /// A hold `command`'s keys began over `items`, the shown one first, with
    /// `bindings` for the keys of both Most Recent Tab commands. Null when its
    /// keys hold no modifier but Shift, so no release would end it, or when
    /// there is nothing to switch between.
    internal static RecentTabHold? Begin(Guid windowId, Guid spaceId, BrowserCommand command, IReadOnlyList<ShortcutBinding> bindings,
        IReadOnlyList<RecentTabItem> items, InterfaceLayoutDirection layoutDirection, DevicePlatform platform) {
        if (command.RecentTabDirection is not { } direction || items.Count == 0
            || bindings.FirstOrDefault(binding => binding.Command == command)?.Keys is not { } keys
            || (keys.Modifiers & ~ShortcutModifiers.Shift) is var held && held == ShortcutModifiers.None)
            return null;
        return new(windowId, spaceId, direction, held, bindings, items, layoutDirection, platform);
    }

    private RecentTabHold(Guid windowId, Guid spaceId, AdjacentDirection direction, ShortcutModifiers held,
        IReadOnlyList<ShortcutBinding> bindings, IReadOnlyList<RecentTabItem> items, InterfaceLayoutDirection layoutDirection,
        DevicePlatform platform) {
        WindowId = windowId;
        SpaceId = spaceId;
        Modifiers = held;
        this.layoutDirection = layoutDirection;
        this.items = [.. items];
        shown = items[0];
        highlighted = direction.From(0, items.Count);
        closeKeys = ShortcutChord.Character("w", (int)(platform.HasCommandKey ? ShortcutModifiers.Control : ShortcutModifiers.Command));
        // Tab always steps on. A key's own direction is the one it has without
        // Shift, which turns it around: Control-Shift-Tab is Tab's backward.
        steps = new() { [ShortcutChord.Special(ShortcutSpecialKey.Tab.Name, 0)] = AdjacentDirection.Next };
        foreach (var binding in bindings) {
            if (binding is { Command.RecentTabDirection: { } way, Keys: { } keys })
                steps[Unmodified(keys)] = keys.Modifiers.HasFlag(ShortcutModifiers.Shift) ? way.Reversed : way;
        }
    }

    #endregion

    #region Actions - Keys

    /// A key pressed while held, `keys` with every modifier down with it. A
    /// press without the held modifiers means their release never arrived.
    /// While a page answers whether it may close, only Escape does anything.
    internal void Press(KeyCombination keys, bool isRepeat) {
        Hold(keys.Modifiers);
        if (HasEnded || isReleased) return;
        var pressed = Unmodified(keys);
        if (Closing is not null) {
            if (RecentTabKey.Pressed(pressed) == RecentTabKey.Escape) End(chosen: null);
        } else if (isDue && Modifiers == (ShortcutModifiers)closeKeys.Modifiers && ShortcutChord.Of(keys) == closeKeys) {
            if (!isRepeat) Closing = Highlighted;
        } else if (steps.TryGetValue(pressed, out var direction)) {
            Step(keys.Modifiers.HasFlag(ShortcutModifiers.Shift) ? direction.Reversed : direction);
        } else {
            RecentTabKey.Pressed(layoutDirection.TurnsArrows ? pressed.Turned : pressed)?.Press(this);
        }
    }

    /// The modifiers down now. Letting go of a held one ends the hold on the
    /// highlighted item, once a page that is asked has answered.
    internal void Hold(ShortcutModifiers down) {
        if ((down & Modifiers) == Modifiers) return;
        if (Closing is null) Choose();
        else isReleased = true;
    }

    /// Moves the highlight one item in `direction`, wrapping, and shows the
    /// list.
    internal void Step(AdjacentDirection direction) {
        isDue = true;
        highlighted = direction.From(highlighted, items.Count);
    }

    /// Highlights the item at `index`, if the list has one, and shows the
    /// list, as its number does.
    internal void Reach(int index) {
        isDue = true;
        Highlight(index);
    }

    /// The hold lasted, so the list shows.
    internal void Show() => isDue = true;

    private static ShortcutChord Unmodified(KeyCombination keys) => ShortcutChord.Of(keys with { Modifiers = ShortcutModifiers.None });

    #endregion

    #region Actions - Pointer

    /// Highlights the item at `index`, as the pointer over it does.
    internal void Highlight(int index) {
        if (Closing is null && index >= 0 && index < items.Count) highlighted = index;
    }

    /// Chooses the item at `index`, as a click on it does.
    internal void Choose(int index) {
        if (Closing is not null || index < 0 || index >= items.Count) return;
        highlighted = index;
        Choose();
    }

    #endregion

    #region Actions - Ending

    /// Ends the hold on the highlighted item. Tabs it closed stay closed
    /// however it ends.
    internal void Choose() => End(Highlighted is { } item && item != shown ? item : null);

    /// Ends the hold and leaves the window as it is.
    internal void Cancel() => End(chosen: null);

    private void End(RecentTabItem? chosen) {
        HasEnded = true;
        Chosen = chosen;
    }

    #endregion

    #region Actions - Tabs

    /// Follows what the window can switch between now. The highlight stays on
    /// its item while that is listed, or else goes to the first item after it
    /// that is, or the last one before it. With no item left the hold ends.
    internal void Follow(IReadOnlyList<RecentTabItem> now) {
        if (Closing is not null) return;
        List<RecentTabItem> kept = [];
        List<int> places = [];
        for (int index = 0; index < items.Count; index++) {
            var tabs = items[index].TabIds;
            if (now.FirstOrDefault(item => item.TabIds.Intersect(tabs).Any()) is not { } current || kept.Contains(current)) continue;
            kept.Add(current);
            places.Add(index);
        }
        int place = places.FindIndex(index => index >= highlighted);
        items.Clear();
        items.AddRange(kept);
        highlighted = place >= 0 ? place : Math.Max(kept.Count - 1, 0);
        if (kept.Count == 0) Cancel();
    }

    /// The page of `Closing` answered. A closed item leaves the list, and the
    /// item after it takes its place under the highlight. Keys let go
    /// meanwhile end the hold now: on the highlighted item, or on none when
    /// the tab stayed.
    internal void Closed(bool succeeded, IReadOnlyList<RecentTabItem> now) {
        if (Closing is not { } closed) return;
        Closing = null;
        if (succeeded) {
            items.Remove(closed);
            highlighted = Math.Min(highlighted, Math.Max(items.Count - 1, 0));
            Follow(now);
        }
        if (HasEnded || !isReleased) return;
        if (succeeded) Choose();
        else Cancel();
    }

    #endregion
}
