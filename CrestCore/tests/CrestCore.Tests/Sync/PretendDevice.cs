using System.Text.Json.Nodes;

using CrestCore.Contracts;

using static CrestCore.Tests.SyncFixtures;

namespace CrestCore.Tests;

/// A device with a core and files of its own that syncs through a
/// `PretendEngine`.
internal sealed class PretendDevice : IDisposable {
    #region Variables

    private readonly StorageDirectory directory = new();
    private readonly StoredSync stored;
    private readonly Random random;
    private readonly Guid window = Guid.NewGuid();

    internal CrestCore.Application.CrestApp App => stored.App;
    internal PretendEngine Engine { get; }

    /// The first tab of the first Space.
    internal SyncRecordReference Tab => new(SyncRecordKind.Tab, First.Tabs[0].Id);

    private SpaceState First => stored.Session.Current.Spaces[0];

    #endregion

    #region Constructors

    internal PretendDevice(JsonObject document, PretendCloud cloud, Random random) {
        this.random = random;
        stored = StoredSyncing(directory, document.DeepClone().AsObject());
        App.Send(new OpenCloudTransport(TransportSchema, Legacy: null));
        App.Send(new OpenWindow(window, stored.Workspace, Saved: true, null, null, [], RestoresTabs: true));
        Engine = new(App, cloud, random) { WhileWaiting = () => Edit("While waiting") };
    }

    public void Dispose() {
        stored.Dispose();
        directory.Dispose();
    }

    #endregion

    #region Actions - Browsing

    internal void Rename(string title) => App.Send(new RenameTab(stored.Workspace, First.Id, First.Tabs[0].Id, title));

    /// One edit a person makes, chosen at random.
    internal void Edit(string name) {
        var space = First;
        switch (random.Next(5)) {
            case 0 when space.Tabs.Count > 1:
                App.Send(new CloseTab(stored.Workspace, window, space.Id, space.Tabs[random.Next(space.Tabs.Count)].Id));
                break;
            case 1 when space.Tabs.Count > 0:
                App.Send(new RenameTab(stored.Workspace, space.Id, space.Tabs[random.Next(space.Tabs.Count)].Id, name));
                break;
            case 2:
                App.Send(new CreateFolder(stored.Workspace, space.Id, Guid.NewGuid(), TabPlacement.Saved, null, name, null, null, [], false));
                break;
            default:
                App.Send(new OpenTab(stored.Workspace, window, space.Id, Guid.NewGuid(),
                    new TabContent($"https://example.com/{Guid.NewGuid():N}", null, name), TabPlacement.Current, null, false, TabOpening.Beside));
                break;
        }
    }

    /// What the person sees, in an order two devices share.
    internal string Content() => string.Join('\n', stored.Session.Current.Spaces.SelectMany(space => (string[])[
        $"{space.Id} {space.Settings.Name}",
        .. space.Tabs.Select(tab => $"{space.Id} tab {tab.Id} {tab.CustomTitle ?? tab.Title} {tab.Url} {tab.FolderId} {tab.Placement.Name}"),
        .. space.ArchivedTabs.Select(closed => $"{space.Id} closed {closed.Tab.Id} {closed.Tab.Url}"),
        .. space.History.Select(visit => $"{space.Id} visit {visit.Id} {visit.Url} {visit.VisitCount}"),
        .. space.Folders.Select(folder => $"{space.Id} folder {folder.Id} {folder.Title}")]).Order(StringComparer.Ordinal));

    #endregion
}
