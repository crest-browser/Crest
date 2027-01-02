import { untrack } from "svelte";
import { SvelteMap } from "svelte/reactivity";

import {
    type BrowserCommand,
    type CommandContext,
    type CommandReading,
    CommandReadings as CommandReadingsQuestion,
} from "@crest/contracts";

import { CoreAnswer } from "../core/CoreAnswer.svelte";
import type { CoreConnection } from "../Session";

// #region Types

/** The fields used by layout buttons. */
type ButtonReading = Pick<CommandReading, "availability" | "isOn" | "title">;

// #endregion

/**
 * What each command would do now in one window, as the Mac's
 * `CommandReadingsModel` holds them: the core reads them all in one answer,
 * asked again when what the window says of itself or a change the question
 * names moves one. The last answer stays drawn until the next arrives.
 */
export class CommandReadings {
    // #region Variables

    private readonly answer: CoreAnswer<CommandReadingsQuestion>;
    private readonly byCommand = new SvelteMap<BrowserCommand, ButtonReading>();

    // #endregion

    // #region Constructors

    /** Reads the commands where `context` says, which is asked again as what it read changes. */
    public constructor(session: CoreConnection, context: () => CommandContext) {
        this.answer = new CoreAnswer(session, () => CommandReadingsQuestion({ context: context(), only: null }));
        $effect(() => {
            const readings = this.answer.current;
            untrack(() => this.take(readings ?? []));
        });
    }

    // #endregion

    // #region Actions - Reading

    /** What `command` would do now, or null before the first answer and where this device does not offer it. */
    public of(command: BrowserCommand): ButtonReading | null {
        return this.byCommand.get(command) ?? null;
    }

    /** A changed page should redraw only the controls whose own reading changed. */
    private take(readings: readonly CommandReading[]): void {
        for (const { call, availability, isOn, title } of readings) {
            const previous = this.byCommand.get(call.command);
            if (previous?.availability === availability && previous.isOn === isOn && previous.title === title) continue;
            this.byCommand.set(call.command, { availability, isOn, title });
        }
        if (this.byCommand.size <= readings.length) return;
        const offered = new Set(readings.map((reading) => reading.call.command));
        for (const command of this.byCommand.keys()) {
            if (!offered.has(command)) this.byCommand.delete(command);
        }
    }

    // #endregion
}
