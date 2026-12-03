<script lang="ts">
    import { brand } from "@crest/design";

    import SymbolIcon from "../../SymbolIcon.svelte";

    /**
     * The screen with an arrow pointing up into it that Google Meet draws for
     * Share screen, in ink on Crest's butter, as the Mac's
     * `BrowserTabShareEmblem`: the row control and the tab's menu wear the same
     * emblem, so the action reads the same wherever it is offered.
     */
    const butter = `rgb(${brand.butter.join(" ")})`;
    const ink = `rgb(${brand.ink.join(" ")})`;
</script>

<span class="tab-share-emblem" style:background={butter} style:color={ink} aria-hidden="true">
    <SymbolIcon name="arrow.up.square" size={10} />
</span>

<style>
    .tab-share-emblem.tab-share-emblem {
        display: grid;
        place-items: center;
        width: 16px;
        height: 16px;
        border-radius: 50%;
    }
</style>
