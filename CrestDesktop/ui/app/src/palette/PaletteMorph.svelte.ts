import { getContext, setContext } from "svelte";

import { motion as tokens, SpringMotion } from "@crest/design";

import { PresentationPickup } from "../animation/PresentationPickup";
import type { WindowAppearance } from "../appearance/WindowAppearance.svelte";
import { PaletteListView } from "./CommandPalette/PaletteListView";

// #region Types

/** The parts of an overlay palette the morph moves. */
export interface PaletteParts {
    readonly scrim: HTMLElement;
    /** The card, which lays its contents out at rest. */
    readonly card: HTMLElement;
    readonly glass: HTMLElement;
    /** What clips the contents to the frame. */
    readonly reveal: HTMLElement;
    readonly contents: HTMLElement;
}

interface PaletteMorphTiming {
    readonly frame: ReturnType<typeof SpringMotion.easing>;
    readonly scrim: ReturnType<typeof SpringMotion.easing>;
    readonly reveal: number;
    readonly trailing: number;
}

interface PaletteMorphAppearance {
    readonly scrim: string;
    readonly glass: { readonly opacity: string; readonly transform: string };
    readonly reveal: { readonly transform: string; readonly clipPath: string; readonly hasClip: boolean };
    readonly contents: { readonly opacity: string; readonly transform: string };
}

// #endregion

/**
 * The overlay palette growing out of the sidebar's address field and
 * shrinking back into it, as the Mac's BrowserCommandSurfaceMorph paces it.
 * The card's frame and corners move from the field's to its own on the
 * sidebar's morph. Its glass takes over from the field as the frame leaves
 * it. Its contents keep their resting layout and show through the frame from
 * the top as it settles, fading in from a little under full size. Closing
 * runs the other way: the contents clear first, and the glass hands back to
 * the field as the frame lands on it. Where no field is on screen, the card
 * comes and goes where it rests; under Reduce Motion it does so at once.
 *
 * The glass and its blur travel together. The contents keep their resting
 * layout behind a clip that follows the frame.
 */
export class PaletteMorph {
    // #region Static Variables

    private static readonly context = Symbol();
    private static readonly contentScale = 0.97;

    // #endregion

    // #region Variables

    private readonly appearance: WindowAppearance;

    /** Whether the window's overlay is taking over Start Page blur. */
    public overlayPresent = $state(false);

    /** Whether the address field has handed its drawing off to the overlay. */
    public handedOff = $state(false);

    /** The size of the overlay's containing area. */
    public size = $state.raw({ width: 0, height: 0 });

    /** Where a top address field anchors a dropped palette. */
    public drop = $state.raw<{ left: number; top: number; width: number; radius: string; results: number } | null>(
        null,
    );

    // #endregion

    // #region Constructors

    /** Uses the window's motion settings and makes its handoff available to child fields. */
    public constructor(appearance: WindowAppearance) {
        this.appearance = appearance;
        setContext(PaletteMorph.context, this);
    }

    // #endregion

    // #region Actions - Measuring

    /** The morph of the containing window. */
    public static withinWindow(): PaletteMorph | undefined {
        return getContext(PaletteMorph.context);
    }

    /** Keeps the area and top address geometry current until the overlay unmounts. */
    public measure(area: HTMLDivElement): () => void {
        const field = this.pageAddressField();
        const measure = (): void => {
            if (field) {
                const box = field.getBoundingClientRect();
                const areaBox = area.getBoundingClientRect();
                const margin = 8;
                const wanted = Math.max(box.width, 440);
                const rtl = field.matches(":dir(rtl)");
                const leading =
                    wanted >= innerWidth - margin * 2
                        ? margin
                        : Math.max(margin, rtl ? innerWidth - box.right : box.left);
                const width = Math.max(0, Math.min(wanted, innerWidth - leading - margin));
                this.drop = {
                    left: (rtl ? innerWidth - leading - width : leading) - areaBox.left,
                    top: box.top - areaBox.top,
                    width,
                    radius: getComputedStyle(field).borderTopLeftRadius,
                    results: Math.max(
                        0,
                        Math.min(PaletteListView.metrics.maximumResultAreaHeight, innerHeight - box.top - margin - 37),
                    ),
                };
            }
            this.size = { width: area.clientWidth, height: area.clientHeight };
        };
        measure();
        const observer = new ResizeObserver(measure);
        observer.observe(area);
        if (field) observer.observe(field);
        return () => {
            observer.disconnect();
            this.drop = null;
            this.size = { width: 0, height: 0 };
        };
    }

    // #endregion

    // #region Actions - Motion

    private reducesMotion(): boolean {
        return matchMedia("(prefers-reduced-motion: reduce)").matches;
    }

    /** The visible field that hands its frame to the palette, including the focused card of a split. */
    private visibleField(selector: string): HTMLElement | null {
        const field = document.querySelector<HTMLElement>(selector);
        const box = field?.getBoundingClientRect();
        return field &&
            box &&
            box.width > 0 &&
            box.right > 0 &&
            box.left < innerWidth &&
            box.bottom > 0 &&
            box.top < innerHeight
            ? field
            : null;
    }

    /** Finds the shown split or top address field. */
    private pageAddressField(): HTMLElement | null {
        return (
            this.visibleField(
                ".space-content-page:not([inert]) .page-column.focused .split-address-toolbar .address-field",
            ) ?? this.visibleField(".page-address-toolbar:not(.split-address-toolbar):not([inert]) .address-field")
        );
    }

    private addressField(): HTMLElement | null {
        return this.pageAddressField() ?? this.visibleField(".sidebar-slot:not(.collapsed) .address-field");
    }

    /** The pace of each part, as BrowserCommandSurfaceMorph's. */
    private paces(): PaletteMorphTiming {
        const frame = SpringMotion.easing(tokens.sidebarMorph);
        // The scrim stops once within a hundredth of its own fade, which no one
        // sees, rather than redrawing the whole window for the spring's last tail.
        const scrim = SpringMotion.easing(tokens.sidebarMorph, 0.01);
        const reveal = tokens.contentReveal.duration * 1000;
        // The trailing fade finishes as the frame visually settles.
        const trailing = tokens.sidebarMorph.visualDuration * 1000 - reveal;
        return { frame, scrim, reveal, trailing };
    }

    /** The transform that puts the card's glass on `field`, from its place at rest. */
    private glassOn(field: DOMRect, card: DOMRect): string {
        return `translate(${field.left - card.left}px, ${field.top - card.top}px) scale(${field.width / card.width}, ${field.height / card.height})`;
    }

    /**
     * Where the contents stand while the frame is `field`'s, as the Mac's sit in
     * the morphing frame: from its top edge, centred across it.
     */
    private contentsOn(field: DOMRect, card: DOMRect): string {
        return `translate(${field.left + field.width / 2 - (card.left + card.width / 2)}px, ${field.top - card.top}px)`;
    }

    /** The clip that shows the contents, standing there, only within `field`'s frame and corners. */
    private clipTo(field: DOMRect, card: DOMRect, radius: number): string {
        const side = (card.width - field.width) / 2;
        return `inset(0px ${side}px ${card.height - field.height}px ${side}px round ${radius}px)`;
    }

    private fullClip(card: HTMLElement): string {
        return `inset(0px round ${getComputedStyle(card).borderTopLeftRadius})`;
    }

    private appearanceSnapshot(parts: PaletteParts): PaletteMorphAppearance {
        const style = (element: HTMLElement): CSSStyleDeclaration => getComputedStyle(element);
        const clip = parts.reveal.computedStyleMap().get("clip-path");
        return {
            scrim: style(parts.scrim).opacity,
            glass: { opacity: style(parts.glass).opacity, transform: style(parts.glass).transform },
            reveal: {
                transform: style(parts.reveal).transform,
                clipPath: style(parts.reveal).clipPath,
                hasClip: !(clip instanceof CSSKeywordValue),
            },
            contents: { opacity: style(parts.contents).opacity, transform: style(parts.contents).transform },
        };
    }

    private cancelMorph(parts: PaletteParts): void {
        for (const layer of [parts.glass, parts.reveal, parts.contents, parts.scrim]) {
            for (const animation of layer.getAnimations()) animation.cancel();
        }
    }

    /**
     * Brings a palette in, its card laid out where it rests. Answers when its
     * glass has settled; the field it grew out of stays handed off until the
     * palette leaves.
     */
    public openPalette(parts: PaletteParts, reversing: boolean): Promise<void> {
        // The scrim waits unseen until its card is laid out, and comes in with it.
        const now = reversing ? this.appearanceSnapshot(parts) : null;
        if (reversing) this.cancelMorph(parts);
        parts.card.style.removeProperty("visibility");
        parts.contents.style.removeProperty("visibility");
        parts.scrim.style.removeProperty("opacity");
        const field = this.addressField();
        const animates = !this.reducesMotion() && this.appearance.current.address.animatesIntoCommandPalette;
        const handoff = parts.card.classList.contains("dropping")
            ? PresentationPickup.dropdown
            : PresentationPickup.palette;
        const pickup = reversing ? 0 : handoff;
        const { frame, scrim, reveal, trailing } = this.paces();
        if (field) {
            field.style.setProperty("--palette-handoff-fade", animates ? `${reveal}ms` : "0ms");
            field.style.setProperty("--palette-field-leave", animates ? `${pickup}ms` : "0ms");
            field.style.setProperty("--palette-field-return", animates ? `${handoff + trailing}ms` : "0ms");
            this.handedOff = true;
        }
        if (!animates) return Promise.resolve();
        const card = parts.card.getBoundingClientRect();
        const runs: Animation[] = [];
        const run = (element: HTMLElement, keyframes: Keyframe[], timing: KeyframeAnimationOptions): Animation => {
            const animation = element.animate(keyframes, {
                fill: "backwards",
                ...timing,
                delay: pickup + Number(timing.delay ?? 0),
            });
            runs.push(animation);
            return animation;
        };
        run(parts.scrim, [{ opacity: now?.scrim ?? 0 }, { opacity: 1 }], {
            duration: scrim.duration,
            easing: scrim.easing,
        });
        if (field) {
            const from = field.getBoundingClientRect();
            const radius = parseFloat(getComputedStyle(field).borderTopLeftRadius) || 0;
            run(parts.glass, [{ transform: now?.glass.transform ?? this.glassOn(from, card) }, { transform: "none" }], {
                duration: frame.duration,
                easing: frame.easing,
            });
            run(
                parts.reveal,
                [
                    {
                        transform: now?.reveal.transform ?? this.contentsOn(from, card),
                        clipPath: now?.reveal.clipPath ?? this.clipTo(from, card, radius),
                    },
                    { transform: "none", clipPath: this.fullClip(parts.card) },
                ],
                { duration: frame.duration, easing: frame.easing },
            );
        }
        // The glass takes over from the field as the frame leaves it.
        run(parts.glass, [{ opacity: now?.glass.opacity ?? 0 }, { opacity: 1 }], {
            duration: reveal,
            easing: "ease-out",
        });
        run(
            parts.contents,
            [
                now?.contents ?? { opacity: 0, transform: `scale(${PaletteMorph.contentScale})` },
                { opacity: 1, transform: "none" },
            ],
            { duration: reveal, delay: now ? 0 : trailing, easing: "ease-out" },
        );
        return Promise.all(runs.map((animation) => animation.finished)).then(
            () => undefined,
            () => undefined,
        );
    }

    /** Takes a palette away, shrinking it back into the field where one is on screen. Answers once it has gone. */
    public closePalette(parts: PaletteParts): Promise<void> {
        // The field comes back as the frame lands on it: its own transition waits out the frame's travel.
        this.handedOff = false;
        if (this.reducesMotion() || !this.appearance.current.address.animatesIntoCommandPalette) {
            this.cancelMorph(parts);
            return Promise.resolve();
        }
        const { frame, scrim, reveal, trailing } = this.paces();
        const field = this.addressField();
        const card = parts.card.getBoundingClientRect();
        // A palette closing as it opens carries on from where each part stands.
        const now = this.appearanceSnapshot(parts);
        this.cancelMorph(parts);
        // A reversal during pickup goes straight back to the field.
        if (Number(now.glass.opacity) === 0 && Number(now.contents.opacity) === 0) {
            parts.card.style.visibility = "hidden";
            parts.scrim.style.opacity = "0";
            return Promise.resolve();
        }
        const atRest = Number(now.glass.opacity) === 1;
        const handoff = parts.card.classList.contains("dropping")
            ? PresentationPickup.dropdown
            : PresentationPickup.palette;
        const pickup = atRest ? handoff : 0;
        const runs: Animation[] = [];
        const run = (element: HTMLElement, keyframes: Keyframe[], timing: KeyframeAnimationOptions): Animation => {
            const animation = element.animate(keyframes, {
                fill: "both",
                ...timing,
                delay: pickup + Number(timing.delay ?? 0),
            });
            runs.push(animation);
            return animation;
        };
        run(parts.scrim, [{ opacity: now.scrim }, { opacity: 0 }], { duration: scrim.duration, easing: scrim.easing });
        // The contents clear before the frame starts to shrink, and are drawn no more once they have.
        const cleared = run(
            parts.contents,
            [
                { opacity: now.contents.opacity, transform: now.contents.transform },
                { opacity: 0, transform: `scale(${PaletteMorph.contentScale})` },
            ],
            { duration: reveal, easing: "ease-out" },
        );
        void cleared.finished.then(
            () => parts.contents.style.setProperty("visibility", "hidden"),
            () => undefined,
        );
        if (field) {
            const to = field.getBoundingClientRect();
            const radius = parseFloat(getComputedStyle(field).borderTopLeftRadius) || 0;
            run(parts.glass, [{ transform: now.glass.transform }, { transform: this.glassOn(to, card) }], {
                duration: frame.duration,
                easing: frame.easing,
            });
            run(
                parts.reveal,
                [
                    {
                        transform: now.reveal.transform,
                        clipPath: now.reveal.hasClip ? now.reveal.clipPath : this.fullClip(parts.card),
                    },
                    { transform: this.contentsOn(to, card), clipPath: this.clipTo(to, card, radius) },
                ],
                { duration: frame.duration, easing: frame.easing },
            );
        }
        // The glass hands back to the field as the frame lands on it.
        run(parts.glass, [{ opacity: now.glass.opacity }, { opacity: 0 }], {
            duration: reveal,
            delay: trailing,
            easing: "ease-out",
        });
        return Promise.all(runs.map((animation) => animation.finished)).then(
            () => undefined,
            () => undefined,
        );
    }

    // #endregion
}
