<script lang="ts">
    import type { Snippet } from "svelte";

    import type { NavigationButtonsModel, NavigationMenuControl } from "./NavigationButtonsModel.svelte";

    let {
        model,
        control,
        children,
    }: {
        model: NavigationButtonsModel;
        control: NavigationMenuControl;
        children: Snippet;
    } = $props();
</script>

<!-- The span hears the right click and the held press, which a disabled button would swallow. -->
<span
    class="navigation-menu-control"
    role="presentation"
    onclickcapture={(event) => model.captureClick(control, event)}
    onpointerdown={(event) => model.press(control, event)}
    onpointermove={(event) => model.pointerMoved(event)}
    onpointerup={() => model.releaseHold()}
    onpointercancel={() => model.releaseHold()}
    onpointerleave={() => model.releaseHold()}
    oncontextmenu={(event) => model.openMenu(control, event)}
>
    {@render children()}
</span>
