<script lang="ts">
    import { Presence } from "../animation/Presence";
    import type { Session } from "../Session";
    import { DefaultMotion } from "./DefaultMotion";
    import RenamePinnedTab from "./RenamePinnedTab.svelte";
    import type { SidebarDialog } from "./Sidebar/WindowSidebar.svelte";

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

    const shown = $derived(dialog ? [{ key: "sidebar-dialog", dialog }] : []);
</script>

{#each shown as entry (entry.key)}
    <div
        class="sheet-backdrop"
        in:Presence.transition|global={{ pose: { opacity: 0 }, timing: DefaultMotion.fadeTiming }}
        out:Presence.transition|global={{ pose: { opacity: 0 }, timing: DefaultMotion.fadeTiming }}
    >
        <!-- Another tab's rename starts from its own title. -->
        {#key entry.dialog.tab.id}
            <RenamePinnedTab {session} spaceId={entry.dialog.spaceId} tab={entry.dialog.tab} {onDone} />
        {/key}
    </div>
{/each}
