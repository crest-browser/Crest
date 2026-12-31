using CrestCore.Application;

namespace CrestCore.Contracts;

/// Freeze the exact records when Clear opens. A refresh can replace the
/// visible rows while the confirmation is open, never its deletion targets.
public sealed record ReviewWindowLibrary(LibraryVisit Visit) : Query<LibraryConfirmation> {
    #region Actions - Answering

    internal override LibraryConfirmation Answer(CrestApp app) {
        if (Visit.Current(app.Device) is not { } view ||
            MenuSpace.Shown(app, view.WorkspaceId, Visit.WindowId, view.Draft.SpaceId, view.Draft.ProfileId) is null) return new(null);
        lock (app.Device.Gate) {
            if (view.Library.Current?.Visit != Visit || view.Library.Pages is not { } pages) return new(null);
            List<LibraryRecord> history = view.Draft.Surface == UtilitySurface.History ? new(pages.Entries.Count) : [];
            List<LibraryRecord> archive = [], files = [];
            foreach (var entry in pages.Entries) {
                if (entry.History is { } visit) history.Add(new(visit.Id, visit.LastVisitedAt));
                if (entry.DownloadPhase is { IsLive: false }) files.Add(new(entry.Id, entry.Date));
                if (entry.ArchiveFilterGroup is not null && entry.Row is ArchiveUtilityRow row) {
                    archive.Add(new(row.Id, row.ArchivedTab.ArchivedAt));
                    history.AddRange(row.Visits);
                }
            }
            int count = history.Count + archive.Count + files.Count;
            if (count == 0) return new(null);
            var id = app.Ids.Next();
            view.Library.Remember(id, new(view.Draft.ProfileId, history, archive, files));
            return new(new(count, history.Count, archive.Count, files.Count, new(Visit, id)));
        }
    }

    #endregion
}
