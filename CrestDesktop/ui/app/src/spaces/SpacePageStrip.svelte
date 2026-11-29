<script lang="ts">
    import { spacePager } from "./SpacePager";
    import { SpacePageStripModel, type SpacePageStripProps } from "./SpacePageStripModel.svelte";
    import { touchpadPhases } from "./TouchpadPhases";

    const props: SpacePageStripProps = $props();
    const model = new SpacePageStripModel(
        {
            get current() {
                return props;
            },
        },
        spacePager,
        touchpadPhases,
    );
</script>

<div bind:this={model.strip} class={["space-pages", model.moving && "moving"]}>
    {#each model.shown as space (space.id)}
        {@const live = model.isLive(space)}
        <!-- Each page wears its own Space's look, as it slides past the others. A page takes input only at rest, and only the shown Space's. -->
        <div
            {@attach model.page(space.id)}
            class={["space-page", model.inkClass(space)]}
            data-space-page={space.id}
            inert={model.isInert(live)}
            aria-hidden={!live || undefined}
        >
            {@render props.render(space, live)}
        </div>
    {/each}
</div>
