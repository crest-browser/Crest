import { untrack } from "svelte";

import { InfoBarAnswer, type InfoBarShown, WindowChromeLabel } from "@crest/contracts";

import type { Timing } from "../../animation/MotionTypes";
import { Presence } from "../../animation/Presence";
import type { WindowInfoBars } from "./WindowInfoBars.svelte";

// #region Types

/** The page whose bars the stack shows, read as it stands now. */
export interface InfoBarStackSource {
    readonly bars: WindowInfoBars;
    readonly pageId: string;
}

// #endregion

/**
 * The engine's bars over one page, stacked at its top edge on Crest's flyout
 * surface, as the Mac's `BrowserEngineInfoBarStack`. The bars the person hid
 * show again once the page leaves the card, as the Mac's do once it leaves
 * the screen.
 */
export class InfoBarStackModel {
    // #region Variables

    private readonly source: InfoBarStackSource;

    public readonly minimizeLabel = WindowChromeLabel.minimize.text;
    public readonly minimizeHint = WindowChromeLabel.hideInfoBarHint.text;
    public readonly dismissLabel = WindowChromeLabel.dismissInfoBar.text;

    /** The bars the page shows now. */
    public get shown(): readonly InfoBarShown[] {
        return this.source.bars.shown(this.source.pageId);
    }

    // #endregion

    // #region Constructors

    /** Shows `source`'s bars, during the component's initialization. */
    public constructor(source: InfoBarStackSource) {
        this.source = source;
        $effect(() => {
            const { bars, pageId } = this.source;
            return () => untrack(() => bars.restoreMinimized(pageId));
        });
    }

    // #endregion

    // #region Actions - Answering

    public accept(bar: InfoBarShown): void {
        this.source.bars.answer(bar, InfoBarAnswer.Accept);
    }

    public cancel(bar: InfoBarShown): void {
        this.source.bars.answer(bar, InfoBarAnswer.Cancel);
    }

    public dismiss(bar: InfoBarShown): void {
        this.source.bars.answer(bar, InfoBarAnswer.Dismiss);
    }

    public minimize(bar: InfoBarShown): void {
        this.source.bars.minimize(bar);
    }

    // #endregion

    // #region Actions - Presentation

    /** Slides a bar in from the page's top edge as it fades, as the Mac's `.move(edge: .top)` with opacity. */
    public fromTop(node: Element, timing: Timing): ReturnType<typeof Presence.transition> {
        const element = node as HTMLElement;
        const travel = element.offsetHeight + element.offsetTop;
        return Presence.transition(node, { pose: { opacity: 0, y: -travel }, timing });
    }

    // #endregion
}
