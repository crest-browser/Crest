<script lang="ts">
    import type { Snippet } from "svelte";

    import { BrowserCommand, type LayoutHeldButton } from "@crest/contracts";

    import type { LayoutPieces } from "../Layout/LayoutPieces.svelte";
    import SiteControlsAnchor from "../Layout/Pieces/SiteControlsAnchor.svelte";
    import AddressField from "./AddressField.svelte";

    let {
        pieces,
        held,
        asksForSite,
        renderHeld,
    }: {
        pieces: LayoutPieces;
        held: readonly LayoutHeldButton[];
        asksForSite: boolean;
        renderHeld: Snippet<[BrowserCommand]>;
    } = $props();

    const { session, space, page, shownTab: tab, address: model } = $derived(pieces);
</script>

<AddressField
    space={space.id}
    activate={() => model.activateAddress()}
    pageKeysActHere={pieces.keysActHere}
    displayAddress={model.displayAddress}
    route={model.displayRoute}
    oneLine={model.inlinesRoute}
    address={model.address}
    site={model.addressSite}
    tabs={space.tabs}
    icon={tab ? { session, tab, pageId: page?.id ?? null } : undefined}
    reader={model.reader}
    savePassword={model.savePassword?.label ?? null}
    reofferPassword={() => model.reofferPassword()}
    copyUrl={model.offersCopyUrl ? () => void model.copyUrl().catch(() => undefined) : undefined}
    secure={model.secure}
    resident={!!page}
    loading={model.loading}
    progress={model.progress}
    accent="var(--chrome-accent)"
    {held}
    {renderHeld}
/>
{#if asksForSite}
    <SiteControlsAnchor {pieces} command={BrowserCommand.showSiteControls} />
{/if}
