<script lang="ts">
    import { untrack } from "svelte";

    import { DefaultBrowserLabel, SettingsDestination, SetupLabel, SetupWalkStep } from "@crest/contracts";

    import { ProviderIcon } from "../../palette/CommandPalette";
    import { LevelSection } from "../../settings/AdBlockingPane";
    import { Group, Row } from "../../settings/controls";
    import DefaultBrowserRow from "../../settings/DefaultBrowserRow.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { SetupHomePageModel } from "./SetupHomePageModel.svelte";

    let { makePage }: { makePage: () => SetupHomePageModel } = $props();

    const page = untrack(() => makePage());
    const searchId = $props.id();
</script>

<div class="setup-page-content">
    <h2 class="setup-page-heading">{SetupWalkStep.home.title}</h2>
    <Group footer={page.check.detail ?? undefined}>
        <DefaultBrowserRow check={page.check} title={DefaultBrowserLabel.defaultBrowser.text} />
    </Group>
    {#if page.catalog}
        <Group title={SettingsDestination.search.title}>
            <Row title={SetupLabel.searchWith.text} htmlFor={searchId}>
                <span class="setup-search-choice" data-testid="setup-default-search">
                    <ProviderIcon provider={page.catalog.default} size={20} />
                    <span class="settings-select">
                        <select
                            id={searchId}
                            value={page.catalog.default.name}
                            onchange={(event) => page.chooseSearch(event.currentTarget.value)}
                        >
                            {#each page.catalog.defaultChoices as provider (provider.name)}
                                <option value={provider.name}>{provider.title}</option>
                            {/each}
                        </select>
                        <SymbolIcon name="chevron.up.chevron.down" size={11} class="settings-select-glyph" />
                    </span>
                </span>
            </Row>
        </Group>
    {/if}
    {#if page.lists}
        <LevelSection session={page} lists={page.lists} title={SettingsDestination.adBlocking.title} />
    {/if}
</div>
