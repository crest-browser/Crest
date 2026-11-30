import type { LinkRoute, SpaceState } from "@crest/contracts";

import type { Session } from "../Session";
import { coreState } from "../use-core";

/**
 * The routes that send links from other apps to a Space, which the core
 * leaves to the platform (`SettingsSurface.linkRoutes`), as the Mac's
 * BrowserLinkRoutingSection lists them: the routes in the order they are
 * tried, the Spaces a route can open in, and the Space a new route opens in,
 * the one the window shows.
 */
export class LinkRoutes {
    // #region Variables

    /** The session whose core the routes' edits go to. */
    public readonly session: Session;

    /** The routes, in the order they are tried. */
    public get current(): readonly LinkRoute[] {
        return coreState(this.session).links?.routes ?? [];
    }

    /** The Spaces of the window's workspace, in order. */
    public get spaces(): readonly SpaceState[] {
        const workspace = coreState(this.session).workspaces.get(this.session.workspaceId);
        return (workspace?.order ?? []).flatMap((id) => workspace?.spaces.get(id) ?? []);
    }

    /** The Space a new route opens in: the one the window shows, else the first. */
    public get newRouteSpaceId(): string {
        return coreState(this.session).windows.get(this.session.windowId)?.shownSpaceId ?? this.spaces[0]?.id ?? "";
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        this.session = session;
    }

    // #endregion
}
