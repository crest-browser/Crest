<script lang="ts">
    import { untrack } from "svelte";

    import { type SetupDraftSpace, SetupLabel, SetupWalkStep } from "@crest/contracts";

    import { SpaceIdentityIcon } from "../../spaces/SpaceIdentity";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import { type SetupSpaceRows, SetupSpacesPageModel } from "./SetupSpacesPageModel.svelte";

    /**
     * BrowserSetupSpacesPage: the Spaces Setup will make, each followed by its
     * Sub-Spaces and an Add Sub-Space, then New Space. A row opens its Space's
     * page; its menu, the core's (`SetupSpaceMenu`), moves a Space up or
     * down, or removes one Setup added.
     */
    let { makePage }: { makePage: () => SetupSpaceRows } = $props();
    const page = untrack(() => makePage());
</script>

{#snippet row(space: SetupDraftSpace, sub: boolean)}
    <button
        type="button"
        class={["setup-row setup-space-row", sub && "sub"]}
        aria-label={SetupSpacesPageModel.rowLabel(space, sub)}
        onclick={() => page.open(space)}
        oncontextmenu={(event) => page.openMenu(event, space)}
    >
        {#if sub}
            <SymbolIcon name="arrow.turn.down.right" size={11} strokeWidth={2.5} class="setup-sub-arrow" />
        {/if}
        <SpaceIdentityIcon
            symbol={space.customization.symbol}
            branding={space.customization.branding}
            paint={space.paint}
            size={sub ? 22 : 26}
        />
        <span class="setup-space-name">{space.shownName}</span>
        <SymbolIcon name="chevron.forward" size={11} strokeWidth={2.5} class="setup-disclosure" />
    </button>
{/snippet}

{#if page.list}
    <div class="setup-page-content">
        <h2 class="setup-page-heading">{SetupWalkStep.spaces.title}</h2>
        <section class="settings-group">
            <div class="settings-card setup-list">
                {#each page.list.groups as { primary, members } (primary.spaceId)}
                    {@render row(primary, false)}
                    {#each members as space (space.spaceId)}
                        {@render row(space, true)}
                    {/each}
                    {#if !page.list.incoming.includes(primary.spaceId)}
                        <span class="setup-list-item">
                            <button
                                type="button"
                                class="setup-tertiary setup-add-sub-space"
                                data-testid="setup-add-sub-space"
                                aria-label={SetupSpacesPageModel.addSubSpaceLabel(primary)}
                                onclick={() => void page.add(primary.spaceId)}
                            >
                                <SymbolIcon name="plus" size={13} strokeWidth={2.25} />{SetupLabel.addSubSpace.text}
                            </button>
                        </span>
                    {/if}
                {/each}
            </div>
            <p class="settings-footer">
                {SetupLabel.subSpacesExplained.text}
            </p>
        </section>
        <section class="settings-group">
            <div class="settings-card setup-list">
                <span class="setup-list-item">
                    <button
                        type="button"
                        class="setup-tertiary"
                        data-testid="setup-add-space"
                        onclick={() => void page.add(null)}
                    >
                        <SymbolIcon name="plus" size={13} strokeWidth={2.25} />{SetupLabel.newSpace.text}
                    </button>
                </span>
            </div>
        </section>
        {#if page.error}
            <p class="setup-error" role="alert">{page.error}</p>
        {/if}
    </div>
{:else}
    <div class="setup-page-content"><h2 class="setup-page-heading">{SetupWalkStep.spaces.title}</h2></div>
{/if}
