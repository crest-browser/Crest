import {
    type Intent,
    type PaletteCommand,
    PerformCommand,
    PerformSiteControlAction,
    ShortcutCommand,
    type SiteControlAction,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../boot";
import { ShortcutKeys } from "../core/ShortcutKeys";
import { WindowPalette } from "../palette/WindowPalette.svelte";
import type { WindowSettings } from "../settings/WindowSettings";
import { spacePager } from "../spaces/space-pager";
import type { RecentTabHold } from "../switcher/RecentTabHold.svelte";
import type { WindowClipboard } from "../WindowClipboard";
import type { HeldModifiers } from "./HeldModifiers.svelte";
import { selectionTakes } from "./sidebar-selection";
import type { WindowCommandContext } from "./WindowCommandContext";
import type { WindowContents } from "./WindowContents.svelte";
import type { WindowPeek } from "./WindowPeek.svelte";

/**
 * Runs a window's commands, as the Mac's `BrowserCommandActions.perform`
 * does: a key, a palette row or a button sends the core one `PerformCommand`
 * with what the window shows, and the core decides whether the command runs,
 * commits what it changes and asks the window for what only the window can
 * do. The window keeps only what is its own and the core never sees: the
 * sidebar selection takes the keys it answers first, the held-key recent-tab
 * switcher takes its presses, Close puts away the palette or a Peek in front
 * before the tab, and any other command puts the palette away before it runs.
 */
export class WindowCommands {
    // #region Static Variables

    /** Each window's commands, by the session it is open over: each window is its own document. */
    private static readonly windows = new WeakMap<Session, WindowCommands>();

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly context: WindowCommandContext;
    private readonly peek: WindowPeek;
    private readonly settings: WindowSettings;
    private readonly recentTabs: RecentTabHold;

    /** The window's command palette, which lists and runs these commands. */
    public readonly palette: WindowPalette;

    /**
     * The commands the palette lists, as the Mac's palette registry does: each
     * the device offers in the palette, less those that wait until they can
     * run and the window cannot run now.
     */
    public get paletteCommands(): readonly PaletteCommand[] {
        const state = this.session.core.state;
        const unavailable = new Set(state.windows.get(this.session.windowId)?.unavailableCommands ?? []);
        return (state.shortcuts?.bindings ?? [])
            .map((binding) => binding.command)
            .filter((command) => command.offersInPalette)
            .filter((command) => !command.waitsInPaletteUntilAvailable || !unavailable.has(command))
            .map((command) => ({ command, title: command.title, sectionTitle: command.section.title }));
    }

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        contents: WindowContents,
        context: WindowCommandContext,
        peek: WindowPeek,
        settings: WindowSettings,
        recentTabs: RecentTabHold,
        clipboard: WindowClipboard,
        modifiers: HeldModifiers,
    ) {
        this.session = session;
        this.context = context;
        this.peek = peek;
        this.settings = settings;
        this.recentTabs = recentTabs;
        this.palette = new WindowPalette(session, contents, settings, this, clipboard, modifiers);
        WindowCommands.windows.set(session, this);
    }

    // #endregion

    // #region Actions - Lookup

    /** The commands of the window open over `session`, once it has drawn. */
    public static of(session: Session): WindowCommands | undefined {
        return WindowCommands.windows.get(session);
    }

    // #endregion

    // #region Actions - Running

    /**
     * Runs `command`, pressed with `keys` when a key ran it. A slide a click
     * started asks for its Space as it lands; a command run before then asks
     * at once, and runs once the window shows that Space.
     */
    public run(command: ShortcutCommand, keys: ShortcutKeys | null = null): void {
        const shows = spacePager.commitNow();
        if (shows) {
            void shows.then(() => this.perform(command, keys));
            return;
        }
        this.perform(command, keys);
    }

    /** Runs a command picked in the palette, once the palette is away, so it acts on the window behind it. */
    public runFromPalette(command: ShortcutCommand): void {
        this.palette.dismiss();
        this.run(command);
    }

    /** Runs a Site Controls action on the page the window's page commands act on. */
    public performSiteControl(action: SiteControlAction): void {
        this.send(PerformSiteControlAction({ action, context: this.context.current() }));
    }

    /** Shows the shown Space's Settings, as Ctrl+, does. */
    public openSettings(): void {
        this.palette.dismiss();
        this.settings.open();
    }

    /** Closes the Peek shown over the tab, as Esc does while one shows. */
    public closePeek(): void {
        this.peek.closeFromKeyboard();
    }

    private perform(command: ShortcutCommand, keys: ShortcutKeys | null): void {
        if (selectionTakes(command.name, this.selectionKey(command))) return;
        if (this.recentTabs.press(command, keys)) {
            this.palette.dismiss();
            return;
        }
        if (this.putsAwayWhatIsInFront(command)) return;
        if (!command.managesPalette) this.palette.dismiss();
        this.send(PerformCommand({ command, context: this.context.current() }));
    }

    /**
     * Close puts away what stands in front of the tab first, as the Mac's
     * closeTabOrWindow does: an open palette, then a Peek over the tab. Neither
     * is the core's, so the core's rule for the tab comes after.
     */
    private putsAwayWhatIsInFront(command: ShortcutCommand): boolean {
        if (command !== ShortcutCommand.closeTabOrWindow) return false;
        if (this.palette.isOpen) {
            this.palette.dismiss();
            return true;
        }
        return this.peek.closeFromKeyboard();
    }

    /** The keys `command` is bound to, which the sidebar selection answers before any command. */
    private selectionKey(
        command: ShortcutCommand,
    ): { code: number; control: boolean; shift: boolean; alt: boolean } | null {
        const bound = this.session.core.state.shortcuts?.bindings.find((binding) => binding.command === command)?.keys;
        const keys = bound ? new ShortcutKeys(bound) : null;
        if (!keys || keys.code === null) return null;
        return { code: keys.code, control: keys.control, shift: keys.shift, alt: keys.alt };
    }

    private send(intent: Intent): void {
        // A refusal means the command had nothing to do; anything else is a bug worth seeing.
        void this.session.core.send(intent).catch((error: unknown) => {
            if (!(error instanceof CoreRejection)) throw error;
        });
    }

    // #endregion
}
