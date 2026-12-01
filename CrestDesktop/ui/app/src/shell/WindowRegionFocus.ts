import { tick } from "svelte";

import { ShownPage } from "./ShownPage";

/** The Windows F6 cycle through the sidebar, location control and document. */
export class WindowRegionFocus {
    // #region Static Variables

    private static readonly sidebar = ".sidebar:not(.practice-sidebar)";
    private static readonly address = ".address-summary";
    private static readonly mainAddress =
        ".sidebar .address-summary, .space-content-page.live .page-column.focused .address-summary";

    // #endregion

    // #region Actions - Navigation

    /** Moves between the window's live regions without activating a tab or opening the palette. */
    public static async move(backwards: boolean): Promise<void> {
        if (document.querySelector('[aria-modal="true"]:not([inert]), .context-menu')) return;
        const active = document.activeElement;
        const inAddress = active?.matches(WindowRegionFocus.address);
        const inSidebar = active?.closest(WindowRegionFocus.sidebar);
        if (backwards ? inAddress : !inAddress && !inSidebar) {
            await WindowRegionFocus.focusSidebar();
            return;
        }
        if (backwards ? !inSidebar : inSidebar && !inAddress) {
            if (document.querySelector(".sidebar-slot.collapsed .address-summary")) await WindowRegionFocus.reveal();
            const addresses = [...document.querySelectorAll<HTMLElement>(WindowRegionFocus.mainAddress)];
            const address = addresses.find(
                (button) => !button.closest("[inert]") && button.getClientRects().length > 0,
            );
            if (address) {
                address.focus({ preventScroll: true });
                return;
            }
        }
        ShownPage.focus();
    }

    private static async focusSidebar(): Promise<void> {
        await WindowRegionFocus.reveal();
        const sidebar = document.querySelector<HTMLElement>(WindowRegionFocus.sidebar);
        const page = sidebar?.querySelector(".space-page:not([inert])");
        const row =
            page?.querySelector<HTMLElement>('.utility-search-input, [data-roving-item][aria-current="page"]') ??
            page?.querySelector<HTMLElement>('[data-roving-item][tabindex="0"]') ??
            page?.querySelector<HTMLElement>(".new-tab-row");
        (row ?? sidebar)?.focus({ preventScroll: true });
        row?.scrollIntoView({ block: "nearest" });
    }

    private static async reveal(): Promise<void> {
        document.querySelector<HTMLElement>(".sidebar-edge:not(.inset)")?.click();
        await tick();
    }

    // #endregion
}
