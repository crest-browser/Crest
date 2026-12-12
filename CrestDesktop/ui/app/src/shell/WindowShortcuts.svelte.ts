import { untrack } from "svelte";

import { type ShortcutBinding, ShortcutCommand, TaskbarCommands } from "@crest/contracts";
import type { ShellShortcut } from "@crest/core-client";

import { KeyCapture } from "../core/KeyCapture.svelte";
import { PunctuationKey } from "../core/PunctuationKey";
import { ShortcutKeys } from "../core/ShortcutKeys";
import type { WindowPalette } from "../palette/WindowPalette.svelte";
import type { Session } from "../Session";
import type { RecentTabHold } from "../switcher/RecentTabHold.svelte";
import { WindowNotices } from "../WindowNotices";
import type { MenuLayer } from "./ContextMenu/MenuLayer.svelte";
import { InterfaceShortcut } from "./InterfaceShortcut";
import { SurfaceFocus } from "./SurfaceFocus";
import type { WindowCommands } from "./WindowCommands";
import type { WindowPeek } from "./WindowPeek.svelte";

/**
 * Runs a window's commands from their keys. Inside Crest the shell offers
 * every key to the window's bindings before a page or the interface's own
 * fields see it, and again when they let it go, and says which command to
 * run; in a development browser no shell is there, so the window listens
 * itself. The window binds every command the device offers keys for, with
 * who answers the keys while a page or a field uses them too, and the keys
 * it answers itself. While the recent-tab switcher is held, or a field
 * records keys, it binds none: the switcher or the field hears every key.
 */
export class WindowShortcuts {
    // #region Static Variables

    /** The notice that says how to run a command whose keys a page kept. */
    private static readonly pressAgainKey = "press-again";

    /**
     * Extra chords for the default page zoom keys. Chromium reports
     * distinct virtual-key codes for keypad Add, Subtract and 0.
     */
    private static readonly zoomAlternates = [
        {
            command: ShortcutCommand.zoomIn,
            source: PunctuationKey.equal.code,
            key: PunctuationKey.equal.code,
            shift: true,
        },
        { command: ShortcutCommand.zoomIn, source: PunctuationKey.equal.code, key: 0x6b, shift: false },
        { command: ShortcutCommand.zoomOut, source: PunctuationKey.minus.code, key: 0x6d, shift: false },
        { command: ShortcutCommand.actualSize, source: 0x30, key: 0x60, shift: false },
    ] as const;

    /** The input types that take no typing. */
    private static readonly untypedInputs: ReadonlySet<string> = new Set([
        "button",
        "checkbox",
        "color",
        "file",
        "image",
        "radio",
        "range",
        "reset",
        "submit",
    ]);

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly commands: WindowCommands;
    private readonly palette: WindowPalette;
    private readonly peek: WindowPeek;
    private readonly recentTabs: RecentTabHold;
    private readonly menuLayer: MenuLayer;
    private table: readonly ShellShortcut[] = [];
    private sent = "";

    /** The shortcuts currently offered to the window's keyboard listener. */
    public get activeBindings(): readonly ShellShortcut[] {
        return this.table;
    }

    /** Modal surfaces and menus keep their own focus and dismissal keys. */
    private get titleBarAvailable(): boolean {
        return !this.peek.isShown && !this.palette.isOpen && !this.menuLayer.isOpen && !SurfaceFocus.hasModal;
    }

    /** The keys each command the device offers answers to, in catalog order. */
    private readonly bindings: readonly ShortcutBinding[];
    private readonly unavailable: readonly ShortcutCommand[] | undefined;

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        commands: WindowCommands,
        palette: WindowPalette,
        peek: WindowPeek,
        recentTabs: RecentTabHold,
        menuLayer: MenuLayer,
    ) {
        this.session = session;
        this.menuLayer = menuLayer;
        this.commands = commands;
        this.palette = palette;
        this.peek = peek;
        this.recentTabs = recentTabs;
        this.bindings = $derived(this.session.state.shortcuts?.bindings ?? []);
        this.unavailable = $derived(this.session.state.windows.get(this.session.windowId)?.unavailableCommands);
        $effect(() => this.session.engine?.shortcutSnapshot?.attach(this));
        $effect(() => untrack(() => this.install()));
        $effect(() => untrack(() => this.listenForRecentTabs()));
        $effect(() => this.bind());
    }

    // #endregion

    // #region Actions - Binding

    /** Binds the keys the window answers now, telling the shell when they changed. */
    private bind(): void {
        const bindings = this.bindings;
        const unavailable = this.unavailable;
        const holdsKeys = this.recentTabs.held !== null || KeyCapture.shared.isActive;
        const titleBar = this.commands.context.chrome.titleBar;
        const revealsTitleBar = this.commands.context.chrome.autoHidesTitleBar && this.titleBarAvailable;
        const dismissesTitleBar = revealsTitleBar && !!titleBar?.heldOpen;
        const holdsEscape = this.peek.isShown && !this.palette.isOpen && !this.menuLayer.isOpen;
        untrack(() => {
            this.table = holdsKeys
                ? []
                : [
                      ...(revealsTitleBar ? InterfaceShortcut.revealTitleBar.bindings : []),
                      ...(dismissesTitleBar ? InterfaceShortcut.dismissTitleBar.bindings : []),
                      ...(holdsEscape ? InterfaceShortcut.closePeek.bindings : []),
                      ...InterfaceShortcut.openSettings.bindings,
                      ...InterfaceShortcut.focusNextRegion.bindings,
                      ...InterfaceShortcut.focusPreviousRegion.bindings,
                      ...WindowShortcuts.commandBindings(bindings, unavailable),
                  ];
            const shell = this.session.shell;
            if (!shell) return;
            const table = JSON.stringify(this.table);
            if (table === this.sent) return;
            this.sent = table;
            void shell.shortcuts(this.table);
        });
    }

    /**
     * Resolves the commands' effective bindings for the shell. Shift+= and
     * the keypad zoom keys follow their default chords and preferences.
     * Check for conflicts before filtering out the currently unavailable
     * commands so the meaning of a person's shortcut stays consistent.
     */
    public static commandBindings(
        bindings: readonly ShortcutBinding[],
        unavailable: readonly ShortcutCommand[] = [],
    ): ShellShortcut[] {
        const table = bindings.flatMap((binding) => WindowShortcuts.boundKey(binding));
        const controlKeys = table.filter((shortcut) => shortcut.control && !shortcut.alt);
        for (const { command, source, key, shift } of WindowShortcuts.zoomAlternates) {
            const binding = controlKeys.find(
                (shortcut) => shortcut.command === command.name && shortcut.key === source && !shortcut.shift,
            );
            if (binding && !controlKeys.some((shortcut) => shortcut.key === key && shortcut.shift === shift)) {
                table.push({ ...binding, key, shift });
            }
        }
        const unavailableNames = new Set(unavailable.map((command) => command.name));
        return table.filter((shortcut) => !unavailableNames.has(shortcut.command));
    }

    /**
     * The shell's binding of `binding`'s keys, or none for keys Windows has no
     * code for or that hold the Windows key, which are the system's. The keys
     * that step through recent tabs reach the interface, or a page, before the
     * shell takes them: Chromium drops the key-ups that follow a key-down the
     * browser takes from a document, and the switcher needs the release.
     */
    private static boundKey(binding: ShortcutBinding): ShellShortcut[] {
        const keys = binding.keys ? new ShortcutKeys(binding.keys) : null;
        if (!keys || keys.code === null || keys.belongToSystem) return [];
        return [
            {
                command: binding.command.name,
                key: keys.code,
                control: keys.control,
                shift: keys.shift,
                alt: keys.alt,
                beforePage: binding.preference.runsBeforePage,
                secondPress: binding.preference.takesSecondPress,
                yieldsToText: binding.yieldsToTextEditing || binding.command.recentTabDirection !== null,
            },
        ];
    }

    // #endregion

    // #region Actions - Running

    /** Starts running commands from the shell, or from the window's own keys; answers the call that stops. */
    private install(): () => void {
        const shell = this.session.shell;
        if (shell) {
            const regionKey = (event: KeyboardEvent): void => {
                const binding = InterfaceShortcut.focusNextRegion.bindings[0];
                const titleKeys = [InterfaceShortcut.revealTitleBar, InterfaceShortcut.dismissTitleBar];
                if (
                    !event.defaultPrevented &&
                    (event.keyCode === binding.key || titleKeys.some((key) => key.bindings[0]?.key === event.keyCode))
                )
                    this.pressed(event);
            };
            window.addEventListener("keydown", regionKey);
            shell.onShortcut = (name): void => this.ran(name);
            shell.onPageZoomStep = (pageId, zoomIn): void => this.commands.context.stepPageZoom(pageId, zoomIn);
            shell.onPageKept = (name): void => this.pageKept(name);
            if (this.session.platform.supportsTaskbarIntegration && this.session.role.savesWindow) {
                void this.session.core
                    .query(TaskbarCommands())
                    .then((choices) =>
                        shell.taskbarCommands(
                            choices.map((choice) => ({
                                command: choice.command.name,
                                title: choice.title,
                            })),
                        ),
                    )
                    .catch(() => undefined);
            }
            return (): void => {
                shell.onShortcut = undefined;
                shell.onPageZoomStep = undefined;
                shell.onPageKept = undefined;
                window.removeEventListener("keydown", regionKey);
                WindowNotices.shared.dismiss(WindowShortcuts.pressAgainKey);
            };
        }
        const onKey = (event: KeyboardEvent): void => this.pressed(event);
        window.addEventListener("keydown", onKey);
        return (): void => window.removeEventListener("keydown", onKey);
    }

    /** Runs what the shell named: one of the window's own keys, or one of the core's commands. */
    private ran(name: string): void {
        const own = InterfaceShortcut.named(name);
        if (own) {
            if (
                (own === InterfaceShortcut.revealTitleBar || own === InterfaceShortcut.dismissTitleBar) &&
                !this.titleBarAvailable
            )
                return;
            own.run(this.commands);
            return;
        }
        const command = ShortcutCommand.named(name);
        if (command) this.commands.run(command, this.keysOf(command));
    }

    /** A key a development window heard: as the shell does, keys that yield to text editing are a field's while one has the keyboard. */
    private pressed(event: KeyboardEvent): void {
        const bound = this.table.find(
            (shortcut) =>
                shortcut.key === event.keyCode &&
                shortcut.control === event.ctrlKey &&
                shortcut.shift === event.shiftKey &&
                shortcut.alt === event.altKey &&
                !event.metaKey,
        );
        if (!bound || (bound.yieldsToText && WindowShortcuts.editsText(document.activeElement))) return;
        event.preventDefault();
        if (this.session.engine?.shortcutSnapshot?.record(bound.command)) return;
        this.ran(bound.command);
    }

    /** A page kept the keys, so the window says how to run the command instead, as the Mac's does. */
    private pageKept(name: string | null): void {
        const binding = name ? this.bindings.find((candidate) => candidate.command.name === name) : undefined;
        if (!binding?.keys) {
            WindowNotices.shared.dismiss(WindowShortcuts.pressAgainKey);
            return;
        }
        WindowNotices.shared.post({
            message: `Press ${new ShortcutKeys(binding.keys).text} Again to ${binding.command.title}`,
            symbol: "keyboard",
            key: WindowShortcuts.pressAgainKey,
        });
    }

    private keysOf(command: ShortcutCommand): ShortcutKeys | null {
        const keys = this.bindings.find((binding) => binding.command === command)?.keys;
        return keys ? new ShortcutKeys(keys) : null;
    }

    /** Whether `element` takes typing: a text field, a text area or editable content. */
    private static editsText(element: Element | null): boolean {
        if (element instanceof HTMLInputElement) return !WindowShortcuts.untypedInputs.has(element.type);
        return element instanceof HTMLTextAreaElement || (element instanceof HTMLElement && element.isContentEditable);
    }

    // #endregion

    // #region Actions - Recent Tabs

    /**
     * Hears the keys that step through recent tabs wherever the interface has
     * the keyboard, before the shell does, and every key let go, which the
     * switcher's release needs. A field recording keys and an open menu hear
     * every key themselves.
     */
    private listenForRecentTabs(): (() => void) | undefined {
        if (!this.session.shell) return undefined;
        const onKeyDown = (event: KeyboardEvent): void => this.recentTabKey(event);
        const onKeyUp = (event: KeyboardEvent): void => this.recentTabs.keyUp(event);
        globalThis.addEventListener("keydown", onKeyDown, true);
        globalThis.addEventListener("keyup", onKeyUp, true);
        return (): void => {
            globalThis.removeEventListener("keydown", onKeyDown, true);
            globalThis.removeEventListener("keyup", onKeyUp, true);
        };
    }

    private recentTabKey(event: KeyboardEvent): void {
        if (this.recentTabs.isHolding || event.repeat || KeyCapture.shared.isActive || this.menuLayer.isOpen) return;
        const binding = this.bindings.find(
            (candidate) =>
                candidate.command.recentTabDirection !== null &&
                candidate.keys !== null &&
                new ShortcutKeys(candidate.keys).matches(event),
        );
        if (!binding?.keys) return;
        event.preventDefault();
        event.stopPropagation();
        this.commands.run(binding.command, new ShortcutKeys(binding.keys));
    }

    // #endregion
}
