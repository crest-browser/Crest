<script lang="ts">
    import { untrack } from "svelte";

    import { BrowsingDataCategory, BrowsingDataRange, type SpaceState } from "@crest/contracts";

    import type { Session } from "../boot";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { BrowsingDataClearing } from "./BrowsingDataClearing.svelte";
    import { Button, Group, Picker, Row, Switch } from "./controls";
    import type { WebsiteData } from "./space-privacy.svelte";

    /**
     * BrowserClearBrowsingDataSection: clearing what the Space browsed within a
     * time range, by category, after asking (`BrowsingDataClearing`); the
     * Space's sites are listed again once it has cleared.
     */
    let { session, space, sites }: { session: Session; space: SpaceState; sites: WebsiteData } = $props();

    const clearing = new BrowsingDataClearing(
        untrack(() => session),
        untrack(() => sites),
    );
</script>

<Group title="Clear browsing data">
    <Picker
        title="Time range"
        value={clearing.range}
        choices={BrowsingDataRange.all.map((value) => ({ value, label: value.title }))}
        onChange={(value) => clearing.chooseRange(value)}
    />
    {#each BrowsingDataCategory.all as category (category.name)}
        <Row title={category.title} subtitle={category.detail ?? undefined}>
            <Switch
                label={category.title}
                checked={clearing.includes(category)}
                onChange={(on) => clearing.include(category, on)}
            />
        </Row>
    {/each}
    <div class="settings-row settings-actions-row">
        <span
            class="settings-actions-status"
            style:opacity={clearing.showsOutcome ? 1 : 0}
            aria-hidden={!clearing.showsOutcome}
        >
            <SymbolIcon name={clearing.outcomeSymbol} size={11} />{clearing.outcomeText}
        </span>
        <Button destructive disabled={!clearing.canClear} onClick={() => clearing.ask(space)}>Clear…</Button>
    </div>
</Group>
