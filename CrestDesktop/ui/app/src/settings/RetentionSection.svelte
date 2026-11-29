<script lang="ts">
    import { untrack } from "svelte";

    import type { SpaceState } from "@crest/contracts";

    import type { Session } from "../boot";
    import { Group, Picker } from "./controls";
    import { RetentionChoices } from "./RetentionChoices";

    /** BrowserDataRetentionSettingsSection: how long the Space keeps each record, asking before a shorter time deletes some. */
    let { session, space }: { session: Session; space: SpaceState } = $props();

    const retention = new RetentionChoices(untrack(() => session));
</script>

<Group title="Keep" footer="Removing download records doesn’t delete the files.">
    {#each RetentionChoices.categories as category (category.field)}
        <Picker
            title={category.title}
            value={space.settings.browsingPreferences.dataRetention[category.field]}
            choices={RetentionChoices.choices}
            onChange={(proposed) => retention.choose(space, category, proposed)}
        />
    {/each}
</Group>
