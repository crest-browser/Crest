<script lang="ts">
    import { onDestroy } from "svelte";

    import type { ShellTransport } from "@crest/core-client";

    import { TitleBarVisibility } from "./TitleBarVisibility.svelte";
    import WindowControls from "./WindowControls.svelte";

    let { shell }: { shell: ShellTransport } = $props();
    const controls = new TitleBarVisibility(".borderless-caption", () => shell);
    const handle = new TitleBarVisibility(".borderless-handle", () => shell);

    onDestroy(() => controls.dispose());
    onDestroy(() => handle.dispose());
</script>

<div class="borderless-caption">
    {#if controls.hidden}
        <div class="frame-reveal" aria-hidden="true" onpointerenter={(event) => controls.move(event)}></div>
    {/if}
    <div
        class="floating-caption"
        class:frame-hidden={controls.hidden}
        inert={controls.hidden}
        onfocusin={(event) => controls.focus(event)}
        onfocusout={() => controls.focus()}
    >
        <WindowControls {shell} hidden={controls.hidden} />
    </div>
</div>
<div class="borderless-handle" aria-hidden="true">
    {#if handle.hidden}
        <div class="frame-reveal" aria-hidden="true" onpointerenter={(event) => handle.move(event)}></div>
    {/if}
    <div class="floating-window-grip" class:frame-hidden={handle.hidden}></div>
</div>
