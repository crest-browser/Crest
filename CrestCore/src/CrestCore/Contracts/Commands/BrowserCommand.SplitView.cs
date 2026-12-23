using CrestCore.Application;

using static CrestCore.Contracts.ShortcutModifiers;

namespace CrestCore.Contracts;

public sealed partial class BrowserCommand {
    #region Static Variables

    public static readonly BrowserCommand SplitWithNextTab = new(Kinds.SplitWithNextTab, name: "splitWithNextTab",
        CommandSection.SplitView, title: "Split With Next Tab", symbol: "rectangle.split.2x1",
        searchTerms: "split view cards side by side columns",
        availableWhen: (facts, _) => facts.HasSplitCandidate,
        perform: run => {
            if (run.Window is { } window && run.Workspace is { } workspace && run.ShownSpace is { } space
                && run.ShownTab is { } tab && space.SplitCandidate(tab.Id) is { } candidate) {
                run.TryCommit(new JoinSplit(workspace.WorkspaceId, window.Id, space.Id, candidate, tab.Id, Index: null));
            }
        });

    // ⌃⌘←/→ is the one arrow pair left free: ⌥⌘←/→ switch Spaces and ⌥⌘↑/↓ tabs.
    // Splitting a single card stays menu-only because ⌘⇧+ collides with
    // zoom and ⌘W already closes the focused card. On Windows the same keys
    // move between virtual desktops, so the cards there wait for keys a
    // person chooses.
    public static readonly BrowserCommand FocusNextSplitCard = new(Kinds.FocusNextSplitCard, name: "focusNextSplitCard",
        CommandSection.SplitView, title: "Focus Next Split Card", symbol: "rectangle.righthalf.filled",
        shortcuts: ElseOnWindows(Special(ShortcutSpecialKey.RightArrow, Control | Command), windows: null),
        searchTerms: "split view cards focus cycle left right arrow",
        availableWhen: ShowingSplit, whenPageUsesKeys: ShortcutPreference.UseBoth, repeatsWhileHeld: true,
        perform: run => ShownSplit.Of(run)?.Focus(AdjacentDirection.Next, run));

    public static readonly BrowserCommand FocusPreviousSplitCard = new(Kinds.FocusPreviousSplitCard,
        name: "focusPreviousSplitCard", CommandSection.SplitView, title: "Focus Previous Split Card",
        symbol: "rectangle.lefthalf.filled",
        shortcuts: ElseOnWindows(Special(ShortcutSpecialKey.LeftArrow, Control | Command), windows: null),
        searchTerms: "split view cards focus cycle left right arrow",
        availableWhen: ShowingSplit, whenPageUsesKeys: ShortcutPreference.UseBoth, repeatsWhileHeld: true,
        perform: run => ShownSplit.Of(run)?.Focus(AdjacentDirection.Previous, run));

    // A fixed-direction arrow, not a mirroring backward or forward one: the
    // command names a side of the screen, and it still names that side in a
    // right-to-left layout. ⇧⌘←/→ shadows extend-selection only while a split
    // is on screen; the menu items carrying it are disabled otherwise. Which
    // way a card can move depends on the layout's direction, which the shell
    // passes in `CommandContext.LayoutDirection`.
    public static readonly BrowserCommand MoveSplitCardLeft = new(Kinds.MoveSplitCardLeft, name: "moveSplitCardLeft",
        CommandSection.SplitView, title: "Move Split Card Left", symbol: "arrow.left.square",
        shortcuts: Everywhere(Special(ShortcutSpecialKey.LeftArrow, Command | Shift)),
        searchTerms: "split view cards move reorder rearrange left right arrow",
        availableWhen: ShowingSplit, repeatsWhileHeld: true,
        perform: run => ShownSplit.Of(run)?.Move(run.LayoutDirection.LeftOffset, run));

    public static readonly BrowserCommand MoveSplitCardRight = new(Kinds.MoveSplitCardRight, name: "moveSplitCardRight",
        CommandSection.SplitView, title: "Move Split Card Right", symbol: "arrow.right.square",
        shortcuts: Everywhere(Special(ShortcutSpecialKey.RightArrow, Command | Shift)),
        searchTerms: "split view cards move reorder rearrange left right arrow",
        availableWhen: ShowingSplit, repeatsWhileHeld: true,
        perform: run => ShownSplit.Of(run)?.Move(run.LayoutDirection.RightOffset, run));

    public static readonly BrowserCommand RemoveTabFromSplit = new(Kinds.RemoveTabFromSplit, name: "removeTabFromSplit",
        CommandSection.SplitView, title: "Remove Tab From Split", symbol: "minus.rectangle",
        searchTerms: "split view card remove leave unsplit",
        availableWhen: ShowingSplit,
        perform: run => {
            if (run.ShownSpace is { } space && run.ShownTab is { } tab)
                run.TryCommit(new LeaveSplit(run.WorkspaceId, space.Id, tab.Id));
        });

    public static readonly BrowserCommand SeparateSplitTabs = new(Kinds.SeparateSplitTabs, name: "separateSplitTabs",
        CommandSection.SplitView, title: "Separate All Tabs", symbol: "rectangle.split.2x1.slash",
        shortcuts: ElseOnWindows(Character("u", Command | Option), windows: null),
        searchTerms: "split view break up unsplit separate cards",
        availableWhen: ShowingSplit, whenPageUsesKeys: ShortcutPreference.UseBoth,
        perform: run => {
            if (run.ShownSpace is { } space && run.ShownTab is { SplitGroupId: { } groupId })
                run.TryCommit(new DissolveSplit(run.WorkspaceId, space.Id, groupId));
        });

    #endregion

    #region Actions - Split View

    private static bool ShowingSplit(WindowCommandFacts facts, CommandPageFacts? _) => facts.CardCount > 1;

    #endregion
}
