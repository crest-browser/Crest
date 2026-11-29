import type { ShellNoticeKind } from "./ShellEngineNoticeKind";

/**
 * This installed build and where its updates come from, as packaging wrote
 * them beside the engine (`update.json`): its version and build number, the
 * channel it was packaged for, and the folder its feeds are in.
 */
export interface ShellUpdateSettings {
    readonly version: string;
    readonly build: number;
    readonly channel: string;
    readonly feedBase: string;
}

/**
 * A precision touchpad's scroll over the interface with the phases the system
 * gave it, which the page's wheel events leave out: blink's
 * WebMouseWheelEvent phase flags, the DOM wheel event's deltas, the place in
 * the interface, all in CSS pixels, and when, in seconds on the engine's clock.
 */
export interface ShellWheel {
    readonly phase: number;
    readonly momentumPhase: number;
    readonly deltaX: number;
    readonly deltaY: number;
    readonly x: number;
    readonly y: number;
    readonly time: number;
}

/** The window around the interface, which the interface draws the buttons of. */
export interface ShellFrame {
    readonly maximized: boolean;
    readonly fullscreen: boolean;
    /** Whether this is the window in use. */
    readonly active: boolean;
}

/** Who the shell says this interface is. */
export interface ShellHello {
    readonly window: string;
    readonly userData: string;
    readonly frame?: ShellFrame;
    /** Whether this is the window a launch opens before the core names the saved window it is. */
    readonly launch?: boolean;
    /** Whether a precision touchpad's phases arrive (`onWheel`), as an engine that predates them never says. */
    readonly wheelPhases?: boolean;
}

/**
 * A key the window binds to one of its commands, and who answers it while a
 * focused page or field uses it too, as the core's shortcut preference says.
 */
export interface ShellShortcut {
    /** The command's name, which `onShortcut` hears. */
    readonly command: string;
    /** The key's Windows virtual-key code, as Chromium's accelerators match keys. */
    readonly key: number;
    readonly control: boolean;
    readonly shift: boolean;
    readonly alt: boolean;
    /** The command runs before a focused page sees the key. */
    readonly beforePage: boolean;
    /** A quick second press of keys a page kept runs the command. */
    readonly secondPress: boolean;
    /** The keys edit text, so a focused page or field sees them first. */
    readonly yieldsToText: boolean;
}

/**
 * What a fetch brought: the response's status, 0 when none arrived; its text,
 * null unless a 2xx response brought UTF-8; its validators; and whether it
 * grew past the longest list the core keeps.
 */
export interface ShellFetched {
    readonly status: number;
    readonly text: string | null;
    readonly entityTag: string | null;
    readonly lastModified: string | null;
    readonly tooLarge: boolean;
}

/** What Crest's Chromium shell calls into the interface (`crest_desktop_ui.h`). */
export interface ShellCallbacks {
    crestCoreReply?: (id: number, status: number, bytes: string) => void;
    crestCoreChanges?: (status: number, bytes: string) => void;
    crestEnginePresentation?: (bytes: string) => void;
    crestUnavailable?: (feature: number) => void;
    crestWindowState?: (state: ShellFrame) => void;
    crestShortcut?: (command: string) => void;
    crestPageKept?: (command: string) => void;
    crestCloseRequested?: (last: boolean, stack: readonly string[], pages: readonly string[]) => void;
    crestEngineNotice?: (message: string, kind: ShellNoticeKind) => void;
    crestWheel?: (
        phase: number,
        momentumPhase: number,
        deltaX: number,
        deltaY: number,
        x: number,
        y: number,
        time: number,
    ) => void;
    crestOpenExternal?: (urls: readonly string[], stack: readonly string[]) => void;
    crestUpdateProgress?: (received: number, total: number) => void;
}
