<script lang="ts">
    import SettingsGroup from "./SettingsGroup.svelte";
    import type { SettingsPageModel } from "./SettingsPageModel";

    let { page }: { page: SettingsPageModel } = $props();
</script>

{#each page.content?.sections ?? [] as section (section.section.tag)}
    <SettingsGroup {section} {page} />
{/each}
