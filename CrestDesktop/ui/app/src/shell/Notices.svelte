<script lang="ts">
    import { UnavailableFeatureNotice } from "@crest/contracts";
    import type { CrestCore, ShellTransport } from "@crest/core-client";
    import { motion as tokens } from "@crest/design";

    import { presence, type Timing } from "../motion";
    import { noticeDuration, notices, type WindowNotice } from "../notices";
    import SymbolIcon from "../SymbolIcon.svelte";

    /**
     * The window's notices, as the Mac's BrowserNoticeLayer shows them: one at a
     * time in the top trailing corner of the page, a newer one replacing one
     * still showing, each going by itself once it has been up long enough to
     * read.
     */
    let { shell, core }: { shell: Pick<ShellTransport, "onNotice" | "onUnavailable"> | null; core: CrestCore } =
        $props();

    let notice = $state<(WindowNotice & { readonly id: number }) | null>(null);
    let next = 0;

    $effect(() => {
        const show = (shown: WindowNotice) => {
            notice = { ...shown, id: ++next };
        };
        const stop = notices.subscribe((event) => {
            if ("shows" in event) show(event.shows);
            else if (notice?.key === event.dismisses) notice = null;
        });
        const transport = shell;
        if (!transport) return stop;
        transport.onNotice = (message, kind) =>
            show({ message, symbol: kind === "link" ? "link" : "checkmark.circle.fill" });
        // The core names the feature the shell numbers, and has general words for a number it does not know.
        transport.onUnavailable = (feature) =>
            void core
                .query(UnavailableFeatureNotice({ feature }))
                .then(({ notice: unavailable }) => show({ message: unavailable.text, symbol: unavailable.symbol }));
        return () => {
            stop();
            transport.onNotice = undefined;
            transport.onUnavailable = undefined;
        };
    });

    /**
     * The Mac's `.move(edge: .top)` with the fade: the notice, its inset from the top included, slides in from
     * above the area's top edge and goes back up past it.
     */
    const fromTop = (node: Element, timing: Timing) => {
        const element = node as HTMLElement;
        const travel = element.offsetHeight + (element.parentElement?.offsetTop ?? 0) + element.offsetTop;
        return presence(node, { pose: { opacity: 0, y: -travel }, timing });
    };

    $effect(() => {
        const shown = notice;
        if (!shown) return;
        const timer = setTimeout(() => {
            if (notice?.id === shown.id) notice = null;
        }, noticeDuration(shown.message));
        return () => clearTimeout(timer);
    });
</script>

<div class="notices" role="status" aria-live="polite">
    {#each notice ? [notice] : [] as shown (shown.id)}
        <div class="notice" in:fromTop={tokens.feedbackPresentation} out:fromTop={tokens.dismissal}>
            <SymbolIcon name={shown.symbol} size={15} />
            <span aria-label={shown.accessibilityLabel}>{shown.message}</span>
        </div>
    {/each}
</div>
