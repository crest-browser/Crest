<script lang="ts">
    import { MediaQuery } from "svelte/reactivity";

    import { boot, type Session } from "./boot";
    import { SetupLauncher } from "./setup/SetupLauncher.svelte";
    import SetupWindow from "./setup/SetupWindow.svelte";
    import BrowserWindow from "./shell/BrowserWindow.svelte";
    import ContextMenuLayer from "./shell/ContextMenu/ContextMenuLayer.svelte";
    import { MenuLayer } from "./shell/ContextMenu/MenuLayer.svelte";

    const systemDark = new MediaQuery("(prefers-color-scheme: dark)");

    const bridge = new URLSearchParams(location.search).get("bridge") ?? "ws://127.0.0.1:8787/core";

    // Raw: the session's cells (`closing`, `setup`) are shared with boot code that writes them directly, so a deep proxy
    // would hand the window copies that never see those writes.
    let session = $state.raw<Session | null>(null);
    let failure = $state<string | null>(null);

    $effect.pre(() => {
        document.documentElement.dataset.appearance = (session ? session.appearance.readsDark : systemDark.current)
            ? "dark"
            : "light";
    });
    // Setup over the window: a launch held for first-run Setup shows it until it finishes, then the window opens beneath it
    // and Setup fades into it; Settings opens it over the window that is already open.
    const launcher = SetupLauncher.shared;
    // The window's menus, over Setup while it shows as over the browser window, which every part of either opens on.
    const menuLayer = new MenuLayer();
    const setup = $derived(launcher.shown);

    boot(bridge).then(
        (started) => {
            // Development builds expose the session for inspection from the console.
            if (import.meta.env.DEV) Object.assign(window, { crest: started });
            launcher.holdLaunch(started.setup.current?.entry ?? null);
            session = started;
        },
        (error: unknown) => {
            failure = String(error);
        },
    );
</script>

{#if failure}
    <div class="boot-failure">{failure}</div>
{:else if !session}
    <div class="window-loading"></div>
{:else}
    {#if !(setup?.held && !setup.handingOver)}
        <BrowserWindow {session} {menuLayer} />
    {/if}
    {#if setup}
        <SetupWindow
            {session}
            entry={setup.entry}
            holdsLaunch={setup.held}
            onOpened={() => launcher.handOver()}
            onHandedOver={() => launcher.close()}
            onCancel={setup.held ? null : () => launcher.close()}
            {menuLayer}
        />
    {/if}
    <ContextMenuLayer layer={menuLayer} />
{/if}
