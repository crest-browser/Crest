<script lang="ts">
    import type { DownloadRowPresentation } from "@crest/contracts";
    import { motion } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import type { Downloads } from "../../Downloads.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { DownloadThumbnailModel } from "./DownloadThumbnailModel.svelte";
    import "./library.css";

    /**
     * A download on its Library tile's card, as the Mac's
     * BrowserDownloadThumbnail in its tile style: the finished file's picture
     * fitted whole inside the card, never cut or stretched, or its icon, or
     * its kind while it arrives. A picture fades in as it is drawn.
     */
    let { presentation, downloads }: { presentation: DownloadRowPresentation; downloads: Downloads | null } = $props();

    const model = new DownloadThumbnailModel({
        get presentation() {
            return presentation;
        },
        get downloads() {
            return downloads;
        },
    });
</script>

{#if model.picture}
    <img
        class={["library-thumbnail", model.picture.showsContents ? "contents" : "icon"]}
        src={model.picture.url}
        alt=""
        draggable="false"
        in:Presence.transition={{ pose: { opacity: 0 }, timing: motion.contentState }}
    />
{:else}
    <span class="library-thumbnail-glyph" aria-hidden="true">
        <SymbolIcon name={model.glyph} size={22} />
    </span>
{/if}
