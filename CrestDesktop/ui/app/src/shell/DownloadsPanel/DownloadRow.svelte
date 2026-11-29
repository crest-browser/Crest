<script lang="ts">
    import type { DownloadRowPresentation } from "@crest/contracts";

    import type { Downloads } from "../../Downloads.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { DownloadRowController } from "./DownloadRowController.svelte";
    import ProgressRing from "./ProgressRing.svelte";

    /**
     * One download as the sidebar's Downloads list shows it, matching the Mac's
     * BrowserUtilityDownloadRow: renders the core's DownloadRowPresentation.
     */
    let { presentation, downloads }: { presentation: DownloadRowPresentation; downloads: Downloads } = $props();

    const controller = new DownloadRowController(
        () => presentation,
        () => downloads,
    );
</script>

{#snippet rowButton(
    symbol: string,
    title: string,
    onClick: (event: MouseEvent & { currentTarget: HTMLButtonElement }) => void,
    destructive: boolean,
)}
    <button
        class={["chrome-button download-action", destructive && "destructive"]}
        aria-label={title}
        {title}
        onclick={onClick}
    >
        <SymbolIcon name={symbol} size={14} />
    </button>
{/snippet}

{#snippet downloadIcon()}
    {#if controller.presentation.phaseSymbol}
        <span class="download-icon" style:color={controller.phaseToneColor}>
            <SymbolIcon name={controller.presentation.phaseSymbol} size={18} />
        </span>
    {/if}
    {#if controller.showsProgressRing}
        <span class="download-icon">
            <ProgressRing value={controller.download.progress} size={26} />
            <SymbolIcon name={controller.presentation.fileKind.symbol} size={11} class="download-ring-kind" />
        </span>
    {/if}
    {#if controller.showsFileIcon}
        <span class="download-icon">
            <SymbolIcon name={controller.presentation.fileKind.symbol} size={18} />
        </span>
    {/if}
{/snippet}

<!-- svelte-ignore a11y_no_static_element_interactions -->
<div
    class={["download-row", controller.needsAttention && "attention"]}
    {@attach (element) => controller.observeWidth(element)}
    oncontextmenu={(event) => controller.openContextMenu(event)}
>
    <button
        class="download-label"
        disabled={!controller.canOpenPrimary}
        title={controller.primaryLabelTitle}
        aria-label={controller.primaryAriaLabel}
        {...{ "aria-description": controller.presentation.accessibilitySummary }}
        onclick={() => controller.openPrimary()}
    >
        {@render downloadIcon()}
        <span class="download-text">
            <span class="download-name">{controller.download.filename}</span>
            <span class={controller.detailsClass}>
                <span class={controller.primaryTextClass}>{controller.presentation.primaryText}</span>
                {#if controller.isInline}<span class="download-dot" aria-hidden="true">·</span>{/if}
                {#if controller.presentation.secondaryText}
                    <span class={controller.secondaryTextClass}>{controller.presentation.secondaryText}</span>
                {/if}
            </span>
        </span>
    </button>
    {#if controller.presentation.secondaryAction}
        {@render rowButton(
            controller.presentation.secondaryAction.symbol,
            controller.presentation.secondaryAction.title,
            () => controller.runSecondaryAction(),
            controller.presentation.secondaryAction.isDestructive,
        )}
    {/if}
    {#if controller.showsFinishedMenuButton}
        {@render rowButton(
            controller.presentation.primaryAction.symbol,
            controller.presentation.primaryAction.title,
            (event) => controller.openFinishedMenu(event),
            false,
        )}
    {/if}
    {#if controller.showsPrimaryActionButton}
        {@render rowButton(
            controller.presentation.primaryAction.symbol,
            controller.presentation.primaryAction.title,
            () => controller.runPrimaryAction(),
            controller.presentation.primaryAction.isDestructive,
        )}
    {/if}
</div>
