<script lang="ts">
    import { AppModel } from "./AppModel.svelte";
    import SetupWindow from "./setup/SetupWindow.svelte";
    import BrowserWindow from "./shell/BrowserWindow.svelte";
    import ContextMenuLayer from "./shell/ContextMenu/ContextMenuLayer.svelte";

    const app = new AppModel();
    const setup = $derived(app.launcher.shown);
</script>

{#if app.session}
    {#if app.showsBrowserWindow}
        <BrowserWindow session={app.session} menuLayer={app.menuLayer} />
    {/if}
    {#if setup}
        <SetupWindow session={app.session} entry={setup.entry} launcher={app.launcher} menuLayer={app.menuLayer} />
    {/if}
    <ContextMenuLayer layer={app.menuLayer} />
{:else}
    {#if app.failure}
        <div class="boot-failure">{app.failure}</div>
    {:else}
        <div class="window-loading"></div>
    {/if}
{/if}
