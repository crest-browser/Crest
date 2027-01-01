<script lang="ts">
    import SettingsForm from "../settings/SettingsForm.svelte";
    import ContextMenuLayer from "../shell/ContextMenu/ContextMenuLayer.svelte";
    import { DesktopSettingsPage } from "./DesktopSettingsPage.svelte";

    const page = new DesktopSettingsPage();
</script>

<div class="settings">
    <main class="settings-page">
        <div class="settings-scroll" bind:this={page.scroll} onscrollend={() => page.remember()}>
            <div class="settings-column">
                <SettingsForm {page} />
            </div>
        </div>
    </main>
</div>
<ContextMenuLayer layer={page.menus} />
