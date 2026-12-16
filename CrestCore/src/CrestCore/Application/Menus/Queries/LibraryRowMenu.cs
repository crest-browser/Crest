using CrestCore.Application;

namespace CrestCore.Contracts;

/// A page in a Library list or grid. Only records attached to this row
/// appear, so a paired result can forget one without removing the other.
/// Removing its history takes every visit to its address the group holds, as
/// they stood when the menu opened, since a paired row stands for all of them.
public sealed record LibraryRowMenu(Guid WorkspaceId, Guid WindowId, Guid SpaceId, UtilitySurface Surface,
    LibraryRecord? History, LibraryRecord? Archive) : Query<MenuAnswer> {
    #region Actions - Answering

    internal override MenuAnswer Answer(CrestApp app) {
        if (MenuSpace.Unlocked(app, WorkspaceId, WindowId, SpaceId) is not { } scope) return new([]);
        var history = History is not null && Surface.Includes(UtilitySurface.History)
            ? scope.Session.GroupHistory(scope.Space).FirstOrDefault(entry => entry.Id == History.Id) : null;
        var archive = Archive is not null && Surface.Includes(UtilitySurface.Archive)
            ? scope.Space.ArchivedTabs.FirstOrDefault(entry => entry.Tab.Id == Archive.Id) : null;
        var menu = new MenuBuilder();
        if (Uri.TryCreate(history?.Url ?? archive?.Tab.Url, UriKind.Absolute, out var address) && address.Host.Length > 0) {
            menu.Add(Website(address.Host, MenuLabel.OnlyWebsite, false));
            menu.Add(Website(address.Host, MenuLabel.ExcludeWebsite, true));
            menu.Separator();
        }
        if (history is not null) {
            LibraryRecord[] visits = [.. scope.Session.GroupHistory(scope.Space).Where(entry => entry.Url == history.Url)
                .Select(entry => new LibraryRecord(entry.Id, entry.LastVisitedAt))];
            menu.Add(new MenuActionRow(MenuLabel.RemoveHistoryEntry.Plain(), new SymbolMenuIcon(UtilitySurface.History.Symbol),
                new RemoveLibraryRecord(WorkspaceId, SpaceId, Surface, new(scope.Space.ProfileId, visits, [], [])), IsDestructive: true));
        }
        if (archive is not null && Archive is not null) {
            menu.Add(new MenuActionRow(MenuLabel.RemoveArchivedTab.Plain(), new SymbolMenuIcon(UtilitySurface.Archive.Symbol),
                new RemoveLibraryRecord(WorkspaceId, SpaceId, Surface, new(scope.Space.ProfileId, [], [Archive], [])), IsDestructive: true));
        }
        return menu.Build();
    }

    private MenuActionRow Website(string host, MenuLabel label, bool excluded) =>
        new(new MenuNamedTitle(label, host), new SymbolMenuIcon(excluded ? "minus.circle" : "globe"),
            new FilterLibraryWebsite(WorkspaceId, SpaceId, Surface, host, excluded));

    #endregion
}
