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
     * while it arrives. A picture fades in as it is drawn, and its place shows
     * empty while the hand carries it.
     */
    let {
        presentation,
        downloads,
        style = DownloadThumbnailStyle.tile,
        carried = false,
        element = $bindable(),
    }: {
        presentation: DownloadRowPresentation;
        downloads: Downloads | null;
        style?: DownloadThumbnailStyle;
        /** Whether the picture travels with the pointer, so its place shows empty. */
        carried?: boolean;
        /** The picture where it lies, which the hand lifts. */
        element?: HTMLElement;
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
    bind:this={element}
    class={["download-thumbnail", style.name]}
    style:opacity={carried ? 0 : undefined}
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
