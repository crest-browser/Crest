using CrestCore.Application;
using CrestCore.Domain;

namespace CrestCore.Contracts;

#region Types

/// A topic Tidy found among a Space's loose open tabs: its name, in the app's
/// language, and its tabs in sidebar order.
public sealed record TidyTopic(string Title, IReadOnlyList<Guid> TabIds) {
    #region Variables

    internal bool HasEnoughTabs => TabIds.Count >= 2;

    #endregion
}

#endregion

/// Files a Space's loose open tabs into a group for each topic Tidy found, in
/// one edit. A topic joins the end of the group Tidy made for a topic of the
/// same name, which opens if it was collapsed; otherwise Tidy makes a group for
/// it where its first tab is. A group a person made is never filled. Only an
/// open tab outside every folder, group and split may be filed, each in one
/// topic: refused with `TabCannotBeTidied` for any other tab and
/// `TidyTopicNeedsTwoTabs` for a topic of fewer than two, and then nothing
/// changes. A model that ran asynchronously sends its `Snapshot` so the edit
/// first sets aside any pages that changed meanwhile.
public sealed record TidyTabs(Guid WorkspaceId, Guid SpaceId, IReadOnlyList<TidyTopic> Topics, TidySnapshot? Snapshot = null)
    : SessionIntent(WorkspaceId) {
    #region Actions - Session

    internal override SessionEdit? Edit(NativeSessionAuthority workspace, SessionTurn turn) {
        if (workspace.IsPrivateBrowsing) throw new Rejected(new UnavailableWhilePrivate());
        var topics = Snapshot?.Unchanged(Topics, workspace.Editable(turn.Basis, SpaceId)) ?? Topics;
        if (topics.Count == 0) return null;
        return workspace.Organizing(turn.Basis, SpaceId, SyncStaging.Creation, edited => {
            RequireTidyableTabs(edited, topics);
            var groupsByName = new Dictionary<string, Guid>();
            foreach (var topic in topics) {
                var title = NativeSessionAuthority.FolderTitle(topic.Title);
                var name = FolderState.MatchKey(title);
                var isNew = false;
                if (!groupsByName.TryGetValue(name, out var groupId)) {
                    if (edited.Folders.FirstOrDefault(folder => folder.TakesTidyTopic(name)) is { } made) {
                        groupId = made.Id;
                        edited.CollapseFolder(groupId, collapsed: false, turn.Now);
                    } else {
                        groupId = turn.Ids.Next();
                        isNew = true;
                        edited.AddFolder(groupId, title, TabPlacement.Current, isGroup: true, madeByTidy: true);
                        edited.SetFolderColor(groupId, FolderState.DefaultColor);
                    }
                    if (name.Length > 0) groupsByName[name] = groupId;
                }
                edited.FileTabs(topic.TabIds, TabPlacement.Current, groupId, turn.Now, isNew: isNew);
            }
        });
    }

    /// Checks every topic before anything changes.
    private static void RequireTidyableTabs(BrowserTabCollection edited, IReadOnlyList<TidyTopic> topics) {
        var filedTabIds = new HashSet<Guid>();
        foreach (var topic in topics) {
            if (!topic.HasEnoughTabs) throw new Rejected(new TidyTopicNeedsTwoTabs(topic.Title));
            foreach (var tabId in topic.TabIds) {
                if (!filedTabIds.Add(tabId) || !edited.Tab(tabId).State.IsLooseWebPage)
                    throw new Rejected(new TabCannotBeTidied(tabId));
            }
        }
    }

    #endregion
}
