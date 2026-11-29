<script lang="ts" module>
    import type { TabState } from "@crest/contracts";

    /** BrowserSidebarSplitGroupRowMetrics.pointer: the stacked icons draw at a member favicon's size. */
    const glyph = 18;

    /** BrowserSidebarSplitGroupIconDeck: the first three members, the focused one among them and last. */
    function deckMembers(members: readonly TabState[], focusedId: string | null): TabState[] {
        const visible = members.slice(0, 3);
        const focused = members.find((member) => member.id === focusedId);
        if (!focused) return visible;
        if (!visible.includes(focused)) {
            if (visible.length === 0) visible.push(focused);
            else visible[visible.length - 1] = focused;
        }
        return [...visible.filter((member) => member !== focused), focused];
    }
</script>

<script lang="ts">
    import {
        type BrandColor,
        CollapseSplit,
        type SpaceState,
        type SplitGroupState,
        SplitGroupStateTexts,
    } from "@crest/contracts";
    import { motion as tokens } from "@crest/design";

    import type { Session } from "../boot";
    import { presence } from "../motion";
    import SymbolIcon from "../SymbolIcon.svelte";
    import DeckCard from "./DeckCard.svelte";
    import { ColorPicker, EmojiPicker, folderDefault, Popover } from "./pickers";
    import { TabIcon } from "./Sidebar";
    import { rowStyle } from "./Sidebar/sidebar-parts.svelte";
    import type { SidebarMenus } from "./Sidebar/SidebarMenus";
    import type { WindowSidebar } from "./Sidebar/WindowSidebar.svelte";
    import SplitNameField from "./SplitNameField.svelte";

    /**
     * The Mac's BrowserSidebarSplitGroupHeader: the split's own row, standing as
     * a folder's header does, with its members' icons stacked in the folder
     * symbol's column, or a chevron while it is collapsed, and its title. A click
     * opens or closes the members under it, a double click renames it, and its
     * menu, the core's, behind the trailing ellipsis and a right-click alike,
     * names it, gives it an emoji or a colour, separates its tabs or closes
     * them. Its name's field and its pickers are the sidebar's (`WindowSidebar`),
     * which the core asks to show them.
     */
    let {
        session,
        space,
        groupId,
        group,
        members,
        focusedId,
        pagesByTab,
        depth,
        sidebar,
        menus,
        onToggling,
    }: {
        session: Session;
        space: SpaceState;
        groupId: string;
        group: SplitGroupState | null;
        members: readonly TabState[];
        focusedId: string | null;
        pagesByTab: ReadonlyMap<string, string>;
        depth: number;
        /** The sidebar the header stands in, which renames it and chooses its look. */
        sidebar: WindowSidebar;
        /** The sidebar's menus, which offer the selection's where it holds a member. */
        menus: SidebarMenus;
        /** Called just before the split opens or closes, so the rows around it can move as it does. */
        onToggling?: () => void;
    } = $props();

    const title = $derived(group?.displayTitle ?? SplitGroupStateTexts.defaultTitle.text);
    const collapsed = $derived(group?.isCollapsed ?? false);
    const renaming = $derived(sidebar.renamedSplit === groupId);
    const colorAnchor = $derived(sidebar.splitColorAnchor(groupId));
    const iconAnchor = $derived(sidebar.splitIconAnchor(groupId));
    const toggle = () => {
        onToggling?.();
        void session.core
            .send(
                CollapseSplit({
                    workspaceId: session.workspaceId,
                    spaceId: space.id,
                    groupId,
                    isCollapsed: !collapsed,
                }),
            )
            .catch(() => {});
    };

    // The icon's column shows one of three: the chevron, the split's emoji, or its members' deck.
    const icon = $derived(collapsed ? "chevron" : group?.displayEmojiIcon ? "emoji" : "deck");
    /**
     * The members' icons stacked like cards, at most three, the focused one last
     * and on top: each further back is a little smaller, turned a little about
     * its foot, and lifted a little; the deck slides as focus moves, and the
     * focused icon hops.
     */
    const deck = $derived(deckMembers(members, focusedId));
    const front = $derived(Math.max(deck.length - 1, 0));
</script>

<div
    class="sidebar-row folder-row split-header"
    style={rowStyle(depth, true)}
    role="button"
    tabindex="0"
    aria-expanded={!collapsed}
    aria-label={title}
    data-split-group={groupId}
    {...{ "aria-description": collapsed ? "Expands this Split View" : "Collapses this Split View" }}
    onclick={(event) => {
        if (renaming || event.detail > 1) return;
        toggle();
    }}
    onkeydown={(event) => {
        if (renaming || event.target !== event.currentTarget || (event.key !== "Enter" && event.key !== " ")) return;
        event.preventDefault();
        toggle();
    }}
    ondblclick={() => sidebar.renameSplitGroup(space.id, groupId)}
    onauxclick={(event) => menus.closeSplit(event, space.id, groupId)}
    oncontextmenu={(event) => menus.splitGroup(event, space.id, groupId, members[0]?.id ?? "")}
>
    <!-- The one going leaves the column to the one coming, in its place. -->
    <span class="split-header-icon" aria-hidden="true">
        {#each icon === "chevron" ? ["chevron"] : [] as key (key)}
            <span
                class="split-chevron"
                in:presence={{ pose: { opacity: 0, rotate: 90 }, timing: tokens.disclosure }}
                out:presence={{ pose: { opacity: 0, rotate: 90 }, timing: tokens.disclosure, pop: true }}
            >
                <SymbolIcon name="chevron.right" size={glyph * 0.75} strokeWidth={2.25} />
            </span>
        {/each}
        {#each icon === "emoji" ? [group?.displayEmojiIcon] : [] as emoji ("emoji")}
            <span
                class="split-emoji"
                style:font-size="{glyph * 0.9}px"
                in:presence={{ pose: { opacity: 0 }, timing: tokens.disclosure }}
                out:presence={{ pose: { opacity: 0 }, timing: tokens.disclosure, pop: true }}
            >
                {emoji}
            </span>
        {/each}
        {#each icon === "deck" ? ["deck"] : [] as key (key)}
            <span
                in:presence={{ pose: { opacity: 0 }, timing: tokens.disclosure }}
                out:presence={{ pose: { opacity: 0 }, timing: tokens.disclosure, pop: true }}
            >
                <span class="split-deck" style:width="{glyph * 1.45}px" style:height="{glyph}px">
                    {#each deck as member, index (member.id)}
                        <DeckCard
                            focused={member.id === focusedId}
                            {focusedId}
                            size={glyph}
                            style={{
                                scale: 1 - (front - index) * 0.055,
                                rotate: (index - front) * 3.5,
                                x: index * glyph * 0.28,
                                y: (front - index) * glyph * 0.045,
                                zIndex: index,
                            }}
                        >
                            <TabIcon {session} tab={member} pageId={pagesByTab.get(member.id) ?? null} size={glyph} />
                        </DeckCard>
                    {/each}
                </span>
            </span>
        {/each}
    </span>
    {#if renaming}
        <SplitNameField initial={title} onDone={(name) => sidebar.finishSplitRename(name)} />
    {:else}
        <span class="row-title split-header-title">{title}</span>
    {/if}
    <button
        type="button"
        class="split-header-actions"
        aria-label="Split View actions"
        title="Split View actions"
        onclick={(event) => {
            event.stopPropagation();
            menus.splitGroupActions(event.currentTarget, space.id, groupId);
        }}
    >
        <SymbolIcon name="ellipsis" size={14} />
    </button>
    {#if colorAnchor}
        <Popover anchor={colorAnchor} label="Split View Color" onClose={() => sidebar.closeSplitLook()}>
            <ColorPicker
                title="Split View Color"
                color={group?.tint ?? folderDefault}
                resetTitle={group?.tint ? "Use Default Color" : null}
                onChoose={(tint: BrandColor) => sidebar.tintSplit(groupId, tint)}
                onReset={() => sidebar.tintSplit(groupId, null)}
            />
        </Popover>
    {/if}
    {#if iconAnchor}
        <Popover anchor={iconAnchor} label="Split View Icon" onClose={() => sidebar.closeSplitLook()}>
            <EmojiPicker
                title="Split View Icon"
                current={group?.displayEmojiIcon ?? null}
                resetTitle={group?.displayEmojiIcon ? "Use Stacked Icons" : null}
                onChoose={(emoji) => sidebar.setSplitIcon(groupId, emoji)}
                onReset={() => sidebar.setSplitIcon(groupId, null)}
            />
        </Popover>
    {/if}
</div>
