<script lang="ts">
    import SpaceSwitcher from "../../../spaces/SpaceSwitcher.svelte";
    import type { LayoutPieceProps } from "../LayoutPieceProps";

    /** Every Space, to switch to in one click. */
    let { pieces }: LayoutPieceProps = $props();
</script>

<SpaceSwitcher
    spaces={pieces.projection.spaces}
    selectedId={pieces.space.id}
    appearance={pieces.session.appearance}
    paints={pieces.session.paints}
    onSelect={(spaceId) => pieces.selectSpace(spaceId)}
    onReorder={(spaceIds) => pieces.reorderSpaces(spaceIds)}
    onCrestMenu={(spaceId, event) => pieces.openSpaceMenu(spaceId, event)}
/>
