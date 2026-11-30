<script lang="ts">
    import { untrack } from "svelte";

    import type { SpaceState } from "@crest/contracts";

    import type { Session } from "../../Session";
    import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";
    import ActionArtwork from "./ActionArtwork.svelte";
    import { ExtensionActionMenus } from "./ExtensionActionMenus";
    import { ExtensionActions } from "./ExtensionActions.svelte";

    /**
     * The Mac's BrowserPinnedExtensionStrip in the sidebar: the Space's pinned
     * actions above its tabs, each a 24-point tile that runs it, on the same
     * surface as the address field, shown only while it holds any.
     */
    let {
        session,
        menus,
        space,
        pageId,
        pageKey,
    }: {
        session: Session;
        /** The window's menus, which an action's own opens on. */
        menus: CoreMenuPresenter;
        space: SpaceState;
        pageId: string | null;
        pageKey: string;
    } = $props();

    // A window's session is its own for as long as it is open.
    const actionMenus = new ExtensionActionMenus(
        untrack(() => session),
        untrack(() => menus),
    );
    const actions = untrack(
        () =>
            new ExtensionActions(session, {
                get profileId() {
                    return space.profileId;
                },
                get pageId() {
                    return pageId;
                },
                get pageKey() {
                    return pageKey;
                },
            }),
    );
    const pinned = $derived(actions.pinnedHere);
</script>

{#if pinned.length > 0}
    <div class="extension-strip" role="toolbar" aria-label="Pinned Extensions">
        {#each pinned as action (action.id)}
            <button
                type="button"
                class={["extension-tile", !action.enabled && "unavailable"]}
                aria-label={action.name}
                title={action.name}
                onclick={(event) => void actions.run(action, pageId, event.currentTarget.getBoundingClientRect())}
                oncontextmenu={(event) => actionMenus.open(event, space, action)}
            >
                <ActionArtwork {action} size={16} />
            </button>
        {/each}
    </div>
{/if}
