<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsRow } from "@crest/contracts";

    import SymbolIcon from "../SymbolIcon.svelte";
    import { Row, Switch } from "./controls";
    import { PaletteSections, type PaletteSectionSource } from "./PaletteSections.svelte";

    /** The palette's sections, which the core leaves to the platform (`SettingsSurface.paletteSections`), inside the Sections group. */
    let source: PaletteSectionSource & { row: SettingsRow } = $props();
    const sections = new PaletteSections(untrack(() => source));
</script>

{#each sections.choices as choice (choice.source.name)}
    {#snippet title()}
        <span class="handle" role="presentation" onpointerdown={(event) => sections.begin(event, choice)}>
            <SymbolIcon name="line.3.horizontal" size={12} />
            {choice.source.title}
        </span>
    {/snippet}
    <Row {title}>
        <span class="settings-order">
            <button
                type="button"
                aria-label={sections.moveUpTitle}
                disabled={!sections.canMove(choice, -1)}
                onclick={() => sections.move(choice, -1)}
            >
                <SymbolIcon name="chevron.up" size={11} />
            </button>
            <button
                type="button"
                aria-label={sections.moveDownTitle}
                disabled={!sections.canMove(choice, 1)}
                onclick={() => sections.move(choice, 1)}
            >
                <SymbolIcon name="chevron.down" size={11} />
            </button>
        </span>
        <span class="settings-select compact">
            <select
                aria-label={sections.limitLabel(choice)}
                disabled={!choice.isEnabled}
                value={sections.limitOf(choice)}
                onchange={(event) => sections.pickLimit(choice, event.currentTarget)}
            >
                {#each sections.limits as limit (limit)}
                    <option value={limit}>{sections.limitTitle(limit)}</option>
                {/each}
            </select>
            <SymbolIcon name="chevron.up.chevron.down" size={11} class="settings-select-glyph" />
        </span>
        <Switch
            label={choice.source.title}
            checked={choice.isEnabled}
            onChange={(isOffered) => sections.offer(choice, isOffered)}
        />
    </Row>
{/each}

<style>
    .handle {
        display: inline-flex;
        align-items: center;
        gap: var(--crest-space-small);
        cursor: grab;
        user-select: none;
        touch-action: none;
    }
</style>
