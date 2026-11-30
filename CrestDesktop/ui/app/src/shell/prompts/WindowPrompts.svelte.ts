import { untrack } from "svelte";
import { SvelteSet } from "svelte/reactivity";

import {
    AnswerDownloadDestination,
    AnswerWindowPrompt,
    type Intent,
    performPromptMove,
    type PromptMove,
    WindowPromptQueue,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../../boot";
import { CoreAnswer } from "../../core/CoreAnswer.svelte";
import type { Downloads } from "../../Downloads.svelte";
import type { PromptedQuestions, WindowQuestions } from "../questions/WindowQuestions.svelte";
import { PermissionChoice } from "./PermissionChoice.svelte";
import { PromptAnswering } from "./PromptAnswering";
import type { PromptForm } from "./PromptForm";
import { PromptPlaces } from "./PromptPlaces";
import type { PromptQuestion } from "./PromptQuestion";
import { SheetFields } from "./SheetFields";
import type { WaitingPermission } from "./WaitingPermission";

/**
 * The prompts waiting on the person in one window, as the core lists them
 * (`WindowPromptQueue`), each where its surface says it shows, as the Mac's
 * `CorePromptHost` and `BrowserDialogPresenter` show them: the questions the
 * window's sheet asks, one at a time in the order asked; each page's
 * permission request in its Site Controls; and a download's destination,
 * which the shell's chooser answers. The core says which window and Space
 * each belongs to and lists one only while the window shows it, so a prompt
 * shows only in its own window, goes when its tab or Space is put away and
 * comes back, with empty fields, when it is shown again. An answer goes only
 * inside `AnswerWindowPrompt` for this window, once, and a prompt that has
 * left the queue for any reason takes its surface and its fields with it.
 */
export class WindowPrompts implements PromptedQuestions {
    // #region Static Variables

    /** Each window's prompts, by the session it is open over. */
    private static readonly windows = new WeakMap<Session, WindowPrompts>();

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly downloads: Downloads;
    private readonly queue: CoreAnswer<WindowPromptQueue>;
    /** Each listed sheet prompt's fields, kept while it is listed so a fresh answer from the core leaves them be. */
    private readonly fields: Map<string, SheetFields>;
    /** Each listed permission request's remember switch. */
    private readonly choices: Map<string, PermissionChoice>;
    /** The prompts answered here whose settlement has not arrived, which show nowhere meanwhile. */
    private readonly answering: SvelteSet<string>;
    /** The destination questions handed to the shell's chooser, which is asked once for each until it replies. */
    private readonly choosing: Set<string>;
    private readonly places: PromptPlaces;

    /** The question the window's sheet asks now: the oldest listed one not already answered here. */
    public get sheet(): PromptQuestion | null {
        return this.places.sheets.find((question) => !this.answering.has(question.key)) ?? null;
    }

    // #endregion

    // #region Constructors

    /** The prompts of the window open over `session`, whose sheet questions `questions` asks. */
    public constructor(session: Session, questions: WindowQuestions, downloads: Downloads) {
        this.session = session;
        this.downloads = downloads;
        this.fields = new Map();
        this.choices = new Map();
        this.answering = new SvelteSet();
        this.choosing = new Set();
        this.queue = new CoreAnswer(session, () => WindowPromptQueue({ windowId: session.windowId }));
        this.places = $derived(new PromptPlaces(this, this.queue.current?.waiting ?? []));
        WindowPrompts.windows.set(session, this);
        questions.present(this);
        $effect(() => this.follow(this.places));
    }

    // #endregion

    // #region Actions - Lookup

    /** The prompts of the window `session` is open over, once that window is built. */
    public static of(session: Session): WindowPrompts | undefined {
        return WindowPrompts.windows.get(session);
    }

    /** The permission request waiting in the Site Controls of the page `pageId` names, or null. */
    public permissionOn(pageId: string): WaitingPermission | null {
        const waiting = this.places.permissions.get(pageId);
        return waiting && !this.answering.has(waiting.promptId) ? waiting : null;
    }

    /** The fields of the sheet prompt `promptId` names, the same ones for as long as it is listed. */
    public fieldsOf(promptId: string): SheetFields {
        const known = this.fields.get(promptId);
        if (known) return known;
        const fields = new SheetFields();
        this.fields.set(promptId, fields);
        return fields;
    }

    /** The remember switch of the permission request `promptId` names, starting as `remembers`. */
    public choiceOf(promptId: string, remembers: boolean): PermissionChoice {
        const known = this.choices.get(promptId);
        if (known) return known;
        const choice = new PermissionChoice(remembers);
        this.choices.set(promptId, choice);
        return choice;
    }

    // #endregion

    // #region Actions - Answering

    /**
     * The person pressed a button of the prompt `promptId` names, which
     * makes `move` with what `form` holds. A press on a prompt this window
     * no longer lists, or one already answered, does nothing.
     */
    public answer(promptId: string, move: PromptMove, form: PromptForm): void {
        if (this.answering.has(promptId) || !this.places.listed.has(promptId)) {
            form.clear();
            return;
        }
        this.answering.add(promptId);
        performPromptMove(move, new PromptAnswering(this, promptId, form));
    }

    /**
     * Sends `intent`, which answers the prompt `promptId` names. A refusal
     * changes nothing and says only which prompt and window, so the prompt
     * shows again while it still waits; nothing else is caught.
     */
    public send(promptId: string, intent: Intent): void {
        void this.session.core.send(intent).then(
            () => undefined,
            (error: unknown) => {
                this.answering.delete(promptId);
                if (!(error instanceof CoreRejection)) throw error;
            },
        );
    }

    /**
     * The shell's chooser answered where the file of the download the
     * destination question `promptId` names goes, `path`, or that the person
     * cancelled, null. It goes to the core only while this window still lists
     * the question; a late reply is dropped.
     */
    public destinationChosen(promptId: string, path: string | null): void {
        this.choosing.delete(promptId);
        if (!this.places.listed.has(promptId) || this.answering.has(promptId)) return;
        this.answering.add(promptId);
        const answer = AnswerDownloadDestination({ promptId, path });
        this.send(promptId, AnswerWindowPrompt({ windowId: this.session.windowId, answer }));
    }

    // #endregion

    // #region Actions - Following

    /**
     * Follows each answer the core gives: a prompt no longer listed takes
     * its fields, its switch and its answered mark with it, and each new
     * destination question goes to the shell's chooser.
     */
    private follow(places: PromptPlaces): void {
        untrack(() => {
            for (const [promptId, fields] of this.fields) {
                if (places.listed.has(promptId)) continue;
                fields.clear();
                this.fields.delete(promptId);
            }
            for (const promptId of this.choices.keys()) if (!places.listed.has(promptId)) this.choices.delete(promptId);
            for (const promptId of this.answering) if (!places.listed.has(promptId)) this.answering.delete(promptId);
            for (const destination of places.destinations) {
                if (this.choosing.has(destination.routed.promptId)) continue;
                this.choosing.add(destination.routed.promptId);
                this.downloads.chooseDestination(this, destination);
            }
        });
    }

    // #endregion
}
