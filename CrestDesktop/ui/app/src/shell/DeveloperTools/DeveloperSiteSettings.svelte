<script lang="ts">
    import { untrack } from "svelte";

    import { DesignLayout, SiteControlLabel } from "@crest/contracts";
    import { glyphs } from "@crest/design";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import Popover from "../pickers/Popover.svelte";
    import Permissions from "../SiteControl/Permissions.svelte";
    import { DeveloperPageModel } from "./DeveloperPageModel.svelte";
    import { DeveloperSiteSettingsModel } from "./DeveloperSiteSettingsModel.svelte";

    let { tools, anchor }: { tools: DeveloperPageModel; anchor: HTMLButtonElement } = $props();
    const model = new DeveloperSiteSettingsModel(untrack(() => tools));
</script>

<Popover
    anchor={anchor.getBoundingClientRect()}
    ignore={anchor}
    edge="bottom"
    label={DeveloperPageModel.siteSettingsLabel}
    onClose={() => model.dismiss()}
>
    <div class="developer-site-settings" style:width="{DesignLayout.siteControlsWidth.points}px">
        <div class="setting-line">
            <SymbolIcon name="hammer.fill" role={glyphs.row} />
            <span><strong>Developer Mode</strong><small>{model.mode}</small></span>
        </div>
        {#if model.content}
            {@const connection = model.content.connection}
            <div class="connection">
                {#if connection.originName}
                    <small>{connection.originName}</small>
                {/if}
                {#if connection.reviewTitle}
                    <button class="setting-line" type="button" onclick={() => model.certificate.review()}>
                        <SymbolIcon name={connection.symbol} role={glyphs.row} />
                        <span>{connection.reviewTitle}</span>
                    </button>
                {:else}
                    <div class="setting-line">
                        <SymbolIcon name={connection.symbol} role={glyphs.row} />
                        <span>{connection.title}</span>
                    </div>
                {/if}
                {#if connection.detail}
                    <small>{connection.detail}</small>
                {/if}
            </div>
            {#if model.content.permissions.length}
                <details bind:open={tools.permissionsExpanded}>
                    <summary>{SiteControlLabel.permissions.text}</summary>
                    <Permissions panel={model} rows={model.content.permissions} />
                </details>
            {/if}
        {/if}
    </div>
</Popover>

<style>
    .developer-site-settings {
        display: grid;
        gap: var(--crest-space-medium);
        padding: var(--crest-space-medium);
        font: var(--crest-type-metadata);
    }

    .setting-line {
        display: flex;
        align-items: center;
        gap: var(--crest-space-small);
    }

    .connection {
        display: grid;
        gap: var(--crest-space-small);
        padding-block: var(--crest-space-small);
        border-block: 1px solid var(--crest-divider);
    }

    small {
        display: block;
        color: var(--crest-secondary-ink);
    }

    summary {
        cursor: pointer;
        margin-block-end: var(--crest-space-small);
    }
</style>
