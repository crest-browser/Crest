import { type PageState, ReleasePage, type TabPagePutAway, TabPlacement, TabSurface } from "@crest/contracts";
import type { WorkspaceModel } from "@crest/core-client";

import type { Session } from "../boot";

/**
 * Whether `page`, a tab's page, still belongs to a web-page tab in `workspace`,
 * as `BrowserPageReconciliation` and `BrowserPageHost.serves` check on the Mac:
 * its Space stays in the workspace, and that Space, or the primary whose
 * pinned tabs it shows, holds the tab as a web page under the same profile.
 */
export function servesTabPage(workspace: WorkspaceModel | undefined, page: PageState): boolean {
  if (!workspace || !page.tabId) return false;
  const space = workspace.spaces.get(page.spaceId);
  if (!space) return false;
  const pinOwner = space.pinOwnerId ? workspace.spaces.get(space.pinOwnerId) : undefined;
  const tab = space.tabs.find((candidate) => candidate.id === page.tabId && (!pinOwner || candidate.placement !== TabPlacement.pinned))
    ?? (pinOwner && pinOwner.profileId === space.profileId
      ? pinOwner.tabs.find((candidate) => candidate.id === page.tabId && candidate.placement === TabPlacement.pinned)
      : undefined);
  return tab?.surface === TabSurface.webPage;
}

/**
 * Keeps the core's tab pages in line with this window's workspace, as the Mac's
 * `BrowserPageHost.reconcile` and `BrowserPageOwner.followPutAwayPages` do:
 * lets go of any tab page whose tab was archived, deleted or moved to another
 * Space or profile, and closes each saved or pinned tab's page that this window
 * put away, keeping its restore state when the core says to. Answers the call
 * that stops following.
 */
export function reconcileTabPages(session: Session): () => void {
  const { core, workspaceId, windowId } = session;
  const released = new Set<string>();

  const release = (pageId: string, keepsState: boolean) => {
    if (released.has(pageId)) return;
    released.add(pageId);
    void core.send(ReleasePage({ pageId, keepsState })).catch(() => {
      released.delete(pageId);
    });
  };

  const reconcile = () => {
    for (const pageId of released) {
      if (!core.state.pages.has(pageId)) released.delete(pageId);
    }
    const workspace = core.state.workspaces.get(workspaceId);
    for (const page of core.state.pages.values()) {
      if (page.workspaceId !== workspaceId || !page.tabId) continue;
      if (!servesTabPage(workspace, page)) release(page.id, false);
    }
  };

  const putAway = (change: TabPagePutAway) => {
    if (change.workspaceId !== workspaceId || change.windowId !== windowId) return;
    const workspace = core.state.workspaces.get(workspaceId);
    const space = workspace?.spaces.get(change.spaceId);
    if (!workspace || !space) return;
    for (const page of core.state.pages.values()) {
      if (page.workspaceId !== workspaceId || page.tabId !== change.tabId) continue;
      const pageSpace = workspace.spaces.get(page.spaceId);
      if (!pageSpace || pageSpace.profileId !== space.profileId) continue;
      if (page.spaceId === space.id || servesTabPage(workspace, page)) {
        release(page.id, change.keepsState);
      }
    }
  };

  reconcile();
  const stopState = core.state.subscribe(reconcile);
  const stopPutAway = core.state.followPutAwayPages(putAway);
  return () => {
    stopState();
    stopPutAway();
  };
}
