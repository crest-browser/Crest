<script lang="ts">
    import "./library.css";

    /**
     * A timeline section's running head, as the Mac's BrowserUtilityRunningHead:
     * its name in Crest's display face and its date beside it in small caps,
     * in line with what it heads, with a day's room above it.
     */
    let {
        id,
        title,
        caption,
        tiles = false,
    }: {
        id?: string;
        title: string;
        caption: string;
        /** Whether it heads tiles, whose pictures it lines up with, rather than rows' icons. */
        tiles?: boolean;
    } = $props();
</script>

<h3 class={["library-running-head", tiles && "over-tiles"]} {id}>
    <span class="library-running-title">{title}</span>
    <span class="library-running-caption">{caption}</span>
</h3>
