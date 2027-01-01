import {
    type ApplyShortcutEdit,
    type ClearRecordedShortcut,
    PageMessageName,
    readMenuReplied,
    readShortcutCapture,
    readShortcutQuestionAsked,
    type ReadShortcutSettings,
    readShortcutSettingsList,
    readShortcutsPageSnapshot,
    type ShortcutQuestionAsked,
    type ShortcutRowMenu,
    type ShortcutSettingsList,
    type ShortcutsPageSnapshot,
    type WireReader,
    WireWriter,
    writeIntent,
    writeReadShortcutSettings,
    writeShortcutCaptureRequest,
    writeShortcutMenuRequest,
} from "@crest/contracts";

import type { SettingsCommits } from "../settings/SettingsCommits";
import { SettingsControlView } from "../settings/SettingsControlView";
import type { RecordedKeys } from "../settings/Shortcuts/KeyRecorder";
import type { ShortcutMenus, ShortcutSession } from "../settings/Shortcuts/ShortcutsModel.svelte";
import ShortcutsSurface from "../settings/Shortcuts/ShortcutsSurface.svelte";
import type { MenuChoiceScope } from "../shell/ContextMenu/CoreMenuPresenter";
import type { MenuPoint } from "../shell/ContextMenu/MenuLayer.svelte";
import type { PageConnection } from "./PageConnection";

/** Shortcut queries, edits and native input belonging to one Settings document. */
export class ShortcutsPage implements ShortcutSession, ShortcutMenus {
    // #region Variables

    private readonly page: PageConnection;
    private active?: AbortController;
    public readonly initialTop: number;
    private snapshot = $state.raw<ShortcutsPageSnapshot>();
    private first?: ShortcutSettingsList;
    public readonly core = this;

    public get initial(): ReadShortcutSettings | undefined {
        return this.snapshot?.initial;
    }

    // #endregion

    // #region Constructors

    public constructor(page: PageConnection, top: number) {
        this.page = page;
        this.initialTop = top;
    }

    // #endregion

    // #region Actions - Reading

    public read(reader: WireReader): void {
        const snapshot = readShortcutsPageSnapshot(reader);
        this.first = snapshot.revision === 0 ? readShortcutSettingsList(reader) : undefined;
        this.snapshot = snapshot;
    }

    public view(commits: SettingsCommits): SettingsControlView {
        return SettingsControlView.unframed(ShortcutsSurface, { session: this, menus: this, commits });
    }

    public shortcuts(): ShortcutsPageSnapshot | null {
        return this.snapshot ?? null;
    }

    public async query(question: ReadShortcutSettings): Promise<ShortcutSettingsList> {
        const { first, initial } = this;
        this.first = undefined;
        if (
            first &&
            initial &&
            question.text === initial.text &&
            question.filter === initial.filter &&
            question.keys === initial.keys &&
            !question.keeping
        )
            return first;
        const writer = new WireWriter();
        writeReadShortcutSettings(writer, question);
        return this.page.exchange(PageMessageName.query, writer, readShortcutSettingsList);
    }

    // #endregion

    // #region Actions - Edits

    public async send(intent: ApplyShortcutEdit): Promise<readonly ShortcutQuestionAsked[]> {
        const writer = new WireWriter();
        writeIntent(writer, intent);
        return this.page.exchange(PageMessageName.choose, writer, (reader) =>
            reader.remaining ? [readShortcutQuestionAsked(reader)] : [],
        );
    }

    public async sendQuietly(intent: ClearRecordedShortcut): Promise<boolean> {
        const writer = new WireWriter();
        writeIntent(writer, intent);
        return this.page.exchange(PageMessageName.choose, writer, () => true);
    }

    // #endregion

    // #region Actions - Native controls

    public async open(point: MenuPoint, menu: ShortcutRowMenu, scope: MenuChoiceScope): Promise<void> {
        const writer = new WireWriter();
        writeShortcutMenuRequest(writer, { menu, x: point.clientX, y: point.clientY });
        const answer = await this.page.exchange(PageMessageName.menu, writer, (reader) =>
            reader.remaining ? readMenuReplied(reader) : null,
        );
        if (answer && scope.isCurrent) scope.didReply?.(answer.reply);
    }

    public capture(control: HTMLElement, recorded: RecordedKeys): () => void {
        this.active?.abort();
        const wait = new AbortController();
        this.active = wait;
        const visibility = new IntersectionObserver(
            ([entry]) => {
                if (entry.intersectionRatio < 0.2 && !wait.signal.aborted) recorded.end();
            },
            { threshold: 0.2 },
        );
        visibility.observe(control);
        control.focus({ preventScroll: true });
        void this.listen(control, recorded, wait.signal).catch(() => {
            if (!wait.signal.aborted) recorded.end();
        });
        return () => {
            visibility.disconnect();
            if (wait.signal.aborted) return;
            wait.abort();
            void this.page.exchange(PageMessageName.record, new WireWriter(), () => undefined).catch(() => undefined);
        };
    }

    /** A search continues to take keys, a row takes one combination. */
    private async listen(control: HTMLElement, recorded: RecordedKeys, signal: AbortSignal): Promise<void> {
        const { left, top, width, height } = control.getBoundingClientRect();
        let writer = new WireWriter();
        writeShortcutCaptureRequest(writer, { canClear: !!recorded.clear, left, top, width, height });
        let message = PageMessageName.record;
        do {
            const result = await this.page.exchange(message, writer, (reader) =>
                reader.remaining ? readShortcutCapture(reader) : null,
            );
            if (signal.aborted) return;
            if (!result) return recorded.end();
            if (result.clears) return recorded.clear?.();
            recorded.receive(result.keys);
            message = PageMessageName.nextKey;
            writer = new WireWriter();
        } while (!recorded.clear && !signal.aborted);
    }

    // #endregion
}
