<script lang="ts">
    import { untrack } from "svelte";

    import type { SettingsDestination, SettingsPageContent, SpaceState } from "@crest/contracts";

    import type { Session } from "../boot";
    import type { PreparedAnswer } from "../core/PreparedAnswer";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import SettingsGroup from "./SettingsGroup.svelte";
    import type { SettingsPageNavigator } from "./SettingsNavigation.svelte";
    import { SettingsPageModel } from "./SettingsPageModel.svelte";

    /**
     * A page of Settings the core describes, as the Mac's settings forms draw
     * one: its groups in the core's order, from the answer Settings asked for
     * before it showed the page, so it is whole from its first frame.
     */
    let {
        session,
        menus,
        navigation,
        shownSpace,
        destination,
        prepared,
    }: {
        session: Session;
        /** The window's menus, which a row's menu of options opens on. */
        menus: CoreMenuPresenter;
        /** The Settings tab's navigation, which a navigation row opens another page on. */
        navigation: SettingsPageNavigator;
        /** The Space the Settings tab belongs to, for surfaces that host an engine page. */
        shownSpace: SpaceState;
        destination: SettingsDestination;
        prepared: PreparedAnswer<SettingsPageContent> | null;
    } = $props();

    const page = new SettingsPageModel(
        untrack(() => session),
        untrack(() => destination),
        untrack(() => menus),
        untrack(() => navigation),
        () => shownSpace,
        untrack(() => prepared),
    );
</script>

{#each page.content?.sections ?? [] as section (section.section.tag)}
    <SettingsGroup {section} {page} />
{/each}
