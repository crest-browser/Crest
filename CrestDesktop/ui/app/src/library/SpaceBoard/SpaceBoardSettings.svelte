<script lang="ts">
    import { untrack } from "svelte";

    import SpacePage from "../../settings/SpacePage.svelte";
    import { SpaceBoardSettingsModel, type SpaceBoardSettingsSource } from "./SpaceBoardSettingsModel.svelte";
    import "../../settings/settings.css";

    /**
     * A Space's page of Settings beside its card, as the Mac's
     * `BrowserSpaceManagerSettings`: Settings' own page on a card of its own,
     * on Settings' ground, in the window's appearance.
     */
    let source: SpaceBoardSettingsSource = $props();
    const model = untrack(() => new SpaceBoardSettingsModel(source));
</script>

<div class="settings space-board-settings-page" data-testid="space-board-settings">
    <main class="settings-page">
        {#if model.space}
            <SpacePage settings={model} space={model.space} onClose={() => model.close()} />
        {/if}
    </main>
</div>
