import { untrack } from "svelte";

import {
    type ExtensionAction,
    PageExtensions,
    type SiteConnectionReading,
    SiteControls,
    type SiteControlsContent,
} from "@crest/contracts";
import { CoreFailure, CoreRejection } from "@crest/core-client";

import type { Session } from "../../boot";
import { PreparedAnswer } from "../../core/PreparedAnswer";
import { SpecialKey } from "../../core/SpecialKey";
import { useCoreVersion } from "../../use-core";
import type { WaitingPermission } from "../prompts/WaitingPermission";
import { WindowPrompts } from "../prompts/WindowPrompts.svelte";
import { AcceptedSiteAction } from "./AcceptedSiteAction";
import { SiteCertificate, type SiteCertificateSource } from "./SiteCertificate.svelte";

// #region Types

/** The page and focus the address field currently presents. */
export interface SiteControlsPopoverSource extends SiteCertificateSource {
    readonly canOpen: boolean;
}

// #endregion

/**
 * Prepares Site Controls before showing it and keeps the address lock on the
 * same classifier. A permission request the page makes opens it on its own,
 * waiting under its header, as the Mac's `BrowserSiteControlButton` opens
 * its popover for one (lines 57-64, 71-78); opened that way it leaves the
 * keyboard where it was, so no key meant for the page reaches the request,
 * and it closes again once the request is answered unless the person opened
 * it (lines 58-60, 65-67).
 */
export class SiteControlsPopover {
    // #region Variables

    private readonly session: Session;
    private readonly source: SiteControlsPopoverSource;
    private readonly pageId: string | null;
    private generation: number;
    private opening: boolean;
    /** The waiting request Site Controls last opened for, or null. */
    private request: string | null;
    /** Whether the open Site Controls were opened for a request rather than by the person. */
    private openedForRequest: boolean;

    /** The shared native certificate handle. */
    public readonly certificate: SiteCertificate;

    /** The platform's page-action slot for the prepared first frame. */
    public preparedExtensions: readonly ExtensionAction[];

    /** The prepared first frame, only present while the popover is open. */
    public prepared: PreparedAnswer<SiteControls> | null;

    /** Whether the open panel takes the keyboard, as it does when the person opened it. */
    public get takesFocus(): boolean {
        return !this.openedForRequest;
    }

    /** The permission request waiting on the address field's page, which the panel shows under its header. */
    public get waiting(): WaitingPermission | null {
        const pageId = this.pageId;
        return pageId ? (WindowPrompts.of(this.session)?.permissionOn(pageId) ?? null) : null;
    }

    /** Uses the published reading for the platform's current certificate fact. */
    public get reading(): SiteConnectionReading | null {
        const document = this.source.page?.siteControlDocument;
        if (!document) return null;
        return this.certificate.hasCertificate ? document.withCertificate : document.withoutCertificate;
    }

    // #endregion

    // #region Constructors

    /** Follows the address field's current page. */
    public constructor(session: Session, source: SiteControlsPopoverSource) {
        this.session = session;
        this.source = source;
        this.generation = 0;
        this.opening = false;
        this.request = null;
        this.openedForRequest = false;
        this.pageId = $derived(this.source.page?.id ?? null);
        this.preparedExtensions = [];
        this.prepared = $state.raw(null);
        this.certificate = new SiteCertificate(session, source);
        $effect(() => {
            void this.pageId;
            void this.source.canOpen;
            untrack(() => this.close());
        });
        $effect(() => {
            const request = this.waiting?.promptId ?? null;
            const canOpen = this.source.canOpen;
            untrack(() => this.follow(request, canOpen));
        });
    }

    // #endregion

    // #region Actions - Presenting

    /** Opens only after one coherent core answer for the current document has arrived. */
    public toggle(): void {
        if (this.prepared || this.opening) {
            this.dismiss();
            return;
        }
        if (!this.source.canOpen) return;
        void this.prepare(++this.generation);
    }

    /**
     * Follows the request waiting on the page, `request`: a new one opens Site
     * Controls where they can open, and one answered closes what it opened.
     */
    private follow(request: string | null, canOpen: boolean): void {
        if (!request) {
            if (this.openedForRequest) this.close();
            this.request = null;
            return;
        }
        if (!canOpen || request === this.request) return;
        this.request = request;
        if (this.prepared || this.opening) return;
        this.openedForRequest = true;
        void this.prepare(++this.generation);
    }

    /** Puts Site Controls away and makes the core's dismissal move for the request still waiting here. */
    public dismiss(): void {
        const waiting = this.waiting;
        if (this.source.canOpen && waiting && this.session.core.state.prompts.has(waiting.promptId)) waiting.dismiss();
        this.close();
    }

    /** Escape puts Site Controls away where a menu is not taking the keyboard. */
    public keyDown(event: KeyboardEvent, menuOpen: boolean): void {
        if (SpecialKey.escape.matches(event) && !menuOpen) this.dismiss();
    }

    /** Outside presses put the panel away. A press moving the page or window leaves its request alone. */
    public clickAway(event: PointerEvent, menuOpen: boolean): void {
        const target = event.target;
        if (menuOpen || !(target instanceof Element) || target.closest(".site-control-panel, .site-control-trigger"))
            return;
        if (
            target.closest(
                ".tab-row:not(.selected), .pinned-tile:not(.selected), .row-close, [data-space], .page-column:not(.focused), .window-control.close",
            )
        ) {
            this.close();
            return;
        }
        this.dismiss();
    }

    /** Discards the pending or displayed answer. */
    public close(): void {
        this.generation++;
        this.opening = false;
        this.openedForRequest = false;
        this.prepared = null;
        this.preparedExtensions = [];
    }

    /** The query the open surface keeps current while it is mounted. */
    public question(): SiteControls | null {
        return this.pageId
            ? SiteControls({
                  windowId: this.session.windowId,
                  pageId: this.pageId,
                  hasCertificate: this.certificate.hasCertificate,
              })
            : null;
    }

    /** Confirms a held answer is still for a page this window shows. */
    public canShow(content: SiteControlsContent): boolean {
        void useCoreVersion(this.session);
        return (
            this.source.canOpen &&
            content.target.pageId === this.pageId &&
            new AcceptedSiteAction(this.session.core, content.target).isCurrent
        );
    }

    /** Retries an invalidated preparation while the same open is still pending. */
    private async prepare(generation: number): Promise<void> {
        this.opening = true;
        try {
            while (this.generation === generation) {
                const question = this.question();
                if (!question) return;
                const prepared = await PreparedAnswer.ask(this.session.core, question);
                if (this.generation !== generation) return;
                if (prepared.isStale || question.hasCertificate !== this.certificate.hasCertificate) continue;
                if (!this.canShow(prepared.answer)) return;
                const version = this.session.core.state.version;
                const extensions = await this.extensionActions(prepared.answer);
                if (this.generation !== generation) return;
                if (
                    this.session.core.state.version !== version ||
                    question.hasCertificate !== this.certificate.hasCertificate
                )
                    continue;
                if (this.canShow(prepared.answer)) {
                    this.preparedExtensions = extensions;
                    this.prepared = prepared;
                }
                return;
            }
        } catch (error) {
            if (!(error instanceof CoreRejection)) throw error;
        } finally {
            if (this.generation === generation) this.opening = false;
        }
    }

    /** Prepares the platform's page-action slot where the answer offers it. */
    private async extensionActions(content: SiteControlsContent): Promise<readonly ExtensionAction[]> {
        if (!this.session.shell || !content.showsExtensions) return [];
        try {
            const answer = await this.session.core.request(PageExtensions({ pageId: content.target.pageId }));
            return answer.actions;
        } catch (error) {
            if (!(error instanceof CoreFailure)) throw error;
            return [];
        }
    }

    // #endregion
}
