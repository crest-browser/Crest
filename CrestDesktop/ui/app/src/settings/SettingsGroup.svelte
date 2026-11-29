<script lang="ts">
    import type { SettingsPageSection } from "@crest/contracts";

    import { Group } from "./controls";
    import { SettingsGroupModel } from "./SettingsGroupModel";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";

    /** One group of a page the core describes: its heading, its rows on one card, and the note under it. */
    let { section, page }: { section: SettingsPageSection; page: SettingsPageModel } = $props();

    const group = $derived(new SettingsGroupModel(section, page));
</script>

{#if group.isFramed}
    <Group title={group.title} footer={group.footer} disabled={group.isDisabled}>
        {#each group.rows as entry (entry.row.item.tag)}
            <entry.view.component row={entry.row} {...entry.view.props} />
        {/each}
    </Group>
{:else}
    {#each group.rows as entry (entry.row.item.tag)}
        <entry.view.component row={entry.row} {...entry.view.props} />
    {/each}
{/if}
