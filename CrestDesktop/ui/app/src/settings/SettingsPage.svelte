<script lang="ts">
    import { untrack } from "svelte";

    import type { SpaceState } from "@crest/contracts";

    import type { Session } from "../Session";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
    import SettingsForm from "./SettingsForm.svelte";
    import type { SettingsNavigation } from "./SettingsNavigation.svelte";
    import { type SettingsPageQuestion, WindowSettingsPage } from "./WindowSettingsPage.svelte";

    /**
     * A page of Settings the core describes, or a tab of a Space's page it
     * describes, as the Mac's settings forms draw one: its groups in the
     * core's order, from the answer Settings asked for before it showed the
     * page, so it is whole from its first frame.
     */
    let {
        session,
        menus,
        navigation,
        space,
        question,
    }: {
        session: Session;
        /** The window's menus, which a row's menu of options opens on. */
        menus: CoreMenuPresenter;
        /** The Settings tab's navigation, which a navigation row opens another page on. */
        navigation: SettingsNavigation;
        /** The Space the page's surfaces draw for: the Space whose tab it is, else the one the Settings tab belongs to. */
        space: SpaceState;
        /** What the core is asked for the page. */
        question: SettingsPageQuestion;
    } = $props();

    const page = new WindowSettingsPage(
        untrack(() => session),
        untrack(() => question),
        untrack(() => menus),
        untrack(() => navigation),
        () => space,
    );
</script>

<SettingsForm {page} />
