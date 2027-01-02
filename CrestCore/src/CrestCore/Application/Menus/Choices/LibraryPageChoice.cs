using CrestCore.Application;

namespace CrestCore.Contracts;

/// A History or Archive row in the Library the person is looking at.
/// A paired row restores the tab. Neither the menu nor the primary action
/// accepts a page address from the host.
public sealed record LibraryPageChoice(LibraryVisit Visit, Guid RowId, bool IsArchive) : MenuChoice {
    #region Actions - Choosing

    internal (MenuSpace Scope, LibraryDraft Draft, UtilityEntry Entry)? Current(CrestApp app) {
        if (Visit.Current(app.Device) is not { } view) return null;
        var draft = view.Draft;
        if (MenuSpace.Shown(app, view.WorkspaceId, Visit.WindowId, draft.SpaceId, draft.ProfileId) is not { } scope) return null;
        lock (app.Device.Gate) {
            if (view.Library.Current?.Visit != Visit) return null;
            var entry = view.Library.Pages?.Entries.Find(item =>
                item.Id == RowId && item.DownloadPhase is null && (item.History is null) == IsArchive);
            return entry is null ? null : (scope, draft, entry);
        }
    }

    internal override void Perform(CommandTurn turn) {
        if (turn.WindowId != Visit.WindowId || Current(turn.App) is not { } page) return;
        var (scope, draft, entry) = page;
        if (IsArchive) {
            turn.SelectTab(new RestoreArchivedTab(scope.WorkspaceId, Visit.WindowId, draft.SpaceId, RowId), draft.SpaceId, RowId);
        } else if (scope.Session.GroupHistory(scope.Space).FirstOrDefault(item => item.Id == RowId) is { } visit
            && visit.Url == entry.History?.Url) {
            var tabId = turn.NextId();
            turn.SelectTab(new OpenTab(scope.WorkspaceId, Visit.WindowId, draft.SpaceId, tabId,
                new TabContent(visit.Url, View: null, Title: null), TabPlacement.Current,
                AfterTabId: null, Shows: true, TabOpening.Link), draft.SpaceId, tabId);
        }
    }

    #endregion
}
