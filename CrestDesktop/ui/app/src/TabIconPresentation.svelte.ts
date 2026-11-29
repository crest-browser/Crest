import { NativeView, type TabState, TabSurface } from "@crest/contracts";

import type { Session } from "./boot";
import { insideCrest } from "./environment";
import { bundledTabIcons, useTabIcon } from "./page-icon.svelte";

// #region Types

/** The tab and page supplying a tab icon. */
export interface TabIconInput {
    readonly session: Session;
    readonly tab: TabState;
    readonly pageId: string | null;
}

// #endregion

/** A tab's icon source, as in the Mac's TabStateFaviconView. */
export class TabIconPresentation {
    // #region Variables

    private readonly input: TabIconInput;
    private readonly image: ReturnType<typeof useTabIcon>;

    /** Whether the tab wears the app's icon for its guide. */
    public get isGuide(): boolean {
        const { tab } = this.input;
        return tab.surface === TabSurface.nativeView && tab.nativeView === NativeView.gettingStarted;
    }

    /** The bundled or engine image, with an offline development fallback. */
    public get current(): string | null {
        const { tab } = this.input;
        const bundled = bundledTabIcons.get(tab.id);
        if (bundled) return bundled;
        if (insideCrest || this.image.current) return this.image.current;
        return this.developmentIcon(tab.url);
    }

    // #endregion

    // #region Constructors

    /** Reads the icon from the tab and page the view presents. */
    public constructor(input: TabIconInput) {
        this.input = input;
        this.image = useTabIcon(() => ({
            session: input.session,
            tabId: input.tab.id,
            pageId: input.pageId,
            iconAddress: input.tab.faviconUrl,
        }));
    }

    // #endregion

    // #region Actions - Development

    private developmentIcon(address: string | null): string | null {
        const url = address && URL.parse(address);
        return url && url.protocol.startsWith("http") ? `${url.origin}/favicon.ico` : null;
    }

    // #endregion
}
