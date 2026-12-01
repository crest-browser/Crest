using CrestCore.Application;

namespace CrestCore.Contracts;

/// The rows that split, keep, copy, unload, archive or delete the picked
/// tabs, and select every row or none, as `BrowserTabBatchMenu` offers them.
public sealed partial class SelectionMenuAction {
    #region Static Variables

    public static readonly SelectionMenuAction CombineInSplitView = Committing(name: "combineInSplitView",
        MenuLabel.CombineInSplitView, symbol: "rectangle.split.2x1",
        subject => new SplitTabs(subject.WorkspaceId, subject.WindowId, subject.SpaceId, subject.Selection, TargetTabId: null,
            Index: null),
        SidebarReselection.Items, offers: subject => HoldsTabsAlone(subject) && subject.Scope.Platform.SupportsSplitView);

    /// Dissolves the splits the picked tabs belong to, offered while one does.
    public static readonly SelectionMenuAction SeparateSplits = Committing(name: "separateSplits",
        MenuLabel.SeparateSelectedSplits, symbol: "rectangle.split.2x1.slash",
        subject => new SeparateSplits(subject.WorkspaceId, subject.WindowId, subject.SpaceId, subject.Selection),
        SidebarReselection.Items,
        offers: subject => HoldsTabsAlone(subject) && subject.Selected.Members.Any(member => member.SplitGroupId is not null));

    public static readonly SelectionMenuAction KeepPagesLoaded = Committing(name: "keepPagesLoaded", MenuLabel.KeepPagesLoaded,
        symbol: "lock", subject => new KeepTabsLoaded(subject.WorkspaceId, subject.WindowId, subject.SpaceId, subject.Selection,
            Keeps: true),
        SidebarReselection.Items, offers: HoldsTabsAlone);

    public static readonly SelectionMenuAction StopKeepingPagesLoaded = Committing(name: "stopKeepingPagesLoaded",
        MenuLabel.StopKeepingPagesLoaded, symbol: "lock.open", Releasing, SidebarReselection.Items, offers: HoldsTabsAlone);

    /// Copies the picked tabs to the end of the open tabs, and selects the
    /// copies.
    public static readonly SelectionMenuAction Duplicate = Committing(name: "duplicate", MenuLabel.DuplicateTabs,
        symbol: "plus.square.on.square",
        subject => new DuplicateTabs(subject.WorkspaceId, subject.WindowId, subject.SpaceId, subject.Selection),
        SidebarReselection.Copies, offers: HoldsTabsAlone, hasShortcut: true);

    /// Lets each picked tab's page go, which the platform asks of the pages,
    /// and clears the selection, when the core would let them unload.
    public static readonly SelectionMenuAction Unload = new(name: "unload", MenuLabel.UnloadPages, symbol: "minus",
        offers: HoldsTabsAlone, allows: subject => subject.Scope.Allows(Releasing(subject)),
        perform: (subject, turn) => {
            if (subject.Scope.Refusal(Releasing(subject)) is { } refusal) {
                turn.Announce(refusal);
                return;
            }
            turn.Request(new UnloadHostTabs([.. subject.Selected.Members.Select(member => member.Id)]));
            turn.Request(new ClearSidebarSelection(subject.SpaceId, turn.Context.SelectionRevision));
        });

    /// Archives the picked open tabs. The Mac first asks each page whether it
    /// may close (`performPageDismissal` in `BrowserTabBatchActions.perform`,
    /// `CrestShared/Features/Sidebar/Services/BrowserTabBatchActions.swift`);
    /// that gating is added when the Mac adopts this row. Until then it
    /// commits at once, as the desktop interface does today.
    public static readonly SelectionMenuAction Archive = Committing(name: "archive", MenuLabel.ArchiveSelectedTabs,
        symbol: "archivebox", subject => new CloseTabs(subject.WorkspaceId, subject.WindowId, subject.SpaceId, subject.Selection),
        SidebarReselection.Cleared, offers: HoldsTabsAlone, hasShortcut: true);

    /// Deletes the picked tabs, pinned and saved ones too. The Mac first asks
    /// each page whether it may close (`performPageDismissal` in
    /// `BrowserTabBatchActions.perform`,
    /// `CrestShared/Features/Sidebar/Services/BrowserTabBatchActions.swift`);
    /// that gating is added when the Mac adopts this row. Until then it
    /// commits at once, as the desktop interface does today.
    public static readonly SelectionMenuAction Delete = Committing(name: "delete", MenuLabel.DeleteTabs, symbol: "trash",
        subject => new DeleteTabs(subject.WorkspaceId, subject.WindowId, subject.SpaceId, subject.Selection),
        SidebarReselection.Cleared, offers: HoldsTabsAlone, isDestructive: true, hasShortcut: true);

    public static readonly SelectionMenuAction SelectAllTabs = Requesting(name: "selectAllTabs", MenuLabel.SelectAllTabs,
        symbol: "checkmark.circle", (subject, _) => new SelectAllSidebarItems(subject.SpaceId), offers: HoldsTabsAlone);

    public static readonly SelectionMenuAction SelectAllItems = Requesting(name: "selectAllItems", MenuLabel.SelectAllItems,
        symbol: "checkmark.circle", (subject, _) => new SelectAllSidebarItems(subject.SpaceId),
        offers: subject => subject.HoldsFolders);

    public static readonly SelectionMenuAction DeselectAll = Requesting(name: "deselectAll", MenuLabel.DeselectAll,
        symbol: "xmark.circle",
        (subject, turn) => new ClearSidebarSelection(subject.SpaceId, turn.Context.SelectionRevision), offers: _ => true);

    #endregion
}
