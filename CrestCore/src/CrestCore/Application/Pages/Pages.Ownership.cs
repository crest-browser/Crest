using CrestCore.Contracts;
using CrestCore.Domain;

namespace CrestCore.Application;

internal sealed partial class Pages {
    #region Variables

    /// The session of each workspace the pages last followed, so a turn that
    /// moved and closed no tab looks at none of them.
    private readonly Dictionary<Guid, SessionState> followed = [];

    #endregion

    #region Actions - Ownership

    /// Has every page follow the tab that owns it, and opens the pages of the
    /// cards windows show now. It runs once at the end of each turn, report
    /// and drain, so whatever moved, closed or archived a tab, a person, a
    /// page, the cleanup of unused tabs or another device, no page outlives
    /// its tab. Answers whether a page went. A platform that keeps its tabs'
    /// pages itself does both itself.
    internal bool SettleTabs(CoreTurn turn) {
        var released = device.Platform.Tabs.ManagesTabPageResidency && FollowTabs(turn);
        OpenShown(turn);
        return released;
    }

    /// Lets go of each page, and of each Peek, whose tab its workspace no
    /// longer holds, keeping what an archived tab needs to be reopened. A tab
    /// that left for another Space has no way back to the tab that opened it.
    private bool FollowTabs(CoreTurn turn) {
        var released = false;
        foreach (var pages in open.Values.GroupBy(page => page.WorkspaceId).ToArray()) {
            if (device.Attached(pages.Key) is not { } workspace) continue;
            var session = workspace.Current;
            if (followed.TryGetValue(pages.Key, out var last) && ReferenceEquals(last, session)) continue;
            followed[pages.Key] = session;
            foreach (var page in pages) {
                if ((page.TabId ?? page.UnloadsWithTab) is not { } tabId || workspace.IsDeleting(page.SpaceId)
                    || Held(page.WorkspaceId, page.SpaceId, tabId) is not null) continue;
                if (session.Spaces.Any(space => space.Tabs.Any(tab => tab.Id == tabId))) {
                    if (page.OpenerTabId is not null) Update(page, turn.Changes, page.ForgetOpener);
                    continue;
                }
                new ReleasePage(page.Id, KeepsState: page.TabId is not null && IsArchived(page.WorkspaceId, page.SpaceId, tabId))
                    .Apply(this, turn);
                released = true;
            }
        }
        return released;
    }

    #endregion
}
