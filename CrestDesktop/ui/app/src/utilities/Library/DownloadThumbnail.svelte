<script lang="ts">
    import type { DownloadRowPresentation } from "@crest/contracts";
    import { motion } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import type { Downloads } from "../../Downloads.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { DownloadThumbnailModel } from "./DownloadThumbnailModel.svelte";
    import { DownloadThumbnailStyle } from "./DownloadThumbnailStyle";
    import "./library.css";

    /**
     * A download as its row, tile or the Library button's corner pictures it,
     * as the Mac's BrowserDownloadThumbnail: the finished file's picture whole
     * and in its own proportions within its room, never cut or stretched, a
     * text file's laid at the top of a letter page, or its icon, or its kind
     * while it arrives. A picture fades in as it is drawn.
     */
    let {
        presentation,
        downloads,
        style = DownloadThumbnailStyle.tile,
    }: {
        presentation: DownloadRowPresentation;
        downloads: Downloads | null;
        style?: DownloadThumbnailStyle;
    } = $props();

    const model = new DownloadThumbnailModel({
        get presentation() {
            return presentation;
        },
        get style() {
            return style;
        },
        get downloads() {
            return downloads;
        },
    });
</script>

<span
    class={["download-thumbnail", style.name]}
    style:--thumbnail-frame={style.frame === null ? undefined : `${style.frame}px`}
    style:--thumbnail-icon="{style.iconSize}px"
>
    {#if model.picture?.showsContents}
        <span
            class={["download-thumbnail-file", model.isPage && "page"]}
            in:Presence.transition={{ pose: { opacity: 0 }, timing: motion.contentState }}
        >
            <img src={model.picture.url} alt="" draggable="false" />
        </span>
    {:else if model.picture}
        <img
            class="download-thumbnail-icon"
            src={model.picture.url}
            alt=""
            draggable="false"
            in:Presence.transition={{ pose: { opacity: 0 }, timing: motion.contentState }}
        />
    {:else}
        <span class="download-thumbnail-glyph" aria-hidden="true">
            <SymbolIcon name={model.glyph} size={style.glyphSize} />
        </span>
    {/if}
</span>
