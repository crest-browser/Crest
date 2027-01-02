<script lang="ts">
    import { SiteControlTrigger } from "../../SiteControl";
    import type { LayoutButtonProps } from "../LayoutButtonProps";
    import CommandPieceButton from "./CommandPieceButton.svelte";
    import SiteControlsAnchor from "./SiteControlsAnchor.svelte";

    /** A Site Controls trigger, or the command that opens one of its pages from its own button. */
    let { pieces, command }: LayoutButtonProps = $props();
    const site = $derived(pieces.address.addressSite);
</script>

<div class="site-controls-piece">
    {#if command.button?.view.asksForSite}
        <SiteControlTrigger
            open={site?.open ?? false}
            notice={site?.notice ?? null}
            waiting={site?.waiting ?? false}
            controls={pieces.address.popover}
            disabled={!site}
        />
    {:else}
        <CommandPieceButton {pieces} {command} dialogOpen={pieces.address.popover.showsFrom(command)} />
    {/if}
    <SiteControlsAnchor {pieces} {command} />
</div>
