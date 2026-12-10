<script lang="ts">
    import { untrack } from "svelte";

    import type { SpaceState } from "@crest/contracts";

    import type { PreparedAnswer } from "../core/PreparedAnswer";
    import type { Session } from "../Session";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import SettingsGroup from "./SettingsGroup.svelte";
    import type { SettingsPageNavigator } from "./SettingsNavigation.svelte";
    import { SettingsPageLinks } from "./SettingsPageLinks";
    import { SettingsPageModel, type SettingsPageQuestion } from "./SettingsPageModel.svelte";

    /**
     * A page of Settings the core describes, or a tab of a Space's page it
     * describes, as the Mac's settings forms draw one: its groups in the
     * core's order, from the answer Settings asked for before it showed the
     * page, so it is whole from its first frame. A settings link scrolls it
     * to its section or row, and each row's menu copies the row's link.
     */
    let {
        session,
        menus,
        navigation,
        space,
        question,
        prepared,
    }: {
        session: Session;
        /** The window's menus, which a row's menu of options opens on. */
        menus: CoreMenuPresenter;
        /** The Settings tab's navigation, which a navigation row opens another page on. */
        navigation: SettingsPageNavigator;
        /** The Space the page's surfaces draw for: the Space whose tab it is, else the one the Settings tab belongs to. */
        space: SpaceState;
        /** What the core is asked for the page. */
        question: SettingsPageQuestion;
        prepared: PreparedAnswer<SettingsPageQuestion> | null;
    } = $props();

    const page = new SettingsPageModel(
        untrack(() => session),
        untrack(() => question),
        untrack(() => menus),
        untrack(() => navigation),
        () => space,
        untrack(() => prepared),
    );
    const links = new SettingsPageLinks(
        untrack(() => session),
        page,
        untrack(() => menus),
        untrack(() => navigation),
        untrack(() => question),
    );
</script>

{#each page.content?.sections ?? [] as section (section.section.tag)}
    <div class="settings-section-place" {@attach links.section(section)}>
        <SettingsGroup {section} {page} {links} />
    </div>
{/each}
