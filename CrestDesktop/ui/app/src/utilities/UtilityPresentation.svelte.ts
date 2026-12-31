import { untrack } from "svelte";

import {
    type BrandColor,
    ChangeResponder,
    CloseWindowLibrary,
    DownloadBadge,
    type DownloadBadgeState,
    EditWindowLibrary,
    type LibraryChip,
    type LibraryDraft,
    type LibraryDraftChanged,
    type LibraryFilterEdit,
    LibraryMenu,
    SearchWindowLibrary,
    ShowWindowLibrary,
    type SpaceState,
    SpaceTextTone,
    SpaceWell,
    type UtilityList,
    type UtilityListAnswer,
    UtilitySurface,
} from "@crest/contracts";

import { BrandColorStyle } from "../appearance/BrandColorStyle";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { PreparedAnswer } from "../core/PreparedAnswer";
import type { Session } from "../Session";
import { SpaceAccess } from "../spaces/SpaceAccess";
import { UtilityListModel } from "./UtilityListModel.svelte";

/** Shows the active view of this window's Library and prepares its rows before sliding it in. */
export class UtilityPresentation extends ChangeResponder<void, LibraryDraftChanged> {
    // #region Static Variables

    /** What draws the Library: its search and its pane. */
    private static readonly libraryParts = ".library-search, .library-pane";

    /** What a Space page beside the shown one, or a pane sliding away, holds out of reach. */
    private static readonly passingParts = "[inert], [aria-hidden='true']";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly downloadBadge: CoreAnswer<DownloadBadge>;
    private draft = $state.raw<LibraryDraft | null>(null);
    /** Echo native input until the core answers the latest keystroke. */
    private typing = $state<string | null>(null);
    private edit = 0;
    private requested: UtilitySurface | null = null;
    private trigger = $state.raw<HTMLButtonElement | null>(null);
    private prepared = $state.raw<PreparedAnswer<UtilityList> | null>(null);
    /** Order presentation calls, so a dismissal can close even a view whose ID is still on its way. */
    private visit = Promise.resolve<LibraryDraft | null>(null);

    /** The Library's views in the order its picker shows them, as the core ranks them. */
    public readonly libraryViews: readonly UtilitySurface[] = [...UtilitySurface.all].sort(
        (first, second) => first.libraryViewRank - second.libraryViewRank,
    );

    /** Advances when a file reaches this window's Library button. */
    public downloadArrival = $state(0);

    /** The Library's view open in place of the Space's tabs, or null while its tabs show. */
    public get surface(): UtilitySurface | null {
        return this.draft?.surface ?? null;
    }

    public get viewId(): string | null {
        return this.draft?.id ?? null;
    }

    public readonly isOpen = $derived(this.surface !== null);

    public get chips(): readonly LibraryChip[] {
        return this.draft?.chips ?? [];
    }

    public get searchText(): string {
        return this.typing ?? this.draft?.searchText ?? "";
    }

    /** Whether an open list's search can take Find, as the Mac's utility search does. */
    public get hasSearch(): boolean {
        return this.surface !== null;
    }

    /** Whether there is a search to clear. */
    public get hasSearchText(): boolean {
        return this.searchText.length > 0;
    }

    /** The Library button while it is on screen, which a finished download flies to. */
    public get triggerButton(): HTMLButtonElement | null {
        return this.trigger;
    }

    /** The Space the window shows. */
    public get space(): SpaceState | null {
        this.session.coreVersion;
        const state = this.session.core.state;
        const shownSpaceId = state.windows.get(this.session.windowId)?.shownSpaceId;
        return shownSpaceId ? (state.workspaces.get(this.session.workspaceId)?.spaces.get(shownSpaceId) ?? null) : null;
    }

    /** The shown Space's downloads badge, once the core has answered for its profile. */
    public get badge(): DownloadBadgeState | null {
        const profileId = this.space?.profileId;
        return this.downloadBadge.answeredQuestion?.profileId === profileId ? this.downloadBadge.current : null;
    }

    /** The colour the badge and the download ring wear: the first of the shown Space's Background, as the core draws it. */
    public get badgeColor(): BrandColor {
        return this.space?.settings.paint.wells[SpaceWell.background.slot].picked.colors[0] ?? BrandColorStyle.indigo;
    }

    /** The tone the badge's count reads in over `badgeColor`, as the core draws it. */
    public get badgeTone(): SpaceTextTone {
        return this.space?.settings.paint.wells[SpaceWell.background.slot].textTone ?? SpaceTextTone.light;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session) {
        super();
        this.session = session;
        this.downloadBadge = new CoreAnswer(session, () => this.badgeQuestion());
        $effect(() => this.dismissOnPageFocus());
        $effect(() => {
            const draft = this.draft;
            if (!draft || this.owns(draft)) return;
            untrack(() => {
                this.dismiss();
                this.present(draft.surface);
            });
        });
    }

    // #endregion

    // #region Actions - Lists

    /**
     * Opens `surface` with its own search and chips once the core has
     * answered for it; the list open meanwhile
     * stays whole until then.
     */
    public present(surface: UtilitySurface): void {
        const space = this.space;
        if (
            surface === this.requested ||
            !space ||
            space.isDeleting ||
            SpaceAccess.shared.isLocked(this.session.core, space)
        )
            return;
        this.requested = surface;
        const request = ShowWindowLibrary({
            windowId: this.session.windowId,
            spaceId: space.id,
            profileId: space.profileId,
            surface,
        });
        this.visit = this.visit.then(() => this.reply(request));
        void this.open(this.visit);
    }

    /** The answer the core gave `spaceId`'s `surface` before it opened, which its list shows until its own comes. */
    public preparedFor(spaceId: string, surface: UtilitySurface): UtilityListAnswer | null {
        const prepared = this.prepared;
        if (!prepared || prepared.question.spaceId !== spaceId || !this.draft || !this.owns(this.draft)) return null;
        return prepared.answer.surface === surface ? prepared.answer : null;
    }

    public shows(space: SpaceState): boolean {
        return this.draft?.spaceId === space.id && this.draft.profileId === space.profileId;
    }

    private owns(draft: LibraryDraft): boolean {
        const space = this.space;
        return (
            space?.id === draft.spaceId &&
            space.profileId === draft.profileId &&
            !space.isDeleting &&
            !SpaceAccess.shared.isLocked(this.session.core, space)
        );
    }

    private async open(visit: Promise<LibraryDraft | null>): Promise<void> {
        const draft = await visit;
        if (visit !== this.visit) return;
        if (!draft || !this.owns(draft)) return this.dismiss();
        const question = UtilityListModel.question(
            this.session,
            draft.spaceId,
            draft.surface,
            draft.searchText,
            draft.chips,
        );
        const prepared = await PreparedAnswer.ask(this.session.core, question).catch(() => null);
        if (visit !== this.visit) return;
        if (!this.owns(draft)) return this.dismiss();
        this.prepared = prepared;
        this.draft = draft;
        this.typing = null;
    }

    /** Close the last view requested, even while another list is still on screen. */
    public dismiss(): void {
        if (!this.requested) return;
        this.requested = null;
        const shown = this.draft;
        this.visit = this.visit.then(async (opened) => {
            const viewId = (opened ?? shown)?.id;
            if (viewId)
                await this.session.core
                    .send(CloseWindowLibrary({ windowId: this.session.windowId, viewId }))
                    .catch(() => {});
            return null;
        });
        if (!shown) return;
        // The keyboard goes back to the button that opened it, rather than to nothing.
        if (document.activeElement?.closest(UtilityPresentation.libraryParts))
            this.trigger?.focus({ preventScroll: true });
        this.draft = null;
        this.prepared = null;
        this.typing = null;
    }

    // #endregion

    // #region Actions - Menus

    /** What the core is asked for the Library button's menu in the shown Space, or null before it shows one. */
    public libraryMenu(): LibraryMenu | null {
        const space = this.space;
        if (!space) return null;
        const { workspaceId, windowId } = this.session;
        return LibraryMenu({ workspaceId, windowId, spaceId: space.id });
    }

    // #endregion

    // #region Actions - Search

    /** Gives the open Library's search the keyboard, as Find does while it is open; answers whether one took it. */
    public focusSearch(): boolean {
        if (this.surface === null) return false;
        const field = [...document.querySelectorAll<HTMLInputElement>(".library-search-input")].find(
            (input) => !input.closest(UtilityPresentation.passingParts),
        );
        field?.focus();
        field?.select();
        return field !== undefined;
    }

    /** A late menu or field cannot replace the answer to a newer edit. */
    public accept(draft: LibraryDraft): void {
        if (draft.id === this.draft?.id && draft.revision > this.draft.revision && this.owns(draft)) this.draft = draft;
    }

    public editFilters(viewId: string | null, edit: LibraryFilterEdit, editing: LibraryChip | null): void {
        if (viewId) void this.update(EditWindowLibrary({ windowId: this.session.windowId, viewId, editing, edit }));
    }

    public search(text: string): void {
        const draft = this.draft;
        if (!draft || !this.owns(draft)) return;
        this.typing = text;
        void this.update(SearchWindowLibrary({ windowId: this.session.windowId, viewId: draft.id, text }));
    }

    public clearSearch(): void {
        this.search("");
    }

    private async update(intent: EditWindowLibrary | SearchWindowLibrary): Promise<void> {
        const ticket = ++this.edit;
        const draft = await this.reply(intent);
        if (ticket === this.edit && this.viewId === intent.viewId) this.typing = null;
        if (draft) this.accept(draft);
    }

    private async reply(
        intent: ShowWindowLibrary | EditWindowLibrary | SearchWindowLibrary,
    ): Promise<LibraryDraft | null> {
        const changes = await this.session.core.send(intent).catch(() => []);
        for (const change of changes) {
            const reply = this.respond(change);
            if (reply?.windowId === this.session.windowId) return reply.draft;
        }
        return null;
    }

    public override libraryDraftChanged(change: LibraryDraftChanged): LibraryDraftChanged {
        return change;
    }

    // #endregion

    // #region Actions - Trigger

    /** A document reached the Library button. */
    public recordDownloadArrival(): void {
        this.downloadArrival++;
    }

    /** Keeps `button` as the one a finished download flies to while it is on screen. */
    public attachTrigger(button: HTMLButtonElement): () => void {
        this.trigger = button;
        return () => {
            if (this.trigger === button) this.trigger = null;
        };
    }

    // #endregion

    // #region Actions - Window

    private badgeQuestion(): DownloadBadge | null {
        const space = this.space;
        return space ? DownloadBadge({ profileId: space.profileId }) : null;
    }

    /** A click on the page puts the Library away, as the Mac's web content interaction does. */
    private dismissOnPageFocus(): (() => void) | undefined {
        if (this.surface === null) return undefined;
        const dismiss = (event: FocusEvent): void => {
            if (event.target instanceof HTMLEmbedElement) this.dismiss();
        };
        document.addEventListener("focusin", dismiss);
        return () => document.removeEventListener("focusin", dismiss);
    }

    // #endregion
}
