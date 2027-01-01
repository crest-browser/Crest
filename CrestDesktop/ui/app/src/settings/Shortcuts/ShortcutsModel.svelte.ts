import { untrack } from "svelte";

import {
    ApplyShortcutEdit,
    type Change,
    ChangeResponder,
    ClearRecordedShortcut,
    type KeyCap,
    type KeyCombination,
    type MenuReply,
    ReadShortcutSettings,
    SettingsLabel,
    type ShortcutEdit,
    ShortcutFilter,
    type ShortcutQuestion,
    type ShortcutQuestionAsked,
    type ShortcutRecording,
    ShortcutRowMenu,
    type ShortcutsChanged,
    type ShortcutSettingsList,
    type ShortcutSettingsRow,
    type ShortcutsPageSnapshot,
    TextFormat,
    TextJoinStyle,
} from "@crest/contracts";

import { ShortcutKeys } from "../../core/ShortcutKeys";
import type { MenuChoiceScope } from "../../shell/ContextMenu/CoreMenuPresenter";
import type { MenuPoint } from "../../shell/ContextMenu/MenuLayer.svelte";
import type { SettingsCommits } from "../SettingsCommits";
import { KeyRecorder, type NativeRecorder } from "./KeyRecorder";

// #region Types

/** The editor needs only these commands, queries and row replies from a window. */
export interface ShortcutSession {
    readonly initial?: ReadShortcutSettings;
    readonly initialTop?: number;
    readonly capture?: NativeRecorder;
    readonly core: {
        query(question: ReadShortcutSettings): Promise<ShortcutSettingsList>;
        send(intent: ApplyShortcutEdit): Promise<readonly Change[]>;
        sendQuietly(intent: ClearRecordedShortcut): Promise<boolean>;
    };
    shortcuts(): ShortcutsChanged | ShortcutsPageSnapshot | null;
}

export interface ShortcutMenus {
    open(point: MenuPoint, question: ShortcutRowMenu, scope: MenuChoiceScope): Promise<void>;
}

/** The search that found the rows. A change of offered commands starts a new search. */
interface ShortcutSearch {
    readonly text: string;
    readonly filter: ShortcutFilter;
    readonly keys: KeyCombination | null;
    readonly offered: string;
}

// #endregion

/**
 * The editor keeps keyboard focus and the search's place. The core supplies the
 * rows, validates edits and returns questions to the row that asked.
 */
export class ShortcutsModel extends ChangeResponder {
    // #region Variables

    private readonly session: ShortcutSession;
    private readonly menus: ShortcutMenus;
    private readonly commits: SettingsCommits;

    private searched = $state("");
    private chosenFilter = $state.raw(ShortcutFilter.everything);
    private keySearch = $state.raw<{ keys: KeyCombination | null } | null>(null);
    private waiting = $state(false);
    private recordingNow = $state.raw<ShortcutRecording | null>(null);
    private asked = $state.raw<ShortcutQuestion | null>(null);
    private spoken = $state("");

    private found = $state.raw<ShortcutSettingsList | null>(null);
    private lastSearch: ShortcutSearch | null = null;
    private searches = 0;
    private changes = 0;
    private awaitsReset = false;
    private readonly snapshot = $derived.by(() => this.session.shortcuts());
    private readonly offered = $derived.by(() => {
        const snapshot = this.snapshot;
        if (!snapshot) return "";
        const names =
            "offered" in snapshot
                ? snapshot.offered.map((command) => command.name)
                : snapshot.bindings.map(({ command }) => command.name);
        return names.join();
    });
    private readonly request: ShortcutSearch = $derived({
        text: this.keySearch && !this.keySearch.keys ? "" : this.searched,
        filter: this.chosenFilter,
        keys: this.keySearch?.keys ?? null,
        offered: this.offered,
    });

    public readonly rowKeys: KeyRecorder;
    public readonly searchKeys: KeyRecorder;

    public readonly groups = $derived(this.found?.groups ?? []);

    public get search(): string {
        return this.searched;
    }

    public set search(text: string) {
        if (text === this.searched) return;
        this.searched = text;
        this.stopAsking();
    }

    public get filter(): ShortcutFilter {
        return this.chosenFilter;
    }

    public set filter(filter: ShortcutFilter) {
        if (filter === this.chosenFilter) return;
        this.chosenFilter = filter;
        this.waiting = false;
        this.keySearch = null;
        this.stopAsking();
    }

    public get findsByKeys(): boolean {
        return this.keySearch !== null;
    }

    public get waitingForKeys(): boolean {
        return this.waiting;
    }

    public get keysFound(): readonly KeyCap[] | null {
        return this.keySearch?.keys ? (this.found?.searchedCaps ?? null) : null;
    }

    public get recording(): ShortcutRecording | null {
        return this.recordingNow;
    }

    public get question(): ShortcutQuestion | null {
        return this.asked;
    }

    public get announcement(): string {
        return this.spoken;
    }

    public get canResetAll(): boolean {
        return Boolean(this.found?.resetAll);
    }

    public get emptyTitle(): string {
        if (this.keySearch) return SettingsLabel.noActionUsesKeys.text;
        if (!this.searched.trim()) return this.chosenFilter.emptyTitle;
        return TextFormat.shared.format(SettingsLabel.noResultsForQuery.text, [this.searched]);
    }

    // #endregion

    // #region Constructors

    public constructor(session: ShortcutSession, menus: ShortcutMenus, commits: SettingsCommits) {
        super();
        this.session = session;
        this.menus = menus;
        this.commits = commits;
        const capture = session.capture?.bind(session);
        this.rowKeys = new KeyRecorder(
            {
                receive: (keys) => this.record(keys),
                clear: () => this.clearRecorded(),
                end: () => (this.recordingNow = null),
            },
            capture,
        );
        this.searchKeys = new KeyRecorder(
            {
                receive: (keys) => {
                    this.keySearch = { keys };
                    this.waiting = !!capture;
                },
                end: () => this.endKeySearch(),
            },
            capture,
        );
        if (session.initial) {
            const { text, filter, keys } = session.initial;
            this.searched = text;
            this.chosenFilter = filter;
            if (keys) this.keySearch = { keys };
        }
        let top = session.initialTop;
        $effect(() => {
            if (top && this.found) {
                window.scrollTo(0, top);
                top = 0;
            }
        });
        $effect(() => {
            const request = this.request;
            const shortcuts = this.snapshot;
            if (shortcuts) untrack(() => void this.find(request, this.awaitsReset && !shortcuts.isCustomized));
        });
        $effect(() => () => {
            this.searches++;
            this.changes++;
        });
    }

    // #endregion

    // #region Actions - Searching

    public toggleKeySearch(): void {
        this.stopAsking();
        if (this.keySearch) {
            this.waiting = false;
            this.keySearch = null;
            return;
        }
        this.filter = ShortcutFilter.everything;
        this.keySearch = { keys: null };
        this.waiting = true;
    }

    public resumeKeySearch(): void {
        this.stopAsking();
        this.waiting = true;
    }

    private endKeySearch(): void {
        this.waiting = false;
        if (!this.keySearch?.keys) this.keySearch = null;
    }

    /** Keep matches after an edit so its row stays in place. Reset All refreshes the search too. */
    private async find(search: ShortcutSearch, reset: boolean): Promise<void> {
        const current = ++this.searches;
        const { text, filter, keys } = search;
        const keeping = !reset && search === this.lastSearch ? (this.found?.matches ?? null) : null;
        const found = await this.session.core.query(ReadShortcutSettings({ text, filter, keys, keeping }));
        if (current !== this.searches) return;
        this.lastSearch = search;
        this.found = found;
        if (reset) this.awaitsReset = false;
        if (found.searchedCaps && !keeping) {
            const titles = found.groups.flatMap((group) => group.rows.map((row) => row.title));
            this.announce(found.searchedCaps, titles.length > 0 ? titles : [SettingsLabel.noActionUsesKeys.text]);
        }
    }

    // #endregion

    // #region Actions - Recording

    public toggleRecording(row: ShortcutSettingsRow): void {
        if (!row.recording) return;
        if (this.recordingNow?.rowId === row.id) this.recordingNow = null;
        else this.beginRecording(row.recording);
    }

    private beginRecording(recording: ShortcutRecording): void {
        this.endKeySearch();
        this.stopAsking();
        this.recordingNow = recording;
    }

    private record(keys: KeyCombination | null): void {
        const recording = this.recordingNow;
        if (recording)
            void this.send({ subject: recording.subject, keys, restoresDefault: false, confirmedRevision: null });
    }

    private clearRecorded(): void {
        const recording = this.recordingNow;
        this.recordingNow = null;
        if (recording) void this.session.core.sendQuietly(ClearRecordedShortcut({ subject: recording.subject }));
    }

    // #endregion

    // #region Actions - Changes

    public reset(row: ShortcutSettingsRow): void {
        if (row.reset) void this.send(row.reset);
    }

    public requestResetAll(): void {
        const question = this.found?.resetAll;
        if (!question) return;
        this.stopAsking();
        this.awaitsReset = true;
        this.commits.commit(question);
    }

    /** Only this edit's answer may ask the question, while the person is still here. */
    private async send(edit: ShortcutEdit): Promise<void> {
        this.stopAsking();
        const current = this.changes;
        const changes = await this.session.core.send(ApplyShortcutEdit({ edit }));
        if (current === this.changes) for (const change of changes) this.respond(change);
    }

    public override shortcutQuestionAsked(answer: ShortcutQuestionAsked): void {
        this.ask(answer.question);
    }

    // #endregion

    // #region Actions - Questions

    public answerQuestion(): void {
        const question = this.asked;
        if (!question) return;
        if (question.replacement) void this.send(question.replacement);
        else this.beginRecording(question.recording);
    }

    public cancelQuestion(): void {
        this.asked = null;
    }

    private ask(question: ShortcutQuestion): void {
        this.asked = question;
        this.announce(question.caps, [question.message]);
    }

    private stopAsking(): void {
        this.changes++;
        this.recordingNow = null;
        this.asked = null;
        this.awaitsReset = false;
    }

    private announce(caps: readonly KeyCap[], parts: readonly string[]): void {
        this.spoken = TextFormat.shared.join(TextJoinStyle.comma, [ShortcutKeys.spokenText(caps), ...parts]);
    }

    // #endregion

    // #region Actions - Menu

    public openMenuAt(row: ShortcutSettingsRow, event: MouseEvent): void {
        event.preventDefault();
        event.stopPropagation();
        this.openMenu(row, event);
    }

    public openMenuBelow(row: ShortcutSettingsRow, button: HTMLElement): void {
        const bounds = button.getBoundingClientRect();
        this.openMenu(row, { clientX: bounds.right, clientY: bounds.bottom, endsAtPoint: true });
    }

    private openMenu(row: ShortcutSettingsRow, point: MenuPoint): void {
        const command = row.recording?.subject.command;
        if (!command) return;
        const label = TextFormat.shared.format(SettingsLabel.shortcutActionsForCommand.text, [row.title]);
        const { clientX, clientY, endsAtPoint } = point;
        const model = this;
        const current = this.changes;
        void this.menus.open({ clientX, clientY, endsAtPoint, label }, ShortcutRowMenu({ command }), {
            get isCurrent() {
                return current === model.changes;
            },
            didReply: (reply) => this.follow(reply),
        });
    }

    private follow(reply: MenuReply): void {
        if (!("recording" in reply)) return;
        this.stopAsking();
        if (reply.recording) this.beginRecording(reply.recording);
        if (reply.question) this.ask(reply.question);
    }

    // #endregion
}
