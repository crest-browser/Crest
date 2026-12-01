import {
    InspectorPanel,
    OpenInspector,
    ReloadPage,
    type SiteControlButtonVisitor,
    type SiteControlCommitButton,
    type SiteControlInspectButton,
    type SiteControlReloadButton,
    type SiteControlTarget,
} from "@crest/contracts";

import type { Session } from "../../Session";
import { AcceptedSiteAction } from "./AcceptedSiteAction";
import { SiteControlCommit } from "./SiteControlCommit";

/** The quick action selected from the core's Site Controls answer. */
export class SiteControlQuickAction implements SiteControlButtonVisitor<Promise<void>> {
    // #region Variables

    private readonly target: SiteControlTarget;
    private readonly accepted: AcceptedSiteAction;
    private readonly commit: SiteControlCommit;

    // #endregion

    // #region Constructors

    /** Keeps the clicked button bound to the document it described. */
    public constructor(session: Session, target: SiteControlTarget) {
        this.target = target;
        this.accepted = new AcceptedSiteAction(session.core, target);
        this.commit = new SiteControlCommit(session);
    }

    // #endregion

    // #region Actions - Quick actions

    /** Lets the core perform the entire action for the document whose panel was pressed. */
    public async siteControlCommitButton(button: SiteControlCommitButton): Promise<void> {
        if (this.accepted.isCurrent) await this.commit.send(button.control.action);
    }

    /** Reloads the document when the core accepted the click and it is still current. */
    public async siteControlReloadButton(button: SiteControlReloadButton): Promise<void> {
        if (await this.commit.send(button.control.action))
            await this.accepted.request(ReloadPage({ pageId: this.target.pageId, bypassesCache: false }));
    }

    /** Opens the inspector for the accepted document. */
    public async siteControlInspectButton(button: SiteControlInspectButton): Promise<void> {
        if (await this.commit.send(button.control.action))
            await this.accepted.request(OpenInspector({ pageId: this.target.pageId, panel: InspectorPanel.Elements }));
    }

    // #endregion
}
