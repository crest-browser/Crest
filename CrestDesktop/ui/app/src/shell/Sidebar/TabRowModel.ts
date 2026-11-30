import { MenuLabel, PagePhase, SidebarChromeLabel } from "@crest/contracts";

import { SpecialKey } from "../../core/SpecialKey";
import type { Session } from "../../Session";
import { coreState } from "../../use-core";
import { SidebarLayout } from "../SidebarLayout";

/** Reactive state and handlers supplied to a sidebar tab row. */
export interface TabRowSource {
    readonly pageId: string | null;
    readonly resident: boolean;
    readonly renaming: boolean;
    select(event: MouseEvent | KeyboardEvent): void;
    close(): void;
    middleClick(): void;
}

/**
 * Presentation helpers and keyboard/mouse dispatch for one sidebar tab row.
 * Holds no reactive state or effects so 500-tab lists stay allocation-light.
 */
export class TabRowModel {
    // #region Variables

    private readonly session: Session;
    private readonly source: TabRowSource;

    /** Whether the tab's page is resident or live in the engine. */
    public get loaded(): boolean {
        if (this.source.resident) return true;
        const id = this.source.pageId;
        return id !== null && coreState(this.session).pages.get(id)?.phase === PagePhase.live;
    }

    /** The scaled icon size in CSS pixels for this row. */
    public get iconSize(): number {
        return SidebarLayout.rowIconSize * this.session.appearance.current.tabContentScale;
    }

    /** The rename field placeholder and accessible label. */
    public get renamePlaceholder(): string {
        return SidebarChromeLabel.tabName.text;
    }

    /** The close button's tooltip and accessible label. */
    public get closeLabel(): string {
        return MenuLabel.closeTab.text;
    }

    // #endregion

    // #region Constructors

    /** Creates the lightweight presentation helper for a tab row in `session`. */
    public constructor(session: Session, source: TabRowSource) {
        this.session = session;
        this.source = source;
    }

    // #endregion

    // #region Actions - Interaction

    /** Activates the tab on Return or Space when the row itself holds focus. */
    public keyDown(event: KeyboardEvent): void {
        if (this.source.renaming || event.target !== event.currentTarget) return;
        if (!SpecialKey.returnKey.matches(event) && !SpecialKey.space.matches(event)) return;
        event.preventDefault();
        this.source.select(event);
    }

    /** Triggers middle-click handling when the auxiliary middle button is clicked. */
    public auxClick(event: MouseEvent): void {
        if (event.button === 1) this.source.middleClick();
    }

    /** Closes the tab without propagating the click to the row itself. */
    public closeClick(event: MouseEvent): void {
        event.stopPropagation();
        this.source.close();
    }

    // #endregion
}
