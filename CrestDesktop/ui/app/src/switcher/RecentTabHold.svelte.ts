import {
    type BrowserCommand,
    type Change,
    ChangeHeldRecentTabsModifiers,
    ChangeResponder,
    type HeldRecentTabs,
    type HeldRecentTabsChanged,
    HighlightHeldRecentTab,
    HoldRecentTabs,
    type Intent,
    PressHeldRecentTabsKey,
    ReleaseHeldRecentTabs,
} from "@crest/contracts";

import { ReadingDirection } from "../core/ReadingDirection";
import { ShortcutKeys } from "../core/ShortcutKeys";
import type { Session } from "../Session";
import { ShownPage } from "../shell/ShownPage";

/**
 * The recent tabs the window holds while the keys of a Most Recent Tab command
 * are held. The core keeps the list, says which tab is highlighted and when the
 * list shows, and switches once the keys are let go. The window takes the
 * keyboard on the first press, so a quick release still arrives, and tells the
 * core every key and release it hears, in order.
 */
export class RecentTabHold extends ChangeResponder<void, void> {
    // #region Variables

    private readonly session: Session;
    private isKept = $state(false);

    /** What the core said last of the list, which stays while the switcher fades away. */
    public tabs = $state.raw<HeldRecentTabs | null>(null);

    /** Counts the holds, so each draws a switcher of its own. */
    public count = $state(0);

    /** Where the keyboard goes while the keys are held, from the first press on. */
    public keys = $state<HTMLDivElement | undefined>();

    /** Whether the keys are held, so the window leaves its own keys alone. */
    public get isHolding(): boolean {
        return this.isKept;
    }

    /** Whether the list is on screen. */
    public get isShown(): boolean {
        return this.isKept && (this.tabs?.isShown ?? false);
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        super();
        this.session = session;
        $effect(() => session.core.state.subscribe((changes) => this.follow(changes)));
    }

    // #endregion

    // #region Actions - Holding

    /**
     * Holds the window's recent tabs for `command`, pressed with `keys`, and
     * answers whether it took the press, which otherwise runs the command.
     * `otherwise` runs it when the core holds nothing after all. The window
     * takes no keyboard from the page for keys that hold nothing or a person
     * who keeps the list off.
     */
    public press(command: BrowserCommand, keys: ShortcutKeys | null, otherwise: () => void): boolean {
        if (!command.recentTabDirection || !keys) return false;
        if (this.isKept) {
            this.send(PressHeldRecentTabsKey({ windowId: this.session.windowId, keys: keys.keys, isRepeat: false }));
            return true;
        }
        if (!keys.holdsModifier || !this.showsRecentTabs()) return false;
        this.tabs = null;
        this.count++;
        this.isKept = true;
        void this.begin(command, otherwise);
        return true;
    }

    /** Takes the keyboard, so the window hears the keys let go from the first press on. */
    public takeKeys(): void {
        this.keys?.focus();
    }

    private async begin(command: BrowserCommand, otherwise: () => void): Promise<void> {
        const { core, windowId } = this.session;
        await core.sendQuietly(HoldRecentTabs({ windowId, command, layoutDirection: ReadingDirection.current }));
        if (this.tabs) return;
        this.end();
        otherwise();
    }

    /** The hold is over, and the keyboard goes back to the page. */
    private end(): void {
        if (!this.isKept) return;
        this.isKept = false;
        requestAnimationFrame(() => ShownPage.focus());
    }

    private showsRecentTabs(): boolean {
        return this.session.core.state.workspaces.get(this.session.workspaceId)?.appPreferences.showsRecentTabs ?? true;
    }

    private send(intent: Intent): void {
        void this.session.core.sendQuietly(intent);
    }

    // #endregion

    // #region Actions - Following

    private follow(changes: readonly Change[]): void {
        for (const change of changes) this.respond(change);
    }

    /** Takes what the core says of this window's list, or that it is over. */
    public override heldRecentTabsChanged(change: HeldRecentTabsChanged): void {
        if (change.windowId !== this.session.windowId || !this.isKept) return;
        if (change.held) this.tabs = change.held;
        else this.end();
    }

    // #endregion

    // #region Actions - Keys

    /** A key pressed while the keys are held: the core knows what it does. */
    public keyDown(event: KeyboardEvent): void {
        if (!this.isKept) return;
        event.preventDefault();
        event.stopPropagation();
        const keys = ShortcutKeys.pressed(event);
        if (keys) this.send(PressHeldRecentTabsKey({ windowId: this.session.windowId, keys, isRepeat: event.repeat }));
    }

    /** A key let go anywhere the interface has the keyboard. */
    public keyUp(event: KeyboardEvent): void {
        if (this.isKept) this.modifiersChanged(event);
    }

    /**
     * The keyboard came to where the held keys go. The question of a page asked
     * to close gives it back there, and once the hold is over it is the page's.
     */
    public gotKeys(): void {
        if (!this.isKept) ShownPage.focus();
    }

    /** The keyboard went elsewhere: a click away, or the window going to the background. */
    public lostKeys(): void {
        if (this.isKept) this.send(ReleaseHeldRecentTabs({ windowId: this.session.windowId }));
    }

    private modifiersChanged(event: KeyboardEvent | PointerEvent): void {
        const down = ShortcutKeys.modifiersOf(event);
        this.send(ChangeHeldRecentTabsModifiers({ windowId: this.session.windowId, down }));
    }

    // #endregion

    // #region Actions - Pointer

    /** The pointer moved: it says when the held keys were let go where the window couldn't hear it. */
    public pointerMoved(event: PointerEvent): void {
        const held = this.tabs?.modifiers ?? 0;
        if (this.isKept && (ShortcutKeys.modifiersOf(event) & held) !== held) this.modifiersChanged(event);
    }

    /** Highlights the item at `index`, or with `chooses` switches to it. */
    public highlight(index: number, chooses: boolean): void {
        this.send(HighlightHeldRecentTab({ windowId: this.session.windowId, index, chooses }));
    }

    // #endregion
}
