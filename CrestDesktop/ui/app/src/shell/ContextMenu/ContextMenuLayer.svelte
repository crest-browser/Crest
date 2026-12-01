<script lang="ts">
    import { motion as tokens } from "@crest/design";

    import { Presence } from "../../animation/Presence";
    import { Portal } from "../../Portal";
    import type { MenuLayer } from "./MenuLayer.svelte";

    /** The window's menus (`MenuLayer`): the layer that takes every press while one shows, and its panels. */
    let { layer }: { layer: MenuLayer } = $props();
</script>

{#if layer.isOpen}
    <!-- Over Setup while it shows, as Setup lies over the window; last in it, so the title bar's drag area is under it. -->
    <div
        class="context-menu-layer"
        role="presentation"
        {@attach Portal.to(() => layer.host())}
        onpointerdown={(event) => layer.pressOutside(event)}
        oncontextmenu={(event) => event.preventDefault()}
    >
        {#each layer.panels as panel (panel.key)}
            <div
                class={["context-menu", panel.showsChecks && "checks"]}
                role="menu"
                id={panel.elementId}
                aria-label={panel.labelledBy ? undefined : layer.label}
                aria-labelledby={panel.labelledBy}
                tabindex="-1"
                aria-activedescendant={panel.activeRowId}
                onpointerleave={() => panel.leave()}
                {@attach layer.place(panel)}
                in:Presence.transition={{ pose: panel.entrancePose, timing: tokens.floatingPane }}
            >
                {#each panel.lines as line, index (index)}
                    <line.view.component {...line.view.props} {panel} {index} />
                {/each}
            </div>
        {/each}
    </div>
{/if}
