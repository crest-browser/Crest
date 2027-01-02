<script lang="ts">
    import { IncludeAllImportExtensions, IncludeAllImportPasswords, SetupLabel } from "@crest/contracts";

    import { Toggle } from "../../settings/controls";
    import { SpaceIdentityIcon } from "../../spaces/SpaceIdentity";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { type ImportRows, SetupImportModel } from "../SetupImportModel.svelte";

    /** The Space review under Bring Tabs, as the Mac's BrowserSetupSourcePage presents it. */
    let { model, details }: { model: ImportRows; details?: SetupImportModel } = $props();
    const list = $derived(model.list);
</script>

{#if model.title && list}
    <div class="setup-page-content">
        <h2 class="setup-page-heading">{model.title}</h2>
        <section class="settings-group">
            <div class="settings-card setup-list">
                {#each list.rows as space (space.id)}
                    <button
                        type="button"
                        class="setup-row setup-space-row"
                        aria-pressed={model.isShowing(space)}
                        onclick={() => void model.show(space)}
                    >
                        <SpaceIdentityIcon
                            symbol={space.symbol}
                            branding={space.branding}
                            paint={space.paint}
                            size={26}
                        />
                        <span class="space-detail">
                            <span class="setup-space-name">{space.name}</span>
                            <span class="settings-footer">{SetupImportModel.detail(space)}</span>
                        </span>
                        {#if model.isShowing(space)}<SymbolIcon name="eye.fill" size={13} />{/if}
                    </button>
                {/each}
            </div>
        </section>
        {#if list.passwordCount || list.extensionCount}
            <section class="settings-group">
                <div class="settings-card">
                    {#if list.passwordCount}
                        <Toggle
                            title={SetupImportModel.summary(SetupLabel.importPasswords.text, list.passwordCount)}
                            checked={list.includesPasswords}
                            onChange={(included) => void model.send(IncludeAllImportPasswords({ included }))}
                        />
                    {/if}
                    {#if list.extensionCount}
                        <Toggle
                            title={SetupImportModel.summary(SetupLabel.importExtensions.text, list.extensionCount)}
                            checked={list.includesExtensions}
                            onChange={(included) => void model.send(IncludeAllImportExtensions({ included }))}
                        />
                    {/if}
                </div>
                {#if list.includesPasswords && list.insecurePasswordCount}
                    <p class="settings-footer">{SetupLabel.importInsecure.text}</p>
                {/if}
            </section>
        {/if}
        {#if details?.review}
            {#if details.shownSpace && details.shownTabs.length}
                <ul class="settings-card setup-list review-tabs" aria-label={details.shownSpace.shownName}>
                    {#each details.shownTabs as tab (tab.id)}
                        <li class="setup-list-item" title={tab.url ?? undefined}>{tab.displayTitle}</li>
                    {/each}
                </ul>
            {/if}
            {#each details.review.leftOut as item (item)}
                <p class="settings-footer">{SetupImportModel.summary(item.name, details.reason(item))}</p>
            {/each}
            {#if details.failure}<p class="setup-error" role="alert">{details.failure}</p>{/if}
        {/if}
    </div>
{/if}

<style>
    .space-detail {
        display: grid;
        flex: 1;
        min-width: 0;
        text-align: start;
    }

    .review-tabs {
        list-style: none;
    }

    .review-tabs li {
        overflow: hidden;
        white-space: nowrap;
        text-overflow: ellipsis;
    }
</style>
