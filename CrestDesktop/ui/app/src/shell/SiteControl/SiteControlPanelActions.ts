import {
    ClearPageSiteData,
    ReloadPage,
    ShortcutCommand,
    type SiteBlockingReading,
    type SiteControlButton,
    type SiteControlDataAction,
    type SiteControlTarget,
    type StoreListingInstall,
    visitSiteControlButton,
} from "@crest/contracts";

import type { Session } from "../../Session";
import { WindowSettings } from "../../settings/WindowSettings";
import { WindowNotices } from "../../WindowNotices";
import { BlockedPopups, type PagePopupNotice } from "../BlockedPopups";
import { SiteDataAnswers } from "../SiteDataAnswers";
import { WindowCommands } from "../WindowCommands";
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
        const action = new AcceptedSiteAction(this.session.core, target);
        if (!action.isCurrent) return;
        if (await new SiteControlCommit(this.session).send(reading.switch.toggle)) {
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
        const cleared = await new SiteDataAnswers(core).deletion(requestId);
        const action = new AcceptedSiteAction(core, target);
        await action.request(ReloadPage({ pageId: target.pageId, bypassesCache: true }));
        WindowNotices.shared.post({
            message: (cleared ? category.clearedTitle : category.failedTitle) ?? category.title,
            symbol: cleared ? "checkmark.circle.fill" : "exclamationmark.triangle.fill",
        });
    }

    /** Saves the permission for this notice before the blocked-popup handler asks the engine to open it. */
    public allow(notice: PagePopupNotice): void {
        void BlockedPopups.shared.allow(this.session.core, notice);
    }

    /** Copies the page's link, as the QR code's Copy Link runs the Mac's Copy Link command. */
    public copyLink(): void {
        WindowCommands.of(this.session)?.run(ShortcutCommand.copyPageLink);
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
        requestAnimationFrame(() =>
            new AcceptedSiteAction(this.session.core, target).installListing(this.session, extensionId),
        );
    }

    // #endregion
}
