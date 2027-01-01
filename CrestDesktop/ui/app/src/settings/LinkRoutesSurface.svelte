<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import LinkRoutingSection from "./LinkRoutingSection.svelte";
    import type { SettingsSender } from "./SettingsIntent";
    import type { SettingsPageModel } from "./SettingsPageModel";

    let {
        page,
        sender,
        routeID,
    }: { row: SettingsRow; page: SettingsPageModel; sender: SettingsSender; routeID: () => string } = $props();
</script>

{#if page.content?.routing}
    <LinkRoutingSection routes={page.content.routing} {sender} {routeID} />
{/if}
