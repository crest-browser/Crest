<script lang="ts">
    import type { Snippet } from "svelte";

    import type { ShellTransport } from "@crest/core-client";

    import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
    import { TitleBarVisibility } from "./TitleBarVisibility.svelte";
    import WindowControls from "./WindowControls.svelte";

    /**
     * The window's title bar where Windows draws windows: the system's title bar
     * is the interface's, so the strip across the top moves the window, leads
     * with what opens the window's application menu, holds the page's navigation
     * over the sidebar, and ends in the window's buttons at the top right, flush
     * with the corner as every Windows window's are.
     */
    let {
        shell,
        leading,
        children,
        background,
        appearance,
        floating = false,
        menuOpen = false,
        visibility = $bindable(null),
    }: {
        shell: ShellTransport;
        leading?: Snippet;
        children?: Snippet;
        background?: Snippet;
        appearance?: WindowAppearance;
        floating?: boolean;
        menuOpen?: boolean;
        visibility?: TitleBarVisibility | null;
    } = $props();
    const model = new TitleBarVisibility({
        get shell() {
            return shell;
        },
        get appearance() {
            return appearance;
        },
        get floating() {
            return floating;
        },
        get menuOpen() {
            return menuOpen;
        },
    });
    $effect(() => {
        visibility = model;
        return () => {
            visibility = null;
        };
    });
</script>

{#if floating && model.hidden}
    <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
    <div
        class="title-bar-reveal"
        style:height="{appearance?.current.sidebarRevealWidth ?? 7}px"
        aria-hidden="true"
        onpointerenter={() => model.reach()}
        onclick={() => model.revealNow()}
    ></div>
{/if}
<header
    class="title-bar"
    class:sliding-title-bar={floating}
    class:title-bar-hidden={floating && model.hidden}
    class:tracking-retreat={model.tracksRetreat}
    bind:this={model.element}
    inert={floating && model.hidden}
    onfocusin={() => model.focus()}
    onfocusout={() => model.focus()}
>
    {#if floating && background}
        <div class="title-bar-background">
            <div class="title-bar-background-field">{@render background()}</div>
        </div>
    {/if}
    {#if leading}<div class="title-bar-leading">{@render leading()}</div>{/if}
    <div class="title-bar-navigation">
        {@render children?.()}
    </div>
    <span class="title-bar-drag"></span>
    <WindowControls {shell} hidden={floating && (model.hidden || model.animating)} />
</header>
