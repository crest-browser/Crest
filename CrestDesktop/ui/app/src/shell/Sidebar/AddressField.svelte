<script lang="ts">
    import { type AddressLines, SidebarChromeLabel, SidebarLabel } from "@crest/contracts";

    import { PaletteMorph } from "../../palette/PaletteMorph.svelte";
    import SymbolIcon from "../../SymbolIcon.svelte";
    import type { ReaderModeControl } from "../ReaderMode/ReaderModeControl";
    import { AddressSecurityButton, SiteControlTrigger } from "../SiteControl";
    import AddressSwap from "./AddressSwap.svelte";
    import type { AddressSiteSummary } from "./PageAddressModel.svelte";

    /**
     * The shown tab's address, which opens the command palette to edit it, as
     * the Mac's sidebar address field does; typing an address happens there.
     * The site shows centred over the rest of its address. A live site puts its
     * lock in the leading slot and Site Controls in the trailing one; a tab
     * holding a page without one shows the lock or the search glyph instead.
     * While the page loads, the Space's accent fills the field from its leading
     * edge, the window's only loading indicator. Showing another Space, its
     * parts pop out and the new Space's pop in, as the Mac's BrowserAddressSwap.
     */
    let {
        space,
        address,
        displayAddress,
        route,
        oneLine,
        site,
        reader = null,
        secure,
        resident,
        loading,
        accent,
        focused = true,
        activate,
    }: {
        /** The Space the field shows, whose change swaps its parts. */
        space: string;
        address: string;
        displayAddress: AddressLines | null;
        /** The address's path as the device's address display shows it, or null. */
        route: string | null;
        /** Whether the path stands beside the site rather than under it. */
        oneLine: boolean;
        site: AddressSiteSummary | null;
        reader?: ReaderModeControl | null;
        secure: boolean;
        /** Whether the shown tab holds a page, which an address alone does not make it. */
        resident: boolean;
        loading: boolean;
        accent: string;
        focused?: boolean;
        activate?: () => void;
    } = $props();

    const morph = PaletteMorph.withinWindow();
    // A Space showing only the prompt swaps nothing with another that does.
    const swap = $derived(address ? space : null);
    const readerState = $derived(reader?.state);
</script>

<!-- The field fades out while the palette that grew out of it is open, keeping its place. -->
<div
    class={`address-field${focused && morph?.handedOff ? " handed-off" : ""}${loading ? " loading" : ""}${oneLine ? " one-line" : ""}`}
    style:--field-accent={accent}
>
    <span class="address-progress" aria-hidden="true"></span>
    <AddressSwap {swap} shows={!!site || (resident && !!address)}>
        {#if site?.connection}
            <AddressSecurityButton connection={site.connection} onReview={site.reviewCertificate} />
        {:else}
            <span class="address-glyph" aria-hidden="true">
                <SymbolIcon name={secure ? "lock.fill" : "magnifyingglass"} size={10} strokeWidth={2.5} />
            </span>
        {/if}
    </AddressSwap>
    <button
        type="button"
        class="address-summary"
        aria-label={SidebarChromeLabel.addressAndSearch.text}
        {...{ "aria-description": address ?? undefined }}
        aria-haspopup="dialog"
        aria-busy={loading || undefined}
        onclick={activate}
    >
        <AddressSwap {swap} shows>
            <span class={`address-domain${address ? "" : " placeholder"}`}>
                {displayAddress?.domain ?? SidebarLabel.addressPrompt.text}
            </span>
            {#if route}
                <span class="address-route">{route}</span>
            {/if}
        </AddressSwap>
    </button>
    <AddressSwap {swap} shows={readerState?.canToggle ?? false}>
        {#if reader && readerState}
            <button
                type="button"
                class="address-reader"
                aria-label={readerState.actionTitle}
                aria-pressed={readerState.isActive}
                title={readerState.actionTitle}
                onclick={() => reader.toggle()}
            >
                <SymbolIcon name={readerState.symbol} size={14} />
            </button>
        {/if}
    </AddressSwap>
    <AddressSwap {swap} shows={!!site}>
        {#if site}
            <SiteControlTrigger open={site.open} notice={site.notice} waiting={site.waiting} controls={site.controls} />
        {/if}
    </AddressSwap>
</div>
