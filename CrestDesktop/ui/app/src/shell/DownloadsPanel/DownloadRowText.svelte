<script lang="ts">
    import type { DownloadRowModel } from "./DownloadRowModel.svelte";

    /**
     * A download's name over what it is doing, as the Mac's
     * BrowserDownloadRowLabel words it: its status inline or stacked as its
     * row's width allows, in the danger tint where it needs attention.
     */
    let { model }: { model: DownloadRowModel } = $props();
</script>

<span class="download-text">
    <span class="download-name">{model.download.filename}</span>
    <span class={model.detailsClass}>
        <span class={model.primaryTextClass}>{model.presentation.primaryText}</span>
        {#if model.isInline}<span class="download-dot" aria-hidden="true">·</span>{/if}
        {#if model.presentation.secondaryText}
            <span class={model.secondaryTextClass}>{model.presentation.secondaryText}</span>
        {/if}
    </span>
</span>
