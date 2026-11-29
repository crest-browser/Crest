<script lang="ts" module>
    import type { SpaceState } from "@crest/contracts";

    /** The tabs of a Space's page, which a Settings tab keeps as its selection moves between Spaces. */
    export type SpacePageTab = "appearance" | "browsing" | "privacy" | "extensions";

    /**
     * BrowserSpaceOrderActions: the Spaces' order with `spaceId` moved one place
     * by `step`, or null where it can't go. A group moves whole among the
     * groups; a Sub-Space moves within its group, never before its primary.
     */
    export function movedOrder(spaces: readonly SpaceState[], spaceId: string, step: number): string[] | null {
        const groups: string[][] = [];
        for (const candidate of spaces) {
            const primaryId = candidate.membership?.primaryId;
            const group =
                primaryId && primaryId !== candidate.id
                    ? groups.find((members) => members[0] === primaryId)
                    : undefined;
            if (group) group.push(candidate.id);
            else groups.push([candidate.id]);
        }
        const group = groups.findIndex((members) => members.includes(spaceId));
        if (group < 0) return null;
        const member = groups[group].indexOf(spaceId);
        if (member > 0) {
            const target = member + step;
            if (target <= 0 || target >= groups[group].length) return null;
            [groups[group][member], groups[group][target]] = [groups[group][target], groups[group][member]];
        } else {
            const target = group + step;
            if (target < 0 || target >= groups.length) return null;
            [groups[group], groups[target]] = [groups[target], groups[group]];
        }
        return groups.flat();
    }
</script>

<script lang="ts">
    import {
        type LookChoices,
        SetSpaceIdentity,
        SettingsSpaceTab,
        SpaceGroupCrestMenu,
        SpaceMenuAction,
        SpaceMenuChoice,
        SpacePageMenu,
    } from "@crest/contracts";

    import type { Session } from "../boot";
    import type { PreparedAnswer } from "../core/PreparedAnswer";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import { failureMessages, isAuthenticating, isLocked, unlockSpace, useAccessFailure } from "../spaces/space-access";
    import { SpaceIdentityIcon } from "../spaces/SpaceIdentity";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { useCoreVersion } from "../use-core";
    import { Group, keptScroll, Segmented } from "./controls";
    import SpacePrivacySections from "./privacy.svelte";
    import type { SettingsPageNavigator } from "./SettingsNavigation.svelte";
    import SettingsPage from "./SettingsPage.svelte";
    import { SettingsPageModel, type SettingsPageQuestion } from "./SettingsPageModel.svelte";
    import { SpaceAppearance } from "./SpaceAppearance";
    import { WindowSettings } from "./WindowSettings";

    /**
     * The Mac's BrowserSettingsSpacePage, as far as Windows has built it: the
     * Space's icon and name, which edits in place, and its actions menu, the
     * core's (`SpacePageMenu`), over its tabs: Appearance, its look (Edit
     * Space… opens it); Browsing, how it searches, archives and shares pinned
     * tabs, and Privacy, its lock and what it keeps, both as the core
     * describes them (`SettingsSpaceTabContent`), Privacy followed by the
     * site permissions, website data and clearing still drawn here; and
     * Extensions. What the menu's rows ask first, the window asks
     * (`SpaceQuestions`).
     */
    let {
        session,
        menus,
        space,
        spaces,
        tab,
        preparedLook,
        preparedTab,
        navigation,
        onTab,
        onOpenSpace,
        scrolls,
        tabs,
    }: {
        session: Session;
        /** The window's menus, which the page's, and its crests', open on. */
        menus: CoreMenuPresenter;
        space: SpaceState;
        spaces: readonly SpaceState[];
        tab: SpacePageTab;
        /** What the core answered for the Appearance tab's look before the tab showed, if it did. */
        preparedLook: PreparedAnswer<LookChoices> | null;
        /** What the core answered for the Browsing or Privacy tab before the tab showed, if it did. */
        preparedTab: PreparedAnswer<SettingsPageQuestion> | null;
        /** The Settings tab's navigation, which a row of a described tab opens another page on. */
        navigation: SettingsPageNavigator;
        onTab: (tab: SpacePageTab) => void;
        /** Shows another Space's page in this Settings tab, as a crest of the group row does. */
        onOpenSpace: (spaceId: string) => void;
        /** Where each of the Settings tab's pages was scrolled. */
        scrolls: Map<string, number>;
        /** The tabs a Space's page offers on this device, as the core's catalog lists them. */
        tabs: readonly SettingsSpaceTab[];
    } = $props();

    let name = $state.raw<{ spaceId: string; draft: string } | null>(null);
    // The Space the page shows, by its id alone, which its name field's rename follows.
    const spaceId = $derived(space.id);
    const rename = $derived(WindowSettings.of(session)?.rename);
    const isPrivate = $derived.by(
        () => (
            useCoreVersion(session),
            session.core.state.workspaces.get(session.workspaceId)?.kind.isPrivate ?? false
        ),
    );
    const draft = $derived.by(() => {
        const editing = name;
        return editing?.spaceId === space.id ? editing.draft : space.settings.name;
    });
    const locked = $derived.by(() => (useCoreVersion(session), isLocked(session.core, space)));
    const authenticating = $derived.by(() => (useCoreVersion(session), isAuthenticating(session.core, space.id)));
    const anyAuthenticating = $derived.by(() => (useCoreVersion(session), isAuthenticating(session.core)));
    const primaryId = $derived(space.membership?.primaryId ?? space.id);
    const members = $derived(
        spaces.filter((candidate) => candidate.id === primaryId || candidate.membership?.primaryId === primaryId),
    );
    const last = $derived(members.at(-1) ?? space);
    const offersAnother = $derived.by(
        () => (
            useCoreVersion(session),
            !isPrivate &&
                !(
                    session.core.state.workspaces
                        .get(session.workspaceId)
                        ?.spaceDeletions.some((entry) => entry.spaceId === last.id) ?? false
                )
        ),
    );
    const commitName = (): void => {
        if (!name || name.spaceId !== space.id) return;
        const next = name.draft.trim();
        name = null;
        if (next === space.settings.name) return;
        void session.core
            .send(
                SetSpaceIdentity({
                    workspaceId: session.workspaceId,
                    spaceId: space.id,
                    name: next,
                    symbol: space.settings.symbol,
                    accent: space.settings.accent,
                }),
            )
            .catch(() => {});
    };
</script>

<!--
  BrowserSpaceGroupCrestRow: the Spaces of the group the page edits, as a
  row of crests between the header and the tabs. Choosing a crest opens that
  Space's page, + starts another Sub-Space, and each crest's menu moves it
  within the group (a Sub-Space), moves it to another group, separates it or
  deletes it. A Space on its own shows its one crest and +, which is how its
  first Sub-Space starts, so the row never comes or goes. The Mac's crests
  also drag; here the menu moves them.
-->
{#snippet groupCrestRow()}
    <div class="settings-group-crests" role="group" aria-label="Sub-Spaces" data-testid="space-group-crests">
        <div class="settings-group-well">
            {#each members as member (member.id)}
                <button
                    type="button"
                    class={`settings-group-crest${member.id === space.id ? " selected" : ""}`}
                    title={member.settings.name}
                    aria-label={member.settings.name}
                    aria-current={member.id === space.id || undefined}
                    data-testid={`space-group-crest-${member.id}`}
                    onclick={() => onOpenSpace(member.id)}
                    oncontextmenu={(event) =>
                        menus.openAt(
                            event,
                            SpaceGroupCrestMenu({
                                workspaceId: session.workspaceId,
                                windowId: session.windowId,
                                spaceId: member.id,
                            }),
                        )}
                >
                    <SpaceIdentityIcon
                        symbol={member.settings.symbol}
                        branding={member.settings.look}
                        paint={member.settings.paint}
                        size={20}
                    />
                </button>
            {/each}
        </div>
        <button
            type="button"
            class="settings-group-add"
            title="New Sub-Space"
            aria-label="New Sub-Space"
            data-testid="space-group-add-sub-space"
            disabled={!offersAnother}
            onclick={() =>
                menus.choose(
                    SpaceMenuChoice({
                        workspaceId: session.workspaceId,
                        spaceId: last.id,
                        action: SpaceMenuAction.newSubSpace,
                    }),
                )}
        >
            <SymbolIcon name="plus" size={13} />
        </button>
    </div>
{/snippet}

<!--
  BrowserSettingsPrivateSpaceAccessSection: a locked Space's page holds only
  the Space and Unlock, under "Locked", until Windows Hello unlocks it.
-->
{#snippet lockedSpaceSection()}
    {@const failure = useAccessFailure(space.id)}
    <div class="settings-scroll">
        <div class="settings-column">
            <Group
                title="Locked"
                footer={failure ? failureMessages[failure] : "Unlock this Space to see its settings."}
            >
                <div class="settings-row settings-locked-row" data-testid="settings-private-space-lock">
                    <SpaceIdentityIcon
                        symbol={space.settings.symbol}
                        branding={space.settings.look}
                        paint={space.settings.paint}
                        size={20}
                    />
                    <span class="settings-row-title">{space.settings.name}</span>
                    <span class="settings-spacer"></span>
                    <button
                        type="button"
                        class="settings-unlock"
                        disabled={anyAuthenticating}
                        aria-label={authenticating ? "Authenticating…" : `Unlock ${space.settings.name}`}
                        data-testid="settings-unlock-space"
                        onclick={() => void unlockSpace(session, space)}
                    >
                        <SymbolIcon name="lock.open.fill" size={12} />
                        Unlock
                    </button>
                </div>
            </Group>
        </div>
    </div>
{/snippet}

<header class="settings-page-header space">
    <SpaceIdentityIcon
        symbol={space.settings.symbol}
        branding={space.settings.look}
        paint={space.settings.paint}
        size={26}
    />
    <input
        {@attach rename?.field(spaceId)}
        class="settings-space-name"
        value={draft}
        aria-label="Space name"
        placeholder="Untitled Space"
        oninput={(event) => (name = { spaceId: space.id, draft: event.currentTarget.value })}
        onfocusout={commitName}
        onkeydown={(event) => {
            if (event.key === "Enter") event.currentTarget.blur();
            if (event.key === "Escape") name = null;
        }}
    />
    <button
        type="button"
        class="settings-space-menu"
        aria-label="Space actions"
        title="Space actions"
        data-testid="space-settings-menu"
        onclick={(event) =>
            menus.openBelow(
                event.currentTarget,
                SpacePageMenu({ workspaceId: session.workspaceId, windowId: session.windowId, spaceId: space.id }),
                4,
            )}
    >
        <SymbolIcon name="ellipsis.circle" size={16} />
    </button>
</header>
{#if !isPrivate}
    {@render groupCrestRow()}
{/if}
<!-- A locked Space shows its settings only once it's unlocked, as the Mac's page does. -->
{#if locked}
    {@render lockedSpaceSection()}
{:else}
    <div class="settings-space-tabs">
        <Segmented
            label="Space settings"
            value={tab}
            onChange={onTab}
            choices={tabs.map((spaceTab) => ({ value: spaceTab.name as SpacePageTab, label: spaceTab.title }))}
        />
    </div>
    {#key `${space.id}:${tab}`}
        <div class="settings-scroll" {...keptScroll(scrolls, `${space.id}:${tab}`)}>
            <div class={`settings-column${tab === "appearance" ? " wide" : ""}`}>
                {#if tab === "appearance"}
                    {#key space.id}
                        <SpaceAppearance {session} {space} prepared={preparedLook} />
                    {/key}
                {:else if tab === "browsing"}
                    <SettingsPage
                        {session}
                        {menus}
                        {navigation}
                        {space}
                        question={SettingsPageModel.spaceTabQuestion(session, SettingsSpaceTab.browsing, space.id)}
                        prepared={preparedTab}
                    />
                {:else if tab === "privacy"}
                    <SettingsPage
                        {session}
                        {menus}
                        {navigation}
                        {space}
                        question={SettingsPageModel.spaceTabQuestion(session, SettingsSpaceTab.privacy, space.id)}
                        prepared={preparedTab}
                    />
                    <SpacePrivacySections {session} {menus} {space} {spaces} />
                {:else}
                    <SettingsPage
                        {session}
                        {menus}
                        {navigation}
                        {space}
                        question={SettingsPageModel.spaceTabQuestion(session, SettingsSpaceTab.extensions, space.id)}
                        prepared={preparedTab}
                    />
                {/if}
            </div>
        </div>
    {/key}
{/if}
