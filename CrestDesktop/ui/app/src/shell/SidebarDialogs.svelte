<script lang="ts" module>
    import type { SidebarDialog } from "./Sidebar/WindowSidebar.svelte";

    /** Motion's own fade, which the backdrop came and went on: 0.3 s on its default curve. */
    const fading = { duration: 0.3, ease: [0.25, 0.1, 0.35, 1] } as const;
</script>

<script lang="ts">
    import type { Session } from "../boot";
    import { presence } from "../motion";
    import RenamePinnedTab from "./RenamePinnedTab.svelte";

    /**
     * The sidebar's dialog over the page, renaming a pinned tab, its backdrop fading in as it comes
     * and out as it goes, however the window puts it away; another question
     * asked meanwhile takes its place on the same backdrop.
     */
    let {
        session,
        dialog,
        onDone,
    }: {
        session: Session;
        dialog: SidebarDialog | null;
        onDone: () => void;
    } = $props();
</script>

{#each dialog ? [dialog] : [] as shown ("sidebar-dialog")}
    <div
        class="sheet-backdrop"
        in:presence|global={{ pose: { opacity: 0 }, timing: fading }}
        out:presence|global={{ pose: { opacity: 0 }, timing: fading }}
    >
        <!-- Another tab's rename starts from its own title. -->
        {#key shown.tab.id}
            <RenamePinnedTab {session} spaceId={shown.spaceId} tab={shown.tab} {onDone} />
        {/key}
    </div>
{/each}
