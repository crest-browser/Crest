import { untrack } from "svelte";

import { SpecialKey } from "../../../core/SpecialKey";
import { type WindowNotice, WindowNotices } from "../../../WindowNotices";
import { ShownPage } from "../../ShownPage";
import { SurfaceFocus } from "../../SurfaceFocus";
import { LayoutEditorKeys } from "./LayoutEditorKeys";
import type { LayoutEditorSession } from "./LayoutEditorSession.svelte";

// #region Types

/** What of its window the layout editor heeds as it opens. */
export interface LayoutEditorSource {
    /** Whether the window's sheet asks a question. */
    readonly isAsked: boolean;
    /** Whether a page the window shows asks for something at its own place, which the editor would cover. */
    readonly isAskedByPage: boolean;
    /** Puts away what the person had open over the window. */
    clearWindow(): void;
}

// #endregion

/** Whether a window's layout editor stands over it, which Customize Layout opens and Done closes. */
export class LayoutEditorState {
    // #region Static Variables

    /** The editor's own surface, which a flyout of its settings floats over. */
    private static readonly surface = ".layout-editor";

    /** What the person is told while a page's request comes first, as the Mac's `layoutWaitsOnPermission`. */
    private static readonly waitsOnPage: WindowNotice = {
        message: "Answer the site’s request before customizing the layout",
        symbol: "hand.raised",
    };

    // #endregion

    // #region Variables

    private readonly source: LayoutEditorSource;
    private presented = $state(false);

    /** What the keys do in the editor that shows, which the window hears first. */
    private keys: LayoutEditorKeys | null = null;

    /** What had the keyboard as the editor opened. */
    private previous: Element | null = null;

    /** Whether the editor stands over the window. */
    public get isPresented(): boolean {
        return this.presented;
    }

    // #endregion

    // #region Constructors

    /** The editor of the window `source` tells of, whose page's request ends editing so that it shows where it asks from. */
    public constructor(source: LayoutEditorSource) {
        this.source = source;
        $effect(() => {
            if (source.isAskedByPage) untrack(() => this.done());
        });
    }

    // #endregion

    // #region Actions - Presenting

    /** Has the keys go to `session`, the editor that shows. */
    public attach(session: LayoutEditorSession): void {
        this.keys = new LayoutEditorKeys(session);
    }

    /**
     * Lays the editor over the window, or closes the one there, as the command does each time it runs. A question the
     * window's sheet asks is answered first, and so is a page's request.
     */
    public toggle(): void {
        if (this.source.isAsked) return;
        if (this.presented) {
            this.done();
            return;
        }
        if (this.source.isAskedByPage) {
            WindowNotices.shared.post(LayoutEditorState.waitsOnPage);
            return;
        }
        this.source.clearWindow();
        this.previous = document.activeElement;
        this.presented = true;
    }

    /** Puts the editor away, and gives the page the keyboard. */
    public done(): void {
        if (!this.presented) return;
        const { previous } = this;
        this.presented = false;
        this.keys = null;
        this.previous = null;
        // The editor holds the keyboard until it is on its way out.
        requestAnimationFrame(() => {
            if (!this.presented) ShownPage.focusAgain(previous);
        });
    }

    // #endregion

    // #region Actions - Keyboard

    /**
     * Takes a key while the editor shows, as the Mac's `BrowserLayoutEditorView`
     * does: Escape puts one thing away, Tab goes through the pieces and then on
     * to the controls, the arrows move the picked piece, Enter goes
     * to its settings and Delete takes it out.
     */
    public captureKey(event: KeyboardEvent, isCovered: boolean): void {
        const { keys } = this;
        if (!this.presented || !keys || isCovered || event.defaultPrevented) return;
        if (SurfaceFocus.isOver(LayoutEditorState.surface)) return;
        if (LayoutEditorState.typesInto(event) && !SpecialKey.escape.matches(event)) return;
        if (!keys.take(event)) return;
        event.preventDefault();
        event.stopPropagation();
    }

    /** Whether `event` goes to a field a person types in, or a slider, which keeps its keys. */
    private static typesInto(event: KeyboardEvent): boolean {
        return event.target instanceof HTMLInputElement;
    }

    // #endregion
}
