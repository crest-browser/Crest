import { untrack } from "svelte";

import {
    ApplyShortcutEdit,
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
    type ShortcutSettingsList,
    type ShortcutSettingsRow,
    TextFormat,
    TextJoinStyle,
} from "@crest/contracts";

import { ShortcutKeys } from "../../core/ShortcutKeys";
import type { Session } from "../../Session";
import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
import type { MenuPoint } from "../../shell/ContextMenu/MenuLayer.svelte";
import type { SettingsCommits } from "../SettingsCommits";
import { KeyRecorder } from "./KeyRecorder";

// #region Types

/** The search that found the rows. A change of offered commands starts a new search. */
interface ShortcutSearch {
    readonly text: string;
    readonly filter: ShortcutFilter;
    readonly keys: KeyCombination | null;
    readonly offered: string;
}

// #endregion

/**
 * The shortcut settings, as the Mac's BrowserShortcutSettingsModel. The
 * page keeps keyboard focus and the search's place. The core supplies the
 * rows, validates edits and returns questions to the row that asked.
 */
export class ShortcutsModel extends ChangeResponder {
    // #region Variables

    private readonly session: Session;
    private readonly menus: CoreMenuPresenter;
    private readonly commits: SettingsCommits;

    private searched = $state("");
    private chosenFilter = $state.raw(ShortcutFilter.everything);
    private keySearch = $state.raw<{ keys: KeyCombination | null } | null>(null);
    private recordingNow = $state.raw<ShortcutRecording | null>(null);
    private asked = $state.raw<ShortcutQuestion | null>(null);
    private spoken = $state("");

    private found = $state.raw<ShortcutSettingsList | null>(null);
    private lastSearch: ShortcutSearch | null = null;
    private searches = 0;
    private changes = 0;
    private awaitsReset = false;
    private readonly bindings = $derived.by(() => this.session.shortcuts()?.bindings);
    private readonly offered = $derived(this.bindings?.map(({ command }) => command.name).join() ?? "");
    private readonly request: ShortcutSearch = $derived({
        text: this.keySearch ? "" : this.searched,
        filter: this.chosenFilter,
        keys: this.keySearch?.keys ?? null,
        offered: this.offered,
    });

    public readonly rowKeys = new KeyRecorder({
        receive: (keys) => this.record(keys),
        clear: () => this.clearRecorded(),
        end: () => (this.recordingNow = null),
    });
    public readonly searchKeys = new KeyRecorder({
        receive: (keys) => (this.keySearch = { keys }),
        end: () => this.endKeySearch(),
    });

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
        this.keySearch = null;
        this.stopAsking();
    }

    public get findsByKeys(): boolean {
        return this.keySearch !== null;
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

    public constructor(session: Session, menus: CoreMenuPresenter, commits: SettingsCommits) {
        super();
        this.session = session;
        this.menus = menus;
        this.commits = commits;
        $effect(() => {
            const request = this.request;
            const shortcuts = this.session.shortcuts();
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
            this.keySearch = null;
            return;
        }
        this.filter = ShortcutFilter.everything;
        this.keySearch = { keys: null };
    }

    private endKeySearch(): void {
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

    private record(keys: KeyCombination): void {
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
