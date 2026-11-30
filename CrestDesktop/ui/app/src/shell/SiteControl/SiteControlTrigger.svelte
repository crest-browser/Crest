<script lang="ts">
    import { type BlockedPopupNotice, SiteControlLabel } from "@crest/contracts";

    import SymbolIcon from "../../SymbolIcon.svelte";

    /**
     * The Site Controls trigger at the address field's trailing end, as the
     * Mac's BrowserSiteControlTrigger: in the warning tone, with a dot, while a
     * permission request waits under it or the page has a blocked pop-up to
     * tell of, and named for the request while one waits (lines 11-13, 56-62).
     */
    let {
        open,
        notice,
        waiting,
        onToggle,
    }: {
        open: boolean;
        notice: BlockedPopupNotice | null;
        waiting: boolean;
        onToggle: () => void;
    } = $props();

    const label = $derived(
        waiting ? SiteControlLabel.permissionWaiting.text : (notice?.triggerTitle ?? SiteControlLabel.controls.text),
    );
    const waits = $derived(waiting || notice !== null);
</script>

<button
    type="button"
    class={["site-control-trigger", open && "open", waits && "warning"]}
    aria-label={label}
    title={label}
    aria-expanded={open}
    aria-haspopup="dialog"
    onclick={onToggle}
>
    <SymbolIcon name="slider.horizontal.3" size={12} />
    {#if waits}<span class="site-control-dot" aria-hidden="true"></span>{/if}
</button>
