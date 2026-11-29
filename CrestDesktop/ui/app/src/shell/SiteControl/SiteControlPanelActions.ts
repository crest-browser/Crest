import {
    ClearPageSiteData,
    ReloadPage,
    type SiteBlockingReading,
    type SiteControlButton,
    type SiteControlDataAction,
    type SiteControlTarget,
    type StoreListingInstall,
    visitSiteControlButton,
} from "@crest/contracts";

import type { Session } from "../../boot";
import { extensions } from "../../extensions";
import { notices } from "../../notices";
import { WindowSettings } from "../../settings/WindowSettings";
import { blockedPopups, type PagePopupNotice } from "../blocked-popups";
import { deletion } from "../site-control.svelte";
import { AcceptedSiteAction } from "./AcceptedSiteAction";
import { SiteControlCommit } from "./SiteControlCommit";
import { SiteControlQuickAction } from "./SiteControlQuickAction";
import type { SiteControlsPopover } from "./SiteControlsPopover.svelte";

/** Performs the panel's typed controls while keeping native effects on their accepted document. */
export class SiteControlPanelActions {
    // #region Variables

    private readonly session: Session;
    private readonly popover: SiteControlsPopover;

    // #endregion

    // #region Constructors

    /** Takes the owning window and its panel presentation. */
    public constructor(session: Session, popover: SiteControlsPopover) {
        this.session = session;
        this.popover = popover;
    }

    // #endregion

    // #region Actions - Controls

    /** Runs a tile's core-selected action once the panel closes. */
    public press(button: SiteControlButton, target: SiteControlTarget): void {
        this.popover.close();
        void visitSiteControlButton(button, new SiteControlQuickAction(this.session, target));
    }

    /** Changes the ledger, then reloads the exact document the switch was drawn for. */
    public async block(reading: SiteBlockingReading, target: SiteControlTarget): Promise<void> {
        if (await new SiteControlCommit(this.session).send(reading.switch.toggle)) {
            const action = new AcceptedSiteAction(this.session.core, target);
            await action.request(ReloadPage({ pageId: target.pageId, bypassesCache: false }));
        }
    }

    /** Clears the captured site's data and reports the result of the erasure. */
    public async clear(row: SiteControlDataAction): Promise<void> {
        this.popover.close();
        const { core } = this.session;
        const { target, category } = row.request;
        const requestId = crypto.randomUUID();
        if (!(await core.sendQuietly(ClearPageSiteData({ target, category, requestId })))) return;
        const cleared = await deletion(core, requestId);
        const action = new AcceptedSiteAction(core, target);
        await action.request(ReloadPage({ pageId: target.pageId, bypassesCache: true }));
        notices.post({
            message: (cleared ? category.clearedTitle : category.failedTitle) ?? category.title,
            symbol: cleared ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
        });
    }

    /** Saves the permission for this notice before the blocked-popup handler asks the engine to open it. */
    public allow(notice: PagePopupNotice): void {
        void blockedPopups.allow(this.session.core, notice);
    }

    /** Opens the normal native certificate viewer. */
    public review(): void {
        this.popover.close();
        this.popover.certificate.review();
    }

    // #endregion

    // #region Actions - Extensions

    /** Runs an engine-owned extension tile after closing the panel. */
    public runExtension(run: () => void): void {
        this.popover.close();
        requestAnimationFrame(run);
    }

    /** Opens the window's existing Extensions settings. */
    public manage(): void {
        this.popover.close();
        WindowSettings.of(this.session)?.openExtensions();
    }

    /** Starts the existing store listing flow from the captured offer. */
    public install(offer: StoreListingInstall): void {
        this.popover.close();
        const { target, extensionId } = offer;
        requestAnimationFrame(() => {
            if (new AcceptedSiteAction(this.session.core, target).isCurrent)
                void extensions.install(this.session, extensionId, target.spaceId, [], target.pageId);
        });
    }

    // #endregion
}
