<script lang="ts">
    import SettingsForm from "../settings/SettingsForm.svelte";
    import ContextMenuLayer from "../shell/ContextMenu/ContextMenuLayer.svelte";
    import { DesktopSettingsPage } from "./DesktopSettingsPage.svelte";

    export const source = new DesktopSettingsPage();
</script>

<svelte:document onscrollend={() => source.remember()} />

<div class="settings">
    <main class="settings-column">
        <SettingsForm page={source} />
    </main>
</div>
<ContextMenuLayer layer={source.menus} />

<style>
    /* This document has one form. Use WebKit's viewport instead of a second tiled scrolling layer. */
    :global(html:has(body > .settings)) {
        overflow-y: auto;
        scrollbar-width: thin;
    }

    :global(body:has(> .settings)) {
        overflow: visible;
    }

    .settings {
        position: relative;
        min-height: 100%;
    }

    /* A grouped form insets its cards by 20 points on each side. These stay in line with the pages drawn natively. */
    .settings-column {
        max-width: calc(var(--crest-layout-settings-form-width) - 40px);
    }
</style>
