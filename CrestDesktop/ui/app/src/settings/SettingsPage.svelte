<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsDestination } from "@crest/contracts";

    import type { Session } from "../boot";
    import { ConfirmationDialog } from "./controls";
    import SettingsGroup from "./SettingsGroup.svelte";
    import { SettingsPageModel } from "./SettingsPageModel.svelte";

    /**
     * A page of Settings the core describes, as the Mac's settings forms draw
     * one: its groups in the core's order, and the question a row asks before
     * it changes.
     */
    let { session, destination }: { session: Session; destination: SettingsDestination } = $props();

    const page = new SettingsPageModel(
        untrack(() => session),
        untrack(() => destination),
    );
</script>

{#each page.content?.sections ?? [] as section (section.section.tag)}
    <SettingsGroup {section} {page} />
{/each}
<ConfirmationDialog commits={page.commits} />
