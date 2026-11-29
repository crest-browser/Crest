<script lang="ts">
    import type { SettingsRow } from "@crest/contracts";

    import type { LinkRoutes } from "./LinkRoutes";
    import LinkRoutingSection from "./LinkRoutingSection.svelte";

    /** Links' routes, which the core leaves to the platform (`SettingsSurface.linkRoutes`), inside the Routing group. */
    let { routes }: { row: SettingsRow; routes: LinkRoutes } = $props();
</script>

<LinkRoutingSection
    session={routes.session}
    routes={routes.current}
    spaces={routes.spaces}
    spaceId={routes.newRouteSpaceId}
/>
