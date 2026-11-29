<script lang="ts" module>
    import type { SpaceState } from "@crest/contracts";

    import type { Session } from "../boot";
    import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";

    /** What each of Settings' pages is given. */
    export interface PaneProps {
        readonly session: Session;
        /** The window's menus, which a page's own open on. */
        readonly menus: CoreMenuPresenter;
        readonly spaces: readonly SpaceState[];
        readonly shownSpace: SpaceState;
    }
</script>

<script lang="ts">
    import { SettingsDestination } from "@crest/contracts";

    import AboutPane from "./AboutPane.svelte";
    import { AdBlockingPane } from "./AdBlockingPane";
    import AdvancedPane from "./AdvancedPane.svelte";
    import AppearancePane from "./AppearancePane.svelte";
    import LinksPane from "./LinksPane.svelte";
    import PrivacyPane from "./PrivacyPane.svelte";
    import SearchPane from "./SearchPane.svelte";
    import ShortcutsPane from "./ShortcutsPane.svelte";

    /** The page Settings draws by hand for `destination`, one the core does not describe yet. */
    let { destination, onFlags, ...props }: PaneProps & { destination: SettingsDestination; onFlags?: () => void } =
        $props();
</script>

{#if destination === SettingsDestination.search}
    <SearchPane {...props} />
{:else if destination === SettingsDestination.lookAndFeel}
    <AppearancePane {...props} />
{:else if destination === SettingsDestination.links}
    <LinksPane {...props} />
{:else if destination === SettingsDestination.shortcuts}
    <ShortcutsPane session={props.session} menus={props.menus} />
{:else if destination === SettingsDestination.privacy}
    <PrivacyPane {...props} />
{:else if destination === SettingsDestination.adBlocking}
    <AdBlockingPane session={props.session} />
{:else if destination === SettingsDestination.advanced}
    <AdvancedPane {onFlags} />
{:else if destination === SettingsDestination.about}
    <AboutPane {...props} />
{/if}
