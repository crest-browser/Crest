<script lang="ts">
    import { untrack } from "svelte";

    import { motion } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
    import ProgressRing from "../../shell/DownloadsPanel/ProgressRing.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { UtilityPresentation } from "../UtilityPresentation.svelte";
    import { LibraryButtonModel } from "./LibraryButtonModel.svelte";
    import NotificationBadge from "./NotificationBadge.svelte";

    /**
     * The Library button, as the Mac's BrowserSidebarLibraryButton: it opens
     * the shown Space's Library in the sidebar or closes it, ringed while
     * downloads run and badged while they finished unseen. Wherever the
     * window's layout places it, it is this one control.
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
    {#if button.showsProgress}
        <span
            class="library-button-progress"
            style:--download-progress-ink={button.progressInk}
            transition:Presence.transition={{ pose: { opacity: 0 }, timing: motion.contentState }}
        >
            <ProgressRing value={button.progress} size={button.progressDiameter} />
        </span>
    {/if}
    <span class="library-button-symbol" {@attach (node) => button.attachBounce(node)}>
        <SymbolIcon name={button.symbol} size={16} strokeWidth={button.symbolStrokeWidth} />
    </span>
    {#if button.showsBadge}
        <NotificationBadge
            count={button.badgeCount}
            usesDangerTint={button.badgeUsesDangerTint}
            accent={button.badgeColor}
            tone={button.badgeTone}
            progress={null}
        />
    {/if}
</button>
