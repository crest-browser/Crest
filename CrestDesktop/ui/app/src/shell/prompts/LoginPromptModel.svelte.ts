import { DesignSpacing } from "@crest/contracts";
import { entranceScale, motion } from "@crest/design";

import type { PresenceOptions } from "../../animation/MotionTypes";
import { SpecialKey } from "../../core/SpecialKey";
import type { LoginPrompts, PageLoginPrompt } from "./LoginPrompts.svelte";

// #region Types

interface LoginPromptPosition {
    readonly left?: number;
    readonly top?: number;
    readonly above: boolean;
    readonly visible: boolean;
}

/** Where the page stands in its card, which the developer toolbar and a viewport preview move and scale. */
interface LoginPromptPage {
    readonly left: number;
    readonly top: number;
    readonly width: number;
    readonly height: number;
    readonly scale: number;
}

// #endregion

/** Places BrowserCredentialChrome's save and field prompts inside the page card. */
export class LoginPromptModel {
    // #region Static Variables

    private static readonly shownPage = ".page-frame:not([data-hidden])";

    // #endregion

    // #region Variables

    private readonly prompts: LoginPrompts;
    private readonly source: { readonly current: PageLoginPrompt };
    private size = $state.raw({ width: 0, height: 0, cardWidth: 0, cardHeight: 0 });
    private page = $state.raw<LoginPromptPage>({ left: 0, top: 0, width: 0, height: 0, scale: 1 });
    private panel: HTMLElement | null = null;
    private previousFocus: HTMLElement | null = null;

    public readonly offer = $derived.by(() => this.source.current.offer);
    public readonly anchored = $derived(this.offer.field !== null);
    public readonly symbol = $derived(this.symbolForOffer());
    public readonly showsCardSettings = $derived(this.anchored && this.offer.isCard === true);
    public readonly cardSettingsTitle = "Payment Cards…";
    public readonly showsPasswordSettings = $derived.by(
        () => this.anchored && !this.offer.isAddress && !this.offer.isCard && this.prompts.offersSettings,
    );
    public readonly position = $derived(this.place());
    public readonly entrance = $derived<PresenceOptions>({
        pose: this.anchored
            ? { opacity: 0, scale: entranceScale }
            : { opacity: 0, y: -(this.size.height || DesignSpacing.large.points) },
        origin: this.position.above ? "bottom left" : "top left",
        timing: motion.floatingPane,
    });

    // #endregion

    // #region Constructors

    public constructor(prompts: LoginPrompts, source: { readonly current: PageLoginPrompt }) {
        this.prompts = prompts;
        this.source = source;
    }

    // #endregion

    // #region Actions - Placement

    /** Sets up measurement and keyboard ownership for one prompt. */
    public mount(): (panel: HTMLElement) => () => void {
        return (panel) => {
            this.panel = panel;
            const card = panel.parentElement;
            this.previousFocus = document.activeElement instanceof HTMLElement ? document.activeElement : null;
            const observer = new ResizeObserver(() => this.measure());
            observer.observe(panel);
            if (card) observer.observe(card);
            const page = card?.querySelector(LoginPromptModel.shownPage);
            if (page) observer.observe(page);
            this.measure();
            const outside = (event: PointerEvent): void => this.outside(event);
            document.addEventListener("pointerdown", outside, true);
            return () => {
                observer.disconnect();
                document.removeEventListener("pointerdown", outside, true);
                this.restoreFocus();
                this.panel = null;
                this.previousFocus = null;
            };
        };
    }

    private outside(event: PointerEvent): void {
        if (event.target instanceof Node && this.panel?.contains(event.target)) return;
        this.prompts.dismiss();
    }

    /** Gives the keyboard back to what had it before a control in the prompt took it. */
    private restoreFocus(): void {
        if (this.panel?.contains(document.activeElement)) this.previousFocus?.focus({ preventScroll: true });
    }

    private measure(): void {
        const { panel } = this;
        const card = panel?.parentElement;
        if (!panel || !card) return;
        this.size = {
            width: panel.offsetWidth,
            height: panel.offsetHeight,
            cardWidth: card.clientWidth,
            cardHeight: card.clientHeight,
        };
        this.page = this.measurePage(card);
    }

    /** The page's box in the card's own pixels, which a card still moving into place doesn't change. */
    private measurePage(card: HTMLElement): LoginPromptPage {
        const page = card.querySelector<HTMLElement>(LoginPromptModel.shownPage) ?? card;
        const outer = card.getBoundingClientRect();
        const inner = page.getBoundingClientRect();
        const cardScale = outer.width / card.offsetWidth || 1;
        const width = inner.width / cardScale;
        return {
            left: (inner.left - outer.left) / cardScale - card.clientLeft,
            top: (inner.top - outer.top) / cardScale - card.clientTop,
            width,
            height: inner.height / cardScale,
            scale: width / page.offsetWidth || 1,
        };
    }

    private place(): LoginPromptPosition {
        const { field } = this.offer;
        if (!field) return { above: false, visible: true };
        const { page } = this;
        const zoom = this.source.current.zoom * page.scale;
        const { width, height, cardWidth, cardHeight } = this.size;
        const inset = DesignSpacing.large.points;
        const gap = DesignSpacing.small.points;
        const x = page.left + field.x * zoom;
        const y = page.top + field.y * zoom;
        const bottom = y + field.height * zoom;
        const visible =
            !!width &&
            !!height &&
            bottom > page.top &&
            y < page.top + page.height &&
            x < page.left + page.width &&
            x + field.width * zoom > page.left;
        const above = bottom + gap + height + inset > cardHeight && y - gap - height >= inset;
        return {
            left: Math.max(inset, Math.min(x, cardWidth - width - inset)),
            top: Math.max(inset, Math.min(above ? y - gap - height : bottom + gap, cardHeight - height - inset)),
            above,
            visible,
        };
    }

    // #endregion

    // #region Actions - Choice

    private symbolForOffer(): string {
        if (this.offer.isCard) return "creditcard";
        return this.offer.isAddress ? "house.fill" : "key";
    }

    public choose(handle: string): void {
        this.prompts.choose(handle);
    }

    public chooseNotNow(): void {
        if (this.offer.notNow) this.choose(this.offer.notNow.handle);
    }

    public chooseNever(): void {
        if (this.offer.never) this.choose(this.offer.never.handle);
    }

    public highlights(handle: string): boolean {
        return this.anchored && this.prompts.selectedHandle === handle;
    }

    /** Closes the prompt and returns the keyboard at once: as it leaves, the prompt is inert and would only drop it. */
    public dismiss(): void {
        this.prompts.dismiss();
        this.restoreFocus();
    }

    public press(event: KeyboardEvent): void {
        if (!this.panel || this.panel.inert || event.isComposing) return;
        if (SpecialKey.escape.matches(event)) {
            event.preventDefault();
            this.dismiss();
            return;
        }
        if (!this.panel.contains(document.activeElement)) return;
        const step = SpecialKey.downArrow.matches(event) ? 1 : SpecialKey.upArrow.matches(event) ? -1 : 0;
        if (!step) return;
        const buttons = Array.from(this.panel.querySelectorAll("button"));
        const index = buttons.findIndex((button) => button === document.activeElement);
        buttons[(index + step + buttons.length) % buttons.length]?.focus();
        event.preventDefault();
    }

    // #endregion
}
