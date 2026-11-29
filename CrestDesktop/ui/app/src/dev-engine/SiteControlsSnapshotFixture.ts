import { type CertificateChain, PopupBlocked } from "@crest/contracts";
import type { RegisteredEngine } from "@crest/core-client";

import type { Session } from "../boot";
import { blockedPopups } from "../shell/blocked-popups";
import type { DevEngine } from "./DevEngine";

/** Supplies page readings and reports that a sandboxed frame cannot produce. */
export class SiteControlsSnapshotFixture {
    // #region Variables

    private readonly development: DevEngine;
    private registered: RegisteredEngine | null;
    private certifiedAddress: string | null;
    private readonly reloadCounts: Map<string, number>;

    // #endregion

    // #region Constructors

    /** Keeps the stand-in with the development engine for this session. */
    public constructor(development: DevEngine) {
        this.development = development;
        this.registered = null;
        this.certifiedAddress = null;
        this.reloadCounts = new Map();
    }

    // #endregion

    // #region Actions - Pages

    /** Takes the binding that reports the development engine's page events. */
    public bind(engine: RegisteredEngine): void {
        this.registered = engine;
    }

    /** Simulates a chain for one address before its document is opened. */
    public certify(address: string): void {
        this.certifiedAddress = address;
    }

    /** Supplies a presence-only chain to the panel. The harness has no native certificate viewer. */
    public certificates(pageId: string): CertificateChain {
        const page = this.development.pages.get(pageId);
        return { certificates: page && page.url === this.certifiedAddress ? [new Uint8Array([1])] : [] };
    }

    /** Reloads the document and reports the same navigation events as a normal frame load. */
    public reload(pageId: string): boolean {
        const page = this.development.pages.get(pageId);
        if (!page?.url || !this.registered) return false;
        this.reloadCounts.set(pageId, this.reloadCount(pageId) + 1);
        void this.development.load(page, page.url, this.registered);
        return true;
    }

    /** Reports that a frame's engine reached an address without the address palette. */
    public async navigate(pageId: string, address: string): Promise<void> {
        const page = this.development.pages.get(pageId);
        if (page && this.registered) await this.development.load(page, address, this.registered);
    }

    /** Counts the reload requests the engine received for this page. */
    public reloadCount(pageId: string): number {
        return this.reloadCounts.get(pageId) ?? 0;
    }

    /** Reports a site-indicator event through the window's blocked-pop-up presentation path. */
    public async blockPopup(session: Session, pageId: string): Promise<void> {
        const pageUrl = this.development.pages.get(pageId)?.url;
        if (!pageUrl) return;
        await blockedPopups.presented(session.core, PopupBlocked({ pageId, pageUrl }), (id) => {
            const page = session.core.state.pages.get(id);
            return page?.workspaceId === session.workspaceId
                ? { pageId: id, spaceId: page.spaceId, url: page.live.url }
                : null;
        });
    }

    // #endregion
}
