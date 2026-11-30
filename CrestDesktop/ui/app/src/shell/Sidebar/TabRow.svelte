<script lang="ts" module>
    import type { TabState } from "@crest/contracts";

    import type { Session } from "../../Session";
    import type { PreviewState } from "../preview-state.svelte";
    import type { SidebarElements } from "./SidebarElements";

    interface TabRowProps {
        readonly preview?: PreviewState;
        readonly session: Session;
        readonly tab: TabState;
        readonly pageId: string | null;
        /** Whether the tab is resident without a page: one of Crest's own views holds it, or it is the practice's. */
        readonly resident: boolean;
        readonly depth: number;
        /** Whether the row is a split's member, which its split's card already insets. */
        readonly inSplit: boolean;
        readonly selected: boolean;
        /** Whether the row's title is a field the person is renaming the tab in. */
        readonly renaming: boolean;
        /** The sidebar row this tab is, for a lift's aim; null for a split's member. */
        readonly row: { readonly id: string; readonly aroundTab: boolean } | null;
        /** The row registry when this tab belongs to the sidebar outline. */
        readonly elements?: SidebarElements;
        /** Whether the row draws itself selected for tab actions, and whether the selection holds it. */
        readonly marked: boolean;
        readonly held: boolean;
        /** Whether a lift carries this tab now. */
        readonly lifted: boolean;
        /** Whether a lift would land just above this row. */
        readonly insertsBefore: boolean;
        /** Whether a lift aims to make a folder around this tab. */
        readonly aimedAround: boolean;
        readonly onPress: (event: PointerEvent & { currentTarget: HTMLElement }) => void;
        readonly onSelect: (event: MouseEvent | KeyboardEvent) => void;
        readonly onClose: () => void;
        readonly onMiddleClick: () => void;
        readonly onContextMenu: (event: MouseEvent) => void;
        /** The rename ended: with the title to keep, or null when cancelled. */
        readonly onRenamed: (title: string | null) => void;
    }
</script>

<script lang="ts">
    import { untrack } from "svelte";

    import SymbolIcon from "../../SymbolIcon.svelte";
    import { previewHandlers } from "../preview-state.svelte";
    import RenameField from "./RenameField.svelte";
    import { SidebarItem } from "./SidebarItem";
    import { SidebarRowMotion } from "./SidebarRowMotion.svelte";
    import TabIcon from "./TabIcon.svelte";
    import { TabRowModel } from "./TabRowModel";

    let {
        session,
        tab,
        pageId,
        resident,
        depth,
        inSplit,
        selected,
        renaming,
        row,
        elements,
        marked,
        held,
        lifted,
        insertsBefore,
        aimedAround,
        onPress,
        preview,
        onSelect,
        onClose,
        onMiddleClick,
        onContextMenu,
        onRenamed,
    }: TabRowProps = $props();

    const model = new TabRowModel(
        untrack(() => session),
        {
            get pageId() {
                return pageId;
            },
            get resident() {
                return resident;
            },
            get renaming() {
                return renaming;
            },
            select(event) {
                onSelect(event);
            },
            close() {
                onClose();
            },
            middleClick() {
                onMiddleClick();
            },
        },
    );
</script>

<!-- svelte-ignore a11y_role_supports_aria_props -->
<div
    role="button"
    tabindex="0"
    class={`sidebar-row tab-row${selected ? " selected" : ""}${model.loaded ? "" : " unloaded"}${marked ? " unit-selected" : ""}${lifted ? " lifted" : ""}${insertsBefore ? " drop-before" : ""}${aimedAround ? " drop-nest" : ""}`}
    style={SidebarRowMotion.placement(depth, inSplit)}
    data-row={row?.id}
    data-before-tab={row ? tab.id : undefined}
    data-around-tab={row?.aroundTab ? tab.id : undefined}
    {@attach elements?.mount(SidebarItem.tab(tab.id))}
    aria-selected={held}
    onpointerdown={onPress}
    onclick={renaming ? undefined : onSelect}
    onkeydown={(event) => model.keyDown(event)}
    onauxclick={(event) => model.auxClick(event)}
    oncontextmenu={onContextMenu}
    {...previewHandlers(tab.id, "tab", preview)}
>
    {#if selected}
        <span class="row-selection"></span>
    {/if}
    <TabIcon {session} {tab} {pageId} size={model.iconSize} />
    {#if renaming}
        <RenameField initial={tab.displayTitle} placeholder={model.renamePlaceholder} onDone={onRenamed} />
    {:else}
        <span class="row-title">{tab.displayTitle}</span>
    {/if}
    <button
        class="row-close"
        aria-label={model.closeLabel}
        title={model.closeLabel}
        onclick={(event) => model.closeClick(event)}
    >
        <SymbolIcon name="xmark" size={12} />
    </button>
</div>
