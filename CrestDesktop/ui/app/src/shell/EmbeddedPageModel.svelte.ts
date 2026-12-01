import { untrack } from "svelte";

import { PagePhase } from "@crest/contracts";

import type { Session } from "../Session";
import { EmbeddedPageSurfaces } from "./EmbeddedPageSurfaces";
import { ShownPage } from "./ShownPage";

/** Reactive inputs supplied to an embedded page surface. */
export interface EmbeddedPageSource {
    readonly pageId: string | null;
    readonly passive: boolean;
}

/** A resolved embedded surface pairing a page id with its Chromium content id. */
export interface EmbeddedSurface {
    readonly page: string;
    readonly content: string;
}

/**
 * Resolves the embedded Chromium surface for a live page and transfers keyboard
 * focus to the embed when the page becomes shown or focused in a Split View.
 */
export class EmbeddedPageModel {
    // #region Variables

    private readonly session: Session;
    private readonly source: EmbeddedPageSource;

    /** The mounted `<embed>` element for the current page surface. */
    public element = $state<HTMLEmbedElement | undefined>(undefined);

    /** The resolved surface binding currently mounted for the page, if ready. */
    public embedded = $state.raw<EmbeddedSurface | null>(null);

    /** Whether the current page is in the core's live phase. */
    private readonly live = $derived.by(() => {
        const id = this.source.pageId;
        if (!id) return false;
        this.session.coreVersion;
        return this.session.core.state.pages.get(id)?.phase === PagePhase.live;
    });

    /** The currently visible surface matching `source.pageId`, or null. */
    public get currentSurface(): EmbeddedSurface | null {
        const surface = this.embedded;
        return surface && surface.page === this.source.pageId ? surface : null;
    }

    /** The page id currently shown and interactive, or null when passive or unloaded. */
    private readonly shownPageId = $derived.by(() => {
        const surface = this.currentSurface;
        return surface && !this.source.passive ? surface.page : null;
    });

    // #endregion

    // #region Constructors

    /** Resolves and manages the embedded surface for `source` within `session`. */
    public constructor(session: Session, source: EmbeddedPageSource) {
        this.session = session;
        this.source = source;

        const initial = untrack(() => {
            const id = this.source.pageId;
            const known = id && this.live ? EmbeddedPageSurfaces.shared.known(id) : undefined;
            return known && id ? { page: id, content: known } : null;
        });
        this.embedded = initial;

        $effect(() => this.resolveSurface());
        $effect(() => this.syncFocus());
    }

    // #endregion

    // #region Actions - Lifecycle

    private resolveSurface(): (() => void) | void {
        const id = this.source.pageId;
        const isLive = this.live;
        if (!id || !isLive) return;
        const cached = EmbeddedPageSurfaces.shared.known(id);
        if (cached && untrack(() => this.embedded?.page !== id)) {
            this.embedded = { page: id, content: cached };
        }
        let current = true;
        void EmbeddedPageSurfaces.shared.pageContentId(this.session, id).then((content) => {
            if (content && current && (this.embedded?.page !== id || this.embedded.content !== content))
                this.embedded = { page: id, content };
        });
        return () => {
            current = false;
        };
    }

    private syncFocus(): void {
        const embed = this.element;
        if (!this.shownPageId) return;
        untrack(() => {
            const active = document.activeElement;
            if (!active || active === document.body) {
                ShownPage.focus();
                return;
            }
            if (active instanceof HTMLEmbedElement && active !== embed) embed?.focus();
        });
    }

    // #endregion
}
