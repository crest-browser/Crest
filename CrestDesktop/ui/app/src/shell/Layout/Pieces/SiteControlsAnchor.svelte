<script lang="ts">
    import { SiteControlPanel } from "../../SiteControl";
    import type { LayoutButtonProps } from "../LayoutButtonProps";

    /** The window's one panel, drawn by the layout button that opened it. */
    let { pieces, command }: LayoutButtonProps = $props();
    const model = $derived(pieces.address);
</script>

{#if model.popover.showsFrom(command) && model.siteControlPage}
    <SiteControlPanel
        session={pieces.session}
        menus={pieces.menus}
        space={pieces.space}
        tab={pieces.shownTab}
        popover={model.popover}
        page={model.siteControlPage}
        reader={model.reader}
        notice={model.popupNotice}
        pageKeysActHere={pieces.keysActHere}
    />
{/if}
