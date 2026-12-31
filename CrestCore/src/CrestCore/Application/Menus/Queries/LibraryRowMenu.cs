using CrestCore.Application;

namespace CrestCore.Contracts;

/// A page in a Library list or grid. Only records attached to this row
/// appear, so a paired result can forget one without removing the other.
/// Removing its history takes every visit the row stands for, and no other. A
/// tab a sync closed with others offers to restore them all.
public sealed record LibraryRowMenu(LibraryVisit Visit, Guid RowId, bool IsArchive) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        if (Visit.Current(app.Device) is not { } view) return new([]);
        var draft = view.Draft;
        if (MenuSpace.Shown(app, view.WorkspaceId, Visit.WindowId, draft.SpaceId, draft.ProfileId) is not { } scope) return new([]);
        UtilityEntry? entry;
        lock (app.Device.Gate) {
            if (view.Library.Current?.Visit != Visit) return new([]);
            entry = view.Library.Pages?.Entries.Find(item =>
                item.Id == RowId && item.DownloadPhase is null && (item.History is null) == IsArchive);
        }
        if (entry is null) return new([]);
        var paired = IsArchive ? (ArchiveUtilityRow)entry.Row : null;
        var archive = paired is null ? null : scope.Space.ArchivedTabs.FirstOrDefault(item => item.Tab.Id == RowId);
        IReadOnlyList<LibraryRecord> records = paired?.Visits ?? [new(entry.Id, entry.Date)];
        var history = (entry.History ?? paired?.History) is { } visit
            ? scope.Session.GroupHistory(scope.Space).FirstOrDefault(item => item.Id == visit.Id) : null;
        var menu = new MenuBuilder();
        if (archive is not null && SyncedTabRestore.Of(archive, SyncedTabRestore.Counts(scope.Space)) is { } restore) {
            menu.Add(new MenuActionRow(MenuLabel.RestoreSyncedTabs.Counting(restore.Count), new SymbolMenuIcon("arrow.uturn.backward"),
                new RestoreSyncedRow(view.WorkspaceId, draft.SpaceId, restore)));
        }
        if ((history?.Url ?? archive?.Tab.Url) is { } url) menu.Add(FilterLibraryWebsite.Rows(scope, draft.Surface, new WebAddress(url).Host));
        menu.Separator();
        if (archive is not null && paired is not null) {
            menu.Add(new MenuActionRow(MenuLabel.RemoveArchivedTab.Plain(), new SymbolMenuIcon(UtilitySurface.Archive.Symbol),
                new RemoveLibraryRecord(draft.Visit, new(scope.Space.ProfileId, [], [new(RowId, paired.ArchivedTab.ArchivedAt)], [])), IsDestructive: true));
        }
        if (history is not null) {
            menu.Add(new MenuActionRow(MenuLabel.RemoveHistoryEntry.Plain(), new SymbolMenuIcon(UtilitySurface.History.Symbol),
                new RemoveLibraryRecord(draft.Visit, new(scope.Space.ProfileId, records, [], [])), IsDestructive: true));
        }
        return menu.Build();
    }

    #endregion
}
