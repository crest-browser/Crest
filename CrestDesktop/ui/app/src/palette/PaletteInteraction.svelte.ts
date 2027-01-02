import {
    type AddressCompletion,
    type BrowserCommand,
    type CommandPageFacts,
    type CommitPalettePick,
    type Intent,
    isQueryRefreshedBy,
    type PaletteAcceptMove,
    type PaletteCommandMove,
    type PaletteCommitMove,
    type PaletteCopyMove,
    type PaletteFrame,
    type PaletteKey,
    type PaletteKeyChoice,
    PaletteMatches,
    PaletteMatchesStatics,
    type PaletteMove,
    type PaletteMovePerformer,
    type PaletteNarrowMove,
    type PaletteNativeOpenMove,
    type PaletteNextMove,
    type PaletteOpenExternalMove,
    type PaletteOrigin,
    type PaletteProviderChip,
    type PaletteRankedGroup,
    type PaletteRankedRow,
    type PaletteRemoteReply,
    type PaletteSettingsMove,
    type PaletteSpaceMove,
    PaletteUnfiltered,
    performPaletteMove,
    type RememberPalettePick,
    type SettingsDestination,
    type ShortcutModifiers,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../Session";
import { SpaceAccess } from "../spaces/SpaceAccess";
import { CompletionEditing, type CompletionInsertion } from "./CompletionEditing";
import { PaletteKeyActions } from "./PaletteKeyActions";
import { PaletteSuggestionFetch } from "./PaletteSuggestionFetch";

// #region Types

/** Window services used by the core's palette moves. */
export interface PaletteHost {
    /** The connection owning the palette's origin. */
    readonly session: Session;
    /** The exact projected mask for the modifiers held at this instant. */
    readonly held: ShortcutModifiers;
    /** The live command state of the page this palette speaks for. */
    readonly pageFacts?: CommandPageFacts | null;
    /** Whether the model still has the source its answer speaks for. */
    hasOrigin(model: PaletteInteraction): boolean;
    /** Whether the given model may act now. */
    canAct(model: PaletteInteraction): boolean;
    /** Puts the model away when it is the window overlay. */
    dismissModel(model: PaletteInteraction): void;
    /** Runs a command through the window and reports acceptance. */
    runCommand(command: BrowserCommand): Promise<boolean>;
    /** Requests the Settings page through the window and reports acceptance. */
    openSettings(destination: SettingsDestination): boolean | Promise<boolean>;
    /** Copies a literal answer through the window clipboard. */
    copy(text: string): void;
    /** Commits once at the pager handoff. */
    showSpace(move: PaletteSpaceMove): Promise<boolean>;
    /** Opens an address where only the window can, such as a Quick Window, and reports acceptance. */
    openNatively(move: PaletteNativeOpenMove): Promise<boolean>;
}

/** A native field that owns the DOM range and keyboard focus. */
export interface PaletteField {
    /** Applies the edit and reports the resulting native state. */
    applyCompletion(insertion: CompletionInsertion): void;
    /** Replaces the value and reports its native selection. */
    replaceText(text: string, selectAll?: boolean): void;
    /** Takes the keyboard with everything in the field selected. */
    selectAll(): void;
}

interface PaletteRank {
    readonly revision: number;
    readonly question: PaletteMatches;
}

interface PaletteKeyPress {
    /** The first rank requested for the edit at keydown. */
    readonly revision: number;
    /** The source's access when the key was pressed. */
    readonly access: PaletteSourceAccess;
    /** The move as pressed, including its original modifiers. */
    readonly key: PaletteKey;
    readonly mask: ShortcutModifiers;
}

interface PaletteSourceAccess {
    /** Whether the source belongs to private browsing. */
    readonly isPrivate: boolean;
    /** Whether the source Space requires unlocking. */
    readonly isLocked: boolean;
}

// #endregion

/** Holds one palette's edit, typed frame and current selection, as BrowserCommandPaletteModel does on the Mac. */
export class PaletteInteraction implements PaletteMovePerformer {
    // #region Variables

    private readonly host: PaletteHost;
    private readonly editor: CompletionEditing;
    private readonly suggestions: PaletteSuggestionFetch;
    private readonly stop: () => void;
    private frame = $state.raw<PaletteFrame | null>(null);
    private ranked = $state.raw<readonly PaletteRankedRow[]>([]);
    private edit = $state(0);
    private editRevision = $state(0);
    private shownRevision = $state<number | null>(null);
    private chosen = $state.raw<PaletteRankedRow | undefined>(undefined);
    private entered = $state.raw<PaletteNarrowMove | null>(null);
    private field = $state.raw<PaletteField | null>(null);
    private requested: PaletteMatches | null;
    /** The latest row key waiting for its edit's first rank. */
    private heldKey: PaletteKeyPress | null;
    private rankInFlight: boolean;
    private refreshPending: boolean;
    private pendingRank: PaletteRank | null;
    private closed: boolean;
    private installingEntry: boolean;
    private committing: boolean;
    private revision: number;
    /** What the field held as the palette opened, or its page's address since. Paste and Go is offered beside it. */
    private openedWith: string;
    /** The clipboard's text as the palette opened, where Paste and Go offers it. */
    private pasteboard: string | null;

    /** The origin frozen when this palette was created. */
    public readonly origin: PaletteOrigin;

    /** The native editor's most recent committed text. */
    public text = $state("");

    /** Changes only when keyboard movement may need to scroll the list. */
    public keyboardRevision = $state(0);

    /** The frame's ordered groups. */
    public get groups(): readonly PaletteRankedGroup[] {
        return this.frame?.groups ?? [];
    }

    /** Rows in keyboard order. */
    public get rows(): readonly PaletteRankedRow[] {
        return this.ranked;
    }

    /** The highlighted row in the drawn frame. */
    public get selected(): PaletteRankedRow | undefined {
        return this.chosen;
    }

    /** The only row the core lets Return run with the list hidden. */
    public get location(): PaletteRankedRow | undefined {
        const index = this.frame?.locationIndex;
        return index == null ? undefined : this.ranked[index];
    }

    /** A model-driven replacement can dispatch a native input event synchronously. */
    public get isReplacingText(): boolean {
        return this.installingEntry;
    }

    /** Whether the drawn frame answers the current edit. */
    public get hasCurrentFrame(): boolean {
        return this.shownRevision === this.editRevision;
    }

    /** The offered chips in their core order. */
    public get chips(): readonly PaletteProviderChip[] {
        if (this.entered) return [];
        return this.frame?.providerChips ?? [];
    }

    /** The search, including its field labels and the filter for the next query. */
    public get search(): PaletteNarrowMove | null {
        return this.entered;
    }

    /** A swipe preview ranks a read-only stand-in for the card that will take focus. */
    private get interactive(): boolean {
        return !this.origin.surface.usesRememberedTabAsStandIn;
    }

    /** Whether the field is empty or still holds what it opened with, so Paste and Go may show. */
    private get offersPasteboard(): boolean {
        return this.text.length === 0 || this.text === this.openedWith;
    }

    /** The completion continued to the present edit. */
    public get completion(): AddressCompletion | null {
        void this.edit;
        return this.editor.completion(this.text);
    }

    /** The Tab glyph that accompanies the drawn frame's provider chips. */
    public get tabWithoutCompletion(): PaletteMove | null {
        return this.frame?.tab.withoutCompletion ?? null;
    }

    /** The frame's choice for the caret and the presently visible completion. */
    public get tab(): PaletteMove | null {
        void this.edit;
        if (!this.hasCurrentFrame || !this.frame) return null;
        if (!this.editor.isAtEnd) return this.frame.tab.awayFromEnd;
        return this.completion ? this.frame.tab.withCompletion : this.frame.tab.withoutCompletion;
    }

    // #endregion

    // #region Constructors

    /** Starts ranking while the host lays out the field. */
    public constructor(host: PaletteHost, origin: PaletteOrigin, text: string) {
        this.host = host;
        this.origin = origin;
        this.text = text;
        this.editor = new CompletionEditing();
        this.requested = null;
        this.heldKey = null;
        this.rankInFlight = false;
        this.refreshPending = false;
        this.pendingRank = null;
        this.closed = false;
        this.installingEntry = false;
        this.committing = false;
        this.revision = 0;
        this.openedWith = text;
        this.pasteboard = null;
        this.suggestions = new PaletteSuggestionFetch(host.session.shell, host.session.core, this);
        this.stop = host.session.core.state.subscribe((changes) => {
            const key = this.heldKey;
            if (key && !this.keepsKeySource(key)) this.dropKey();
            const asked = this.requested;
            if (asked && changes.some((change) => isQueryRefreshedBy(asked, change))) {
                const belongs = this.revision;
                queueMicrotask(() => {
                    if (!this.isCurrent(belongs) || this.committing || this.pendingRank) return;
                    this.refreshPending = true;
                    this.rankNext();
                });
            }
        });
        this.ask();
    }

    // #endregion

    // #region Actions - Editing

    /** Binds the field that makes and reports DOM edits. */
    public attach(field: PaletteField | null): void {
        this.field = field;
    }

    /** Updates native facts and starts ranking each committed edit once. */
    public update(text: string, start: number, end: number, composing: boolean): void {
        const couldPropose = this.editor.canPropose(this.text);
        if (!this.editor.update(text, start, end, composing)) return;
        this.edit += 1;
        if (composing || this.installingEntry) return;
        if (text !== this.text) {
            this.chosen = this.ranked[0];
            this.text = text;
            this.ask();
            return;
        }
        if (couldPropose !== this.editor.canPropose(text)) this.ask();
    }

    /**
     * Takes the clipboard's text as the palette opened, `text`, which the core
     * offers as Paste and Go while the field is empty or still holds what it
     * opened with, as the Mac's palette offers the pasteboard it read.
     */
    public offerPasteboard(text: string | null): void {
        if (this.closed || !text || text.length > PaletteMatchesStatics.maximumPasteboardAddressLength) return;
        this.pasteboard = text;
        if (!this.offersPasteboard) return;
        if (this.heldKey) {
            this.refreshPending = true;
            return;
        }
        this.ask();
    }

    /** Gives the field the keyboard with everything in it selected, a draft too, as opening its address again does. */
    public selectForEditing(): void {
        if (!this.closed && !this.editor.isComposing) this.field?.selectAll();
    }

    /** Hides the offer for the current edit. */
    public rejectCompletion(): void {
        if (this.closed) return;
        if (this.editor.reject()) this.edit += 1;
    }

    /** Accepts the visible completion without waiting for the next frame. */
    public acceptCompletion(): boolean {
        const completion = this.completion;
        if (!completion || !this.field) return false;
        this.rejectCompletion();
        this.field.applyCompletion(this.editor.insertion(completion));
        this.rejectCompletion();
        return true;
    }

    /** Fills the selected row's full URL into the field for editing, leaving any active narrowing. */
    public fillSelectedAddress(): boolean {
        if (this.closed || !this.hasCurrentFrame || !this.editor.isAtEnd || !this.field) return false;
        const row = this.chosen ?? this.ranked[0];
        const address = row?.editableAddress;
        if (!address) return false;
        this.replace(null, address, true);
        return true;
    }

    public restoreOpeningAddress(): boolean {
        if (this.text === this.openedWith && !this.entered) return false;
        this.replace(null, this.openedWith, true, true);
        return true;
    }

    /**
     * Takes the page's new `address` as the one to go back to, and shows it
     * where `replaces` allows and the field still holds the old one, all of it
     * selected. A placed caret stays, as a draft does.
     */
    public followAddress(address: string, replaces: boolean): void {
        if (this.closed || !address || address === this.openedWith || !this.host.hasOrigin(this)) return;
        const untouched = this.text === this.openedWith && !this.entered && this.editor.selectsAll;
        this.openedWith = address;
        if (replaces && untouched && this.field) this.replace(null, address, true, true);
    }

    /** Leaves narrowing and preserves the field's text. */
    public leaveScope(): boolean {
        if (!this.entered) return false;
        this.replace(null, this.text);
        return true;
    }

    private replace(
        search: PaletteNarrowMove | null,
        text: string,
        suppressCompletion = false,
        selectAll = false,
    ): void {
        this.entered = search;
        if (text !== this.text) this.chosen = this.ranked[0];
        this.text = text;
        this.editor.offer(null);
        this.rejectCompletion();
        this.installingEntry = true;
        this.field?.replaceText(text, selectAll);
        this.installingEntry = false;
        if (suppressCompletion) this.rejectCompletion();
        this.ask();
    }

    // #endregion

    // #region Actions - Lifetime

    /** Whether the answer belongs to the open interaction and its exact edit revision. */
    public isCurrent(revision: number): boolean {
        return !this.closed && this.revision === revision && this.host.hasOrigin(this);
    }

    /** Releases pending work when the palette is discarded. */
    public close(): void {
        this.closed = true;
        this.stop();
        this.dropKey();
        this.pendingRank = null;
        this.refreshPending = false;
        this.shownRevision = null;
        this.revision += 1;
    }

    /** Dismisses the window overlay. The embedded field stays in place. */
    public dismiss(): void {
        this.host.dismissModel(this);
    }

    private canPerform(): boolean {
        return (
            this.interactive && !this.closed && !this.committing && !this.editor.isComposing && this.host.canAct(this)
        );
    }

    /** Reads the palette's source access only while a key is being held. */
    private getSourceAccess(): PaletteSourceAccess | null {
        const { core, workspaceId, windowId } = this.host.session;
        if (core.state.windows.get(windowId)?.workspaceId !== workspaceId) return null;
        const workspace = core.state.workspaces.get(workspaceId);
        const space = workspace?.spaces.get(this.origin.spaceId);
        return workspace && space
            ? { isPrivate: workspace.kind.isPrivate, isLocked: SpaceAccess.shared.isLocked(core, space) }
            : null;
    }

    /** Cancels a waiting key when its tab, Space or access changes. */
    private keepsKeySource(key: PaletteKeyPress): boolean {
        const access = this.getSourceAccess();
        return (
            access?.isPrivate === key.access.isPrivate &&
            access.isLocked === key.access.isLocked &&
            this.host.canAct(this)
        );
    }

    private question(remote: PaletteRemoteReply | null = null): PaletteMatches {
        return PaletteMatches({
            origin: this.origin,
            text: this.text,
            narrowing: this.entered?.narrowing ?? PaletteUnfiltered(),
            allowsCompletion: this.editor.canPropose(this.text),
            pasteboard: this.offersPasteboard ? this.pasteboard : null,
            remote,
            pageFacts: this.host.pageFacts ?? null,
            externalApplicationName: null,
        });
    }

    /** Requests a new edit after a text, completion permission or narrowing change. */
    private ask(): void {
        if (this.closed) return;
        this.refreshPending = false;
        this.dropKey();
        this.queueRank();
        this.editRevision = this.revision;
        this.rankNext();
    }

    private queueRank(): void {
        const question = this.question();
        this.requested = question;
        this.pendingRank = { revision: ++this.revision, question };
    }

    private rankNext(): void {
        if (this.closed || this.rankInFlight) return;
        // History and page updates can refresh the same edit. Give it its first
        // frame before sending the refresh so opening takes only one answer.
        if (!this.pendingRank && this.refreshPending && !this.heldKey) {
            this.refreshPending = false;
            this.queueRank();
        }
        const rank = this.pendingRank;
        if (!rank) return;
        this.pendingRank = null;
        this.rankInFlight = true;
        void this.answer(rank).finally(() => {
            this.rankInFlight = false;
            this.rankNext();
        });
    }

    /** Installs the current rank or clears it when the core refuses the question. */
    private async answer(rank: PaletteRank): Promise<void> {
        const { question, revision } = rank;
        try {
            const frame = await this.host.session.core.query(question);
            if (!this.isCurrent(revision)) return;
            this.install(frame, revision);
            if (frame.suggestionAddress && this.interactive && !this.refreshPending && this.isCurrent(revision)) {
                const effective = this.requested ?? question;
                void this.merge(effective, frame.suggestionAddress, revision);
            }
        } catch (error: unknown) {
            if (!(error instanceof CoreRejection)) throw error;
            if (!this.isCurrent(revision)) return;
            if (this.heldKey?.revision === revision) this.dropKey();
            this.frame = null;
            this.ranked = [];
            this.chosen = undefined;
            this.shownRevision = null;
            this.editor.offer(null);
            this.edit += 1;
            const providerName = this.entered?.provider?.name;
            const enabled = this.host.session.core.state.search?.enabled;
            if (providerName && enabled && !enabled.some((provider) => provider.name === providerName))
                this.leaveScope();
        }
    }

    private async merge(question: PaletteMatches, address: string, revision: number): Promise<void> {
        try {
            const remote = await this.suggestions.reply(address, revision);
            if (!remote || !this.isCurrent(revision)) return;
            const merged = await this.host.session.core.query({ ...question, remote });
            if (!this.isCurrent(revision)) return;
            const selected = this.chosen;
            this.frame = merged;
            this.ranked = merged.groups.flatMap((group) => group.rows);
            this.chosen = this.ranked.find((row) => row.id === selected?.id);
        } catch (error: unknown) {
            if (!(error instanceof CoreRejection)) throw error;
        }
    }

    /** Publishes the rank and consumes the key for that edit's first answer. */
    private install(frame: PaletteFrame, revision: number): void {
        const selected = this.hasCurrentFrame ? this.chosen : undefined;
        const resting = !this.text && !this.entered && this.origin.surface.followsWindow;
        const position = resting ? (selected?.index ?? 0) : 0;
        const rows = frame.groups.flatMap((group) => group.rows);
        this.frame = frame;
        this.ranked = rows;
        this.chosen = rows.find((row) => row.id === selected?.id) ?? rows[Math.min(position, rows.length - 1)];
        this.shownRevision = this.editRevision;
        this.entered = frame.search;
        this.editor.offer(frame.continuation);
        this.edit += 1;
        if (frame.enteredText !== null && this.interactive) {
            this.dropKey();
            this.text = frame.enteredText;
            this.editor.offer(null);
            this.rejectCompletion();
            this.installingEntry = true;
            this.field?.replaceText(frame.enteredText);
            this.installingEntry = false;
            this.requested = this.question();
        }
        const key = this.heldKey;
        if (key?.revision !== revision) return;
        this.dropKey();
        if (this.isCurrent(revision) && this.keepsKeySource(key)) new PaletteKeyActions(this, key.mask).take(key.key);
    }

    // #endregion

    // #region Actions - Selection

    /** Follows one of the current row's keyboard destinations. */
    public step(destination: (row: PaletteRankedRow) => number): void {
        if (!this.canPerform()) return;
        this.rejectCompletion();
        if (!this.hasCurrentFrame || !this.rows.length) return;
        this.chosen = this.chosen ? this.rows[destination(this.chosen)] : this.rows[0];
        this.keyboardRevision += 1;
    }

    /** Selects only a row object from the current frame. */
    public hover(row: PaletteRankedRow): void {
        if (!this.canPerform()) return;
        this.rejectCompletion();
        if (!this.hasCurrentFrame || this.rows[row.index] !== row) return;
        this.chosen = row;
    }

    /** Chooses the row's exact modifier mask, or falls back to its primary move. */
    public choice(row: PaletteRankedRow, mask: ShortcutModifiers = this.host.held): PaletteKeyChoice {
        return row.alternates.find((choice) => choice.modifiers === mask) ?? row.primary;
    }

    /** Activates the row only while it belongs to the current frame. */
    public activate(row: PaletteRankedRow, mask?: ShortcutModifiers): void {
        if (this.rows[row.index] !== row) return;
        this.perform(this.choice(row, mask).move);
    }

    /** Runs a current frame move. */
    public perform(move: PaletteMove): void {
        if (this.hasCurrentFrame && this.canPerform()) performPaletteMove(move, this);
    }

    /** Keep the original modifiers for a key that needs the first answer to this edit. */
    public press(key: PaletteKey): boolean {
        if (!this.canPerform()) return false;
        const mask = this.host.held;
        if (!key.waitsForAnswer || this.hasCurrentFrame) return new PaletteKeyActions(this, mask).take(key);
        const access = this.getSourceAccess();
        if (access) this.heldKey = { revision: this.editRevision, access, key, mask };
        return true;
    }

    /** Forgets the current row when the core provided a forget operation. */
    public forget(): boolean {
        const intent = this.chosen?.forget;
        if (!intent || !this.hasCurrentFrame || !this.canPerform()) return false;
        const current = this.revision;
        void this.commit(intent).then((accepted) => {
            if (accepted && this.isCurrent(current)) this.ask();
        });
        return true;
    }

    /** Releases a held key without performing it. */
    private dropKey(): void {
        this.heldKey = null;
    }

    // #endregion

    // #region Actions - Moves

    /** Accepts the field's current continuation. */
    public paletteAcceptMove(_move: PaletteAcceptMove): void {
        this.acceptCompletion();
    }

    /** Runs the window command and learns only after acceptance. */
    public paletteCommandMove(move: PaletteCommandMove): void {
        void this.runCommand(move);
    }

    private async runCommand(move: PaletteCommandMove): Promise<void> {
        this.committing = true;
        try {
            if (!(await this.host.runCommand(move.command))) return;
            this.dismiss();
            await this.remember(move.remember);
        } finally {
            this.committing = false;
        }
    }

    /** Commits the row through the core and dismisses on acceptance. */
    public paletteCommitMove(move: PaletteCommitMove): void {
        void this.commitAndDismiss(move.commit);
    }

    /** Copies the core's literal answer. */
    public paletteCopyMove(move: PaletteCopyMove): void {
        this.host.copy(move.text);
        this.dismiss();
    }

    // Only a Quick Window attached to a browser gets these handoffs.
    public paletteNativeTabMove(): void {}
    public paletteNativeArchiveMove(): void {}
    public paletteNativeSpaceMove(): void {}

    /** Opens the address where the window opens it natively, and remembers the pick once it has. */
    public paletteNativeOpenMove(move: PaletteNativeOpenMove): void {
        void this.openNatively(move);
    }

    /** External-application handoff is not yet wired on the desktop shell. */
    public paletteOpenExternalMove(_move: PaletteOpenExternalMove): void {}

    private async openNatively(move: PaletteNativeOpenMove): Promise<void> {
        this.committing = true;
        try {
            if (!(await this.host.openNatively(move))) return;
            this.dismiss();
            await this.remember(move.remember);
        } finally {
            this.committing = false;
        }
    }

    /** Advances selection within the frame. */
    public paletteNextMove(_move: PaletteNextMove): void {
        this.step((row) => row.next);
    }

    /** Enters the search with the filter the core supplied. */
    public paletteNarrowMove(move: PaletteNarrowMove): void {
        this.replace(move, "");
    }

    /** Opens the named Settings page through its presenter. */
    public async paletteSettingsMove(move: PaletteSettingsMove): Promise<void> {
        this.committing = true;
        try {
            if (!(await this.host.openSettings(move.destination))) return;
            this.dismiss();
            await this.remember(move.remember);
        } finally {
            this.committing = false;
        }
    }

    /** Slides to a Space and sends the core's commit at handoff. */
    public paletteSpaceMove(move: PaletteSpaceMove): void {
        this.committing = true;
        void this.host
            .showSpace(move)
            .then((accepted) => {
                if (accepted) this.dismiss();
            })
            .finally(() => {
                this.committing = false;
            });
    }

    private async commitAndDismiss(intent: CommitPalettePick): Promise<void> {
        if (await this.commit(intent)) this.dismiss();
    }

    private async commit(intent: Intent): Promise<boolean> {
        this.committing = true;
        try {
            await this.host.session.core.send(intent);
            return true;
        } catch (error: unknown) {
            if (!(error instanceof CoreRejection)) throw error;
            return false;
        } finally {
            this.committing = false;
        }
    }

    private async remember(intent: RememberPalettePick | null): Promise<void> {
        if (!intent) return;
        const revision = this.revision;
        const accepted = await this.commit(intent);
        if (accepted && this.isCurrent(revision)) this.ask();
    }

    // #endregion
}
