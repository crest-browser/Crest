<script lang="ts">
    import type { SettingsPageSection } from "@crest/contracts";

    import { Group } from "./controls";
    import { SettingsGroupModel, type SettingsGroupRow } from "./SettingsGroupModel";
    import type { SettingsPageLinks } from "./SettingsPageLinks";
    import type { SettingsPageModel } from "./SettingsPageModel.svelte";

    /**
     * One group of a page the core describes: its heading with its Reset, its
     * rows on one card, each in a place a settings link scrolls to and its menu
     * opens from, and the note under it.
     */
    let { section, page, links }: { section: SettingsPageSection; page: SettingsPageModel; links: SettingsPageLinks } =
        $props();

    const group = $derived(new SettingsGroupModel(section, page));
</script>

{#snippet reset()}
    <button
        type="button"
        class={["settings-group-reset", "settings-group-reset-slot", group.showsReset && "shown"]}
        style:transition={group.fade}
        aria-label={group.resetName}
        inert={!group.showsReset}
        onclick={() => group.reset()}
    >
        {group.resetTitle}
    </button>
{/snippet}

{#snippet place(entry: SettingsGroupRow)}
    <!-- The row's menu repeats what its controls offer and copies its link; the place itself is not a control. -->
    <!-- svelte-ignore a11y_no_static_element_interactions -->
    <div
        class="settings-row-place"
        {@attach links.row(section.section, entry.row.item)}
        oncontextmenu={(event) => links.openMenu(event, section.section, entry.row)}
    >
        <entry.view.component row={entry.row} {...entry.view.props} />
    </div>
{/snippet}

{#if group.isNoteOnly}
    <section class="settings-group"><p class="settings-footer">{group.footer}</p></section>
{:else}
    {#if group.isFramed}
        <Group
            title={group.title}
            footer={group.footer}
            disabled={group.isDisabled}
            trailing={group.keepsResetPlace ? reset : undefined}
        >
            {#each group.rows as entry (entry.row.item.tag)}{@render place(entry)}{/each}
        </Group>
    {:else}
        {#each group.rows as entry (entry.row.item.tag)}{@render place(entry)}{/each}
    {/if}
{/if}
