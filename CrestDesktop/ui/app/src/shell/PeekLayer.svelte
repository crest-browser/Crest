<script lang="ts" module>
    import type { TransitionConfig } from "svelte/transition";

    import { motion as tokens, springCurve } from "@crest/design";

    import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
    import type { Session } from "../boot";
    import { presence, reducesMotion, timed } from "../motion";
    import { useLinkPreferences } from "../settings/preferences.svelte";
    import type { Peek, PeekExit } from "./WindowPeek.svelte";

    export type { Peek, PeekExit };

    function snaps(appearance: WindowAppearance) {
        return reducesMotion() || appearance.current.peekOpenLength === 0;
    }

    function scrimEntrance(appearance: WindowAppearance) {
        return { pose: { opacity: 0 }, timing: snaps(appearance) ? { duration: 0 } : tokens.floatingPane };
    }

    function scrimExit(appearance: WindowAppearance, exit?: PeekExit) {
        const timing =
            (exit?.animates ?? true) && !snaps(appearance)
                ? { ...tokens.floatingPane, delay: (exit?.pickup ?? 0) / 1000 }
                : { duration: 0 };
        return { pose: { opacity: 0 }, timing };
    }

    // Keep a reversing card at its presented scale. The compositor samples the
    // same 120 Hz spring as BrowserTransientMotion while Svelte retains its DOM.
    const frameInterval = 1000 / 120;
    const stackAnimations = new WeakMap<Element, Animation>();
    function moveStack(
        node: Element,
        returning: boolean,
        appearance: WindowAppearance,
        exit?: PeekExit,
    ): TransitionConfig {
        const style = getComputedStyle(node);
        const from = returning ? (style.transform === "none" ? 1 : new DOMMatrixReadOnly(style.transform).a) : 0.08;
        const opacity = Number(style.opacity);
        stackAnimations.get(node)?.cancel();
        stackAnimations.delete(node);
        if (exit?.animates === false || snaps(appearance)) return { duration: 0 };
        const length = appearance.current.peekOpenLength;
        const duration = length * 2;
        // A newly presented stack picks up on the next native display sample.
        const delay = returning ? (exit?.pickup ?? 0) : frameInterval / 2;
        const spring = springCurve({ type: "spring", visualDuration: length / 1000, bounce: 0.16 });
        const to = returning ? 0.005 : 1;
        const count = Math.ceil(duration / frameInterval);
        const frames = Array.from({ length: count + 1 }, (_, i) => {
            const elapsed = (duration * i) / count;
            const scale = i === count ? to : Math.max(0.001, from + (to - from) * spring.position(elapsed / 1000));
            return {
                transform: `scale(${scale})`,
                opacity: returning ? Math.max(0, 1 - elapsed / (length * 0.92)) * opacity : 1,
            };
        });
        const animation = node.animate(frames, { duration, delay, fill: "both" });
        stackAnimations.set(node, animation);
        if (!returning) animation.onfinish = () => animation.cancel();
        return { duration, delay };
    }
    const stackEntrance = (node: Element, appearance: WindowAppearance) => moveStack(node, false, appearance);
    const stackExit = (node: Element, params: { readonly appearance: WindowAppearance; readonly exit?: PeekExit }) =>
        moveStack(node, true, params.appearance, params.exit);

    function sourceTitle(session: Session, peek: Peek): string {
        if (!peek.sourcePageId) return "Settings";
        const source = session.core.state.pages.get(peek.sourcePageId);
        return source?.live.title || source?.live.url || "page";
    }
</script>

<script lang="ts">
    import { PeekDestinationMenu, type SpaceState, SpaceWell } from "@crest/contracts";

    import { css } from "../branding";
    import { SpaceIdentityIcon } from "../spaces/SpaceIdentity";
    import SymbolIcon from "../SymbolIcon.svelte";
    import { coreState, useCoreVersion, useEngineVersion } from "../use-core";
    import type { CoreMenuPresenter } from "./ContextMenu/CoreMenuPresenter";
    import { pageContentId } from "./PageCard.svelte";

    /**
     * The Mac's Peek in its pointer arrangement: the Space's page area dimmed,
     * and over it, inset by 24, the action bar above a card holding the Peek's
     * page. The card grows out of where the link was, the middle of the page
     * area here since the page keeps where it was pressed to itself, and goes
     * back into it as it closes. Clicking outside the card closes it; Open In
     * keeps its page as a tab of the Space it came from, or of another Space
     * its menu, the core's (`PeekDestinationMenu`), names.
     */
    let {
        session,
        menus,
        peek,
        spaces,
        hidden,
        guestCommitted,
        painted,
        onClose,
        onEscape,
        onOpenIn,
        exit,
    }: {
        session: Session;
        /** The window's menus, which Open In's opens on. */
        menus: CoreMenuPresenter;
        peek: Peek;
        spaces: readonly SpaceState[];
        /** Whether the Peek waits unseen while the window shows another tab than its link's. */
        hidden: boolean;
        guestCommitted: boolean;
        painted: boolean;
        onClose: () => void;
        onEscape: () => void;
        onOpenIn: (spaceId: string) => void;
        /** How it goes, and what hears it gone. */
        exit?: PeekExit;
    } = $props();

    const links = useLinkPreferences(() => session);
    const space = $derived(spaces.find((candidate) => candidate.id === peek.spaceId) ?? null);
    const page = $derived(coreState(session).pages.get(peek.pageId));
    // The page shows once it has committed something, a moment after, as the Mac's reveal does.
    const framed = $derived((useEngineVersion(session), session.engine?.pages.get(peek.pageId)?.url));
    // The bar wears the Space's Background's first color, and the tone that reads over it.
    const tint = $derived(space?.settings.paint.wells[SpaceWell.background.slot] ?? null);
    // The Peek's page by its id alone, which is all that ends the Peek.
    const peekPageId = $derived(peek.pageId);
    $effect(() => {
        const pageId = peekPageId;
        return () => exit?.onComplete(pageId);
    });

    // The Peek's page, embedded once the engine has it and taking the keyboard as it comes.
    let content = $state<string | null>(null);
    let element = $state<HTMLEmbedElement | HTMLIFrameElement>();
    let loadedFrame = $state<HTMLIFrameElement>();
    let moving = $state(false);
    const live = $derived(page?.phase.name === "live");
    $effect(() => {
        const pageId = peekPageId;
        if (!(session.shell || session.guests) || !live || content) return;
        let current = true;
        void pageContentId(session, pageId).then((id) => {
            if (current && id) content = id;
        });
        return () => {
            current = false;
        };
    });
    $effect(() => {
        if (content && !hidden) return session.guests?.holdEscape(peekPageId, onEscape);
    });
    $effect(() => {
        if (content) element?.focus();
    });
    // Native gives a committed document two frames to display. The inner page
    // waits for contentful paint, or for its 1.5 s limit on documents with none.
    // A page that failed has its own thing to say, committed or not, as the
    // Mac's BrowserPeekUnlockedContent drops its loading cover for a failure.
    const guest = $derived(!!(session.shell || session.guests));
    let framesElapsed = $state(false);
    let paintWaitEnded = $state(false);
    let showStatus = $state(false);
    $effect(() => {
        if (!guestCommitted) return;
        const frames = setTimeout(() => {
            framesElapsed = true;
        }, 34);
        const limit = setTimeout(() => {
            paintWaitEnded = true;
        }, 1500);
        return () => {
            clearTimeout(frames);
            clearTimeout(limit);
        };
    });
    const canReveal = $derived(
        guest ? !!page?.live.failure || (framesElapsed && (painted || paintWaitEnded)) : !!page?.live.url,
    );
    $effect(() => {
        if (!guest || canReveal || page?.live.failure) return;
        const timer = setTimeout(() => {
            showStatus = true;
        }, 400);
        return () => clearTimeout(timer);
    });
    const host = $derived(URL.canParse(peek.url) ? new URL(peek.url).hostname : "");
    $effect(() => {
        const embed = element;
        if (!embed || !canReveal || (embed instanceof HTMLIFrameElement && loadedFrame !== embed)) return;
        const { duration, css: easing } = timed({ duration: 0.12, ease: "easeOut" });
        const reveal = embed.animate([{ opacity: 0 }, { opacity: 1 }], {
            duration: reducesMotion() ? 0 : duration,
            delay: guest || reducesMotion() ? 0 : 34,
            easing,
            fill: "both",
        });
        return () => reveal.cancel();
    });
</script>

<div class={`peek-layer${hidden ? " hidden" : ""}`} inert={hidden} aria-hidden={hidden || undefined}>
    <!-- svelte-ignore a11y_click_events_have_key_events, a11y_no_static_element_interactions -->
    <div
        class="peek-scrim"
        style:background={links.current?.dimsPageBehindPeek === false ? "transparent" : undefined}
        aria-hidden="true"
        onclick={onClose}
        in:presence={scrimEntrance(session.appearance)}
        out:presence={scrimExit(session.appearance, exit)}
    ></div>
    <div
        class="peek-stack"
        role="dialog"
        aria-label={`Peek from ${(useCoreVersion(session), sourceTitle(session, peek))}`}
        style:--peek-share={session.appearance.current.peekSize}
        onintrostart={() => {
            moving = true;
        }}
        onintroend={() => {
            moving = false;
        }}
        onoutrostart={() => {
            moving = true;
        }}
        onoutroend={() => {
            moving = false;
        }}
        in:stackEntrance={session.appearance}
        out:stackExit={{ appearance: session.appearance, exit }}
    >
        <div class="peek-bar">
            <button class="peek-close" aria-label="Close Peek" title="Close Peek (Esc or Ctrl+W)" onclick={onClose}>
                <SymbolIcon name="xmark" size={18} strokeWidth={2.4} />
            </button>
            <div
                class={`peek-destination${tint?.textTone.readsLight ? " reads-light" : ""}`}
                style:--peek-tint={tint ? css(tint.picked.colors[0]) : undefined}
            >
                <button
                    class="peek-open-in"
                    aria-label="Open In…"
                    {...{ "aria-description": space?.settings.name ?? "Space" }}
                    title={`Open in ${space?.settings.name ?? "Space"}`}
                    onclick={() => onOpenIn(peek.spaceId)}
                >
                    {#if space}
                        <SpaceIdentityIcon
                            symbol={space.settings.symbol}
                            branding={space.settings.look}
                            paint={space.settings.paint}
                            size={22}
                        />
                    {:else}
                        <SymbolIcon name="square.grid.2x2" size={18} />
                    {/if}
                    <span>Open In…</span>
                </button>
                <span class="peek-destination-separator" aria-hidden="true"></span>
                <button
                    class="peek-destination-menu"
                    aria-label="Choose Destination Space"
                    {...{ "aria-description": space?.settings.name ?? "Space" }}
                    title="Open in another Space"
                    onclick={(event) =>
                        menus.openBelow(event.currentTarget, PeekDestinationMenu({ workspaceId: session.workspaceId }))}
                >
                    <SymbolIcon name="chevron.down" size={13} strokeWidth={2.6} />
                </button>
            </div>
        </div>
        <div class="peek-card">
            {#if guest}
                <div class="peek-loading">
                    {#if !canReveal && showStatus && !page?.live.failure}
                        <div class="peek-loading-status" role="status">
                            <span class="peek-spinner" aria-hidden="true"></span>
                            {host ? `Opening ${host}…` : "Opening page…"}
                        </div>
                    {/if}
                </div>
            {/if}
            {#if content}
                <embed
                    bind:this={element}
                    class="page-frame"
                    type="application/x-chromium-surface-embed"
                    data-content-id={content}
                    data-live-resize={moving ? "" : undefined}
                    tabindex={-1}
                />
            {:else if !session.shell && framed}
                {#key framed}
                    <iframe
                        bind:this={element}
                        class="page-frame"
                        sandbox="allow-forms allow-scripts"
                        src={framed}
                        title="Peek"
                        onload={(event) => {
                            if (event.currentTarget instanceof HTMLIFrameElement) loadedFrame = event.currentTarget;
                        }}
                    ></iframe>
                {/key}
            {/if}
        </div>
    </div>
</div>
