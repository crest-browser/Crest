<script lang="ts">
    import { motion } from "@crest/design";

    import { Presence } from "../../../animation/Presence";
    import LibrarySearch from "../../../utilities/Library/LibrarySearch.svelte";
    import PageAddress from "../../Sidebar/PageAddress.svelte";
    import type { LayoutPieceProps } from "../LayoutPieceProps";

    /**
     * The address field. The Library's search takes its place while the
     * Library is open beside it, as tall as it, so the pages under it keep
     * their place while they slide, as the Mac's sidebar chrome swaps them.
     */
    let { piece, pieces }: LayoutPieceProps = $props();

    const swap = { pose: { opacity: 0 }, timing: motion.spaceSwipe };
</script>

<div class="address-area address-stack">
    {#if pieces.showsSearch(piece)}
        <div class="address-layer" transition:Presence.transition={swap}>
            <LibrarySearch presentation={pieces.utilities} space={pieces.space} />
        </div>
    {:else}
        <div class="address-layer" transition:Presence.transition={swap}>
            <PageAddress
                session={pieces.session}
                menus={pieces.menus}
                browsing={pieces.browsing}
                space={pieces.space}
                worn={pieces.worn}
                page={pieces.page}
                tab={pieces.shownTab}
                pageKeysActHere={pieces.keysActHere}
            />
        </div>
    {/if}
</div>
