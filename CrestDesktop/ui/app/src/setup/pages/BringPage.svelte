<script lang="ts">
    import { SetupButton, SetupLabel, SetupWalkStep } from "@crest/contracts";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import { type BringSources, SetupImportModel } from "../SetupImportModel.svelte";

    let { model, profiles }: { model: BringSources; profiles?: SetupImportModel } = $props();
    const snapshot = $derived(model.snapshot);
</script>

<div class="setup-page-content">
    <h2 class="setup-page-heading">{SetupWalkStep.bring.title}</h2>
    {#if snapshot}
        {#if snapshot.looked && !snapshot.sources.length}
            <p class="settings-footer" role="status">{SetupLabel.noBrowsers.text}</p>
        {/if}
        {#if snapshot.sources.length}
            <section class="settings-group">
                <div class="settings-card setup-list">
                    {#each snapshot.sources as source (source)}
                        {@const status = source.selected ? SetupImportModel.status(snapshot) : null}
                        <div class="setup-list-item source-row">
                            <button
                                type="button"
                                class="setup-row setup-space-row"
                                data-testid="setup-source-{source.application.name}"
                                disabled={snapshot.working}
                                aria-current={source.selected}
                                onclick={() => void model.choose(source)}
                            >
                                {#if source.icon}
                                    <img src="data:image/png;base64,{source.icon}" width="32" height="32" alt="" />
                                {:else}
                                    <SymbolIcon name={source.application.symbol} size={20} />
                                {/if}
                                <span class="setup-space-name">{source.title}</span>
                                {#if status}<span class="settings-footer">{status}</span>{/if}
                                <SymbolIcon name="chevron.forward" size={11} class="setup-disclosure" />
                            </button>
                            {#if source.selected}
                                <button
                                    type="button"
                                    class="setup-button secondary"
                                    aria-label={SetupButton.cancel.title}
                                    disabled={snapshot.working}
                                    onclick={() => void model.leaveOut(source)}
                                >
                                    <SymbolIcon name="xmark" size={13} />
                                </button>
                            {/if}
                        </div>
                    {/each}
                </div>
            </section>
        {/if}
        {#if !snapshot.looked}
            <section class="settings-group">
                <button
                    type="button"
                    class="setup-button secondary"
                    data-testid="setup-scan"
                    disabled={snapshot.working}
                    onclick={() => void model.look()}
                >
                    <SymbolIcon name="magnifyingglass" size={13} />{SetupLabel.findBrowsers.text}
                </button>
            </section>
        {/if}
        {#if profiles?.showProfiles}
            <section class="settings-group" aria-label={SetupLabel.chooseImportProfile.text}>
                <div class="settings-group-header"><h3>{SetupLabel.chooseImportProfile.text}</h3></div>
                <div class="settings-card setup-list">
                    {#each profiles.profiles as profile (profile.id)}
                        <button
                            type="button"
                            class="setup-row setup-space-row"
                            disabled={snapshot.working}
                            onclick={() => void profiles.read(profile)}
                        >
                            <span class="setup-space-name">{profile.name}</span>
                            <SymbolIcon name="chevron.forward" size={11} class="setup-disclosure" />
                        </button>
                    {/each}
                </div>
            </section>
        {/if}
        {#if snapshot.reading}
            <p class="settings-footer" role="status">{SetupLabel.importReading.text}</p>
        {/if}
        {#if snapshot.failure}
            <p class="setup-error" role="alert" data-testid="setup-import-error">{snapshot.failure}</p>
            {#if snapshot.sources.some((source) => source.selected)}
                <button
                    type="button"
                    class="setup-button secondary"
                    disabled={snapshot.working}
                    onclick={() => void model.retry()}
                >
                    <SymbolIcon name="arrow.clockwise" size={13} />{SetupLabel.importRetry.text}
                </button>
            {/if}
        {/if}
    {/if}
</div>

<style>
    .source-row {
        display: flex;
        align-items: center;
    }

    .source-row .setup-row {
        flex: 1;
        min-width: 0;
    }
</style>
