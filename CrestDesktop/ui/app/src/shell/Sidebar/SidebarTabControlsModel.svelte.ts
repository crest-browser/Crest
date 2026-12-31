import { getAbortSignal, untrack } from "svelte";
import { SvelteMap } from "svelte/reactivity";

import { SidebarTabAction, SidebarTabActionChoice, type SidebarTabControl, SidebarTabControls } from "@crest/contracts";

import { residentNativeTabs } from "../../native-tabs";
import type { Session } from "../../Session";
import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
import type { SidebarSource } from "./SidebarModel.svelte";

/** The core's dismissal controls for the visible sidebar, as in BrowserSidebarTabTrailingControl. */
export class SidebarTabControlsModel {
    // #region Static Variables

    /** A second click on Unload must never delete the saved tab. */
    private static readonly deleteHold = 600;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly source: SidebarSource;
    private readonly menus: CoreMenuPresenter;
    private readonly deleteTimers = new SvelteMap<string, ReturnType<typeof setTimeout>>();
    private answer = $state.raw<{ spaceId: string; controls: ReadonlyMap<string, SidebarTabControl> } | null>(null);

    private readonly spaceId = $derived.by(() => this.source.space.id);

    // #endregion

    // #region Constructors

    public constructor(session: Session, source: SidebarSource, menus: CoreMenuPresenter) {
        this.session = session;
        this.source = source;
        this.menus = menus;

        $effect(() => {
            this.session.sidebarVersion();
            void this.source.pagesByTab;
            const { workspaceId, windowId } = this.session;
            const question = SidebarTabControls({
                workspaceId,
                windowId,
                spaceId: this.spaceId,
                residentNativeTabIds: [...residentNativeTabs],
            });
            const signal = getAbortSignal();
            untrack(() => void this.refresh(question, signal));
        });
        $effect(() => () => {
            for (const timer of this.deleteTimers.values()) clearTimeout(timer);
        });
    }

    // #endregion

    // #region Actions - Presenting

    /** The button now shown for this tab, after any hold following an unload. */
    public button(tabId: string): SidebarTabAction | null {
        const action = this.control(tabId)?.button ?? null;
        return action === SidebarTabAction.delete && this.holdsDelete(tabId) ? null : action;
    }

    /** Whether the row is still guarding the completed unload against a double-click. */
    public holdsDelete(tabId: string): boolean {
        return this.deleteTimers.has(tabId);
    }

    /** Runs the action the person saw on the button. */
    public press(tabId: string, action: SidebarTabAction): void {
        if (this.button(tabId) !== action) return;
        if (action === SidebarTabAction.unload) this.holdDelete(tabId);
        this.choose(tabId, action, false);
    }

    /** Dismisses as the Mac's middle click does, with no delete gesture. */
    public middleClick(tabId: string): void {
        const action = this.control(tabId)?.middleClick;
        if (action) this.choose(tabId, action, true);
    }

    private control(tabId: string): SidebarTabControl | undefined {
        return this.answer?.spaceId === this.source.space.id ? this.answer.controls.get(tabId) : undefined;
    }

    private choose(tabId: string, action: SidebarTabAction, middleClick: boolean): void {
        this.menus.choose(
            SidebarTabActionChoice({
                workspaceId: this.session.workspaceId,
                spaceId: this.source.space.id,
                tabId,
                action,
                middleClick,
                isNativeResident: residentNativeTabs.has(tabId),
            }),
        );
    }

    private holdDelete(tabId: string): void {
        clearTimeout(this.deleteTimers.get(tabId));
        this.deleteTimers.set(
            tabId,
            setTimeout(() => this.deleteTimers.delete(tabId), SidebarTabControlsModel.deleteHold),
        );
    }

    private async refresh(question: SidebarTabControls, signal: AbortSignal): Promise<void> {
        const controls = await this.session.core.query(question).catch(() => null);
        if (controls && !signal.aborted)
            this.answer = {
                spaceId: question.spaceId,
                controls: new Map(controls.map((control) => [control.tabId, control])),
            };
    }

    // #endregion
}
