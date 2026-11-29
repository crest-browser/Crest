<script lang="ts">
    import { type SpaceState, WebsiteDataMenu } from "@crest/contracts";

    import type { Session } from "../boot";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import { WindowQuestions } from "../shell/questions/WindowQuestions.svelte";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { Button, Group, Row } from "./controls";
    import { ephemeral, listed, type WebsiteData } from "./space-privacy.svelte";
    import { WebsiteDataRemoval } from "./WebsiteDataRemoval";

    /** BrowserWebsiteDataSection: the sites that keep data, with Remove for one and Remove All. */
    let {
        session,
        menus,
        space,
        sites,
        shared,
    }: { session: Session; menus: CoreMenuPresenter; space: SpaceState; sites: WebsiteData; shared: boolean } =
        $props();

    const isEphemeral = $derived(ephemeral(session));

    let query = $state("");
    const matching = $derived.by(() => {
        const wanted = query.trim().toLowerCase();
        return (sites.sites ?? []).filter((site) => !wanted || site.site.toLowerCase().includes(wanted));
    });
</script>

<Group title="Website data">
    {#if sites.sites === null}
        <div class="settings-row settings-progress-row">
            <span class="settings-progress" role="progressbar" aria-label="Loading"></span>
        </div>
    {:else if sites.sites.length === 0 && sites.complete}
        <Row>{#snippet title()}<span class="settings-secondary-text">No website data</span>{/snippet}</Row>
    {:else}
        {#if sites.sites.length > 0}
            <div class="settings-row">
                <span class="settings-search-field settings-row-search">
                    <SymbolIcon name="magnifyingglass" size={13} />
                    <input bind:value={query} placeholder="Search Websites" aria-label="Search Websites" />
                </span>
            </div>
            {#each matching as site (site.site)}
                <!-- svelte-ignore a11y_no_static_element_interactions -->
                <div
                    class="settings-row"
                    oncontextmenu={(event) =>
                        menus.openAt(
                            event,
                            WebsiteDataMenu({ profileId: space.profileId, ephemeral: isEphemeral, site: site.site }),
                        )}
                >
                    <div class="settings-row-text">
                        <span class="settings-row-title settings-truncates">{site.site}</span>
                        <span class="settings-row-subtitle settings-truncates">
                            {listed(site.kinds.map((kind) => kind.title))}
                        </span>
                    </div>
                    <button
                        type="button"
                        class="settings-button"
                        disabled={sites.removing}
                        aria-label={`Remove data for ${site.site}`}
                        onclick={() => sites.remove([site])}
                    >
                        Remove
                    </button>
                </div>
            {/each}
        {/if}
        <div class="settings-row settings-actions-row">
            <span class="settings-actions-status">
                {#if sites.removalFailed}<SymbolIcon name="exclamationmark.triangle" size={11} /> Some data couldn’t be removed{/if}
            </span>
            <Button
                destructive
                disabled={sites.removing}
                onClick={() => WindowQuestions.of(session)?.ask(new WebsiteDataRemoval(sites, space, shared))}
            >
                Remove All…
            </Button>
        </div>
    {/if}
    {#if sites.sites !== null && !sites.complete}
        <div class="settings-row"><span class="settings-actions-status">Some sites may be missing.</span></div>
    {/if}
</Group>
