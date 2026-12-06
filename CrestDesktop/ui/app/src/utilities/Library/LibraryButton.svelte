<script lang="ts">
    import { untrack } from "svelte";

    import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import { LibraryButtonModel } from "./LibraryButtonModel.svelte";
    import NotificationBadge from "./NotificationBadge.svelte";

    /**
     * The Library button, as the Mac's BrowserSidebarLibraryButton: it opens
     * the shown Space's Library in the sidebar or closes it, badged with the
     * new downloads and ringed with the progress of those running. Wherever
     * the window's layout places it, it is this one control.
     */
    let {
        presentation,
        menus,
    }: {
        /** The window's Library, which the button opens and closes, and the badge it wears. */
        presentation: UtilityPresentation;
        /** The window's menus, which the button's own opens on. */
        menus: CoreMenuPresenter;
    } = $props();

    const button = new LibraryButtonModel(
        untrack(() => presentation),
        untrack(() => menus),
    );
</script>

<button
    type="button"
    {@attach (element) => button.attachTrigger(element)}
    class={["chrome-button library-button", button.isOpen && "open"]}
    aria-label={button.label}
    {...{ "aria-description": button.ariaDescription }}
    aria-expanded={button.isOpen}
    title={button.label}
    data-testid="library-button"
    style:transform={button.transformStyle}
    onclick={() => button.toggle()}
    onpointerdown={(event) => button.handlePointerDown(event)}
    onkeydown={(event) => button.handleKeyDown(event)}
    onkeyup={(event) => button.handleKeyUp(event)}
    onblur={() => button.handleBlur()}
    oncontextmenu={(event) => button.handleContextMenu(event)}
>
    <span class="library-button-symbol" {@attach (node) => button.attachBounce(node)}>
        <SymbolIcon name={button.symbol} size={16} strokeWidth={button.symbolStrokeWidth} />
    </span>
    {#if button.showsBadge}
        {@const appearance = button.badgeAppearance}
        <NotificationBadge
            count={button.badgeCount}
            background={appearance.background}
            foreground={appearance.foreground}
            progress={button.badgeProgress}
            transferring={button.badgeTransferring}
        />
    {/if}
</button>
