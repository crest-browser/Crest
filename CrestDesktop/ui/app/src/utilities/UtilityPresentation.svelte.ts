import { getAbortSignal, untrack } from "svelte";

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
    type LibraryVisit,
    SearchWindowLibrary,
    ShowWindowLibrary,
    type SpaceState,
    SpaceTextTone,
    SpaceWell,
    UtilityList,
    type UtilityListAnswer,
    type UtilityListSections,
    UtilitySurface,
} from "@crest/contracts";

import { BrandColorStyle } from "../appearance/BrandColorStyle";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { PreparedAnswer } from "../core/PreparedAnswer";
import type { Session } from "../Session";
import { SpaceAccess } from "../spaces/SpaceAccess";
import { DownloadBadgeRefresh } from "./Library/DownloadBadgeRefresh";
import { LibraryRefresh } from "./Library/LibraryRefresh";

/** Shows the active view of this window's Library and prepares its rows before sliding it in. */
export class UtilityPresentation extends ChangeResponder<void, LibraryDraftChanged> {
    // #region Static Variables

    public static readonly libraryViews: readonly UtilitySurface[] = UtilitySurface.all.toSorted(
        (first, second) => first.libraryViewRank - second.libraryViewRank,
    );

    private static readonly searchDebounceMs = 60;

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
    private listing = $state.raw<LibraryDraft | null>(null);
    private opening: UtilityList | null = null;
    public readonly refreshScope: LibraryRefresh;
    private readonly rows: CoreAnswer<UtilityList>;
    private pages = $state.raw<UtilityListAnswer | null>(null);
    private applied = $state.raw<UtilityList | null>(null);
    private loading: UtilityList | null = null;
    /** Order presentation calls, so a dismissal can close even a view whose ID is still on its way. */
    private visit = Promise.resolve<LibraryDraft | null>(null);

    /** A prepared page and every pane that presents it share the same answer. */
    public get answer(): UtilityListAnswer | null {
        const draft = this.draft;
        return draft && this.owns(draft) && this.applied?.visit?.viewId === draft.visit.viewId ? this.pages : null;
    }

    /** Only the acknowledged, visible edit can supply actions during typing. */
    public get reviewed(): LibraryVisit | null {
        const visit = this.draft?.visit;
        return visit &&
            this.typing === null &&
            this.applied === this.rows.answeredQuestion &&
            this.answer &&
            this.applied?.visit === visit &&
            this.rows.isFresh
            ? visit
            : null;
    }

    /** Advances when a file reaches this window's Library button. */
    public downloadArrival = $state(0);

    /** A new search keeps the offscreen previews on the same surface. */
    public readonly surface = $derived(this.draft?.surface ?? null);

    public get viewId(): string | null {
        return this.draft?.visit.viewId ?? null;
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
        this.refreshScope = new LibraryRefresh(session.core.state);
        this.downloadBadge = new CoreAnswer(session, () => this.badgeQuestion(), null, new DownloadBadgeRefresh());
        this.rows = new CoreAnswer<UtilityList>(session, () => this.listQuestion(), null, this.refreshScope);
        $effect(() => void this.replace(this.rows.answeredQuestion, this.rows.current, getAbortSignal()));
        $effect(() => this.searchAfterTyping());
        $effect(() => this.refreshOnTime());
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

    /** Use local calendar boundaries even across a daylight-saving change. */
    public question(spaceId: string, surface: UtilitySurface, visit: LibraryVisit | null): UtilityList {
        const now = new Date();
        return UtilityList({
            workspaceId: this.session.workspaceId,
            spaceId,
            surface,
            now,
            localMidnight: new Date(now.getFullYear(), now.getMonth(), now.getDate()),
            nextLocalMidnight: new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1),
            utcOffsetMinutes: -now.getTimezoneOffset(),
            visit,
            page: null,
        });
    }

    /** Keep the scrolled list mounted while restoring its previous depth. */
    private async replace(
        question: UtilityList | null,
        result: UtilityListAnswer | null,
        signal: AbortSignal,
    ): Promise<void> {
        while (result && "sections" in result && result.next?.page?.isRestoring) {
            const page = await this.session.core.query(result.next).catch(() => null);
            if (signal.aborted || this.rows.answeredQuestion !== question) return;
            if (!page || !("sections" in page)) break;
            result = this.join(result, page);
        }
        this.applied = question;
        this.pages = result;
    }

    private join(previous: UtilityListSections, page: UtilityListSections): UtilityListSections {
        const sections = [...previous.sections];
        const last = sections.at(-1);
        const [first, ...rest] = page.sections;
        if (last && first && last.id === first.id) {
            sections[sections.length - 1] = { ...last, rows: [...last.rows, ...first.rows] };
            sections.push(...rest);
        } else sections.push(...page.sections);
        return { ...previous, sections, next: page.next };
    }

    public async loadMore(previous: UtilityListSections): Promise<void> {
        const next = previous.next;
        if (!next || next === this.loading || previous !== this.answer || !this.reviewed) return;
        this.loading = next;
        try {
            const page = await this.session.core.query(next).catch(() => null);
            if (previous !== this.answer || !this.reviewed) return;
            if (!page || !("sections" in page)) {
                this.rows.refresh();
                return;
            }
            this.pages = this.join(previous, page);
        } finally {
            if (this.loading === next) this.loading = null;
        }
    }

    /** Leave the previous rows in place until typing rests. Filters and a
     * cleared field ask immediately. An opening already brought its answer. */
    private searchAfterTyping(): (() => void) | undefined {
        const draft = this.draft;
        if (!draft || this.typing !== null || this.listing?.visit === draft.visit) return undefined;
        const ask = (): void => {
            this.listing = draft;
        };
        if (!draft.searchText || draft.searchText === this.listing?.searchText) {
            ask();
            return undefined;
        }
        const timer = setTimeout(ask, UtilityPresentation.searchDebounceMs);
        return () => clearTimeout(timer);
    }

    /** Adopt the exact question asked while the page slid in. Each
     * subsequent refresh samples the clock again, including a refresh
     * brought on by a new visit or a download. */
    private listQuestion(): UtilityList | null {
        const draft = this.listing;
        if (!draft) return null;
        const prepared = this.opening;
        this.opening = null;
        return prepared?.visit === draft.visit ? prepared : this.question(draft.spaceId, draft.surface, draft.visit);
    }

    /** The core knows when a rolling filter or the next local midnight
     * changes this answer. An empty list needs no timer. */
    private refreshOnTime(): (() => void) | undefined {
        const next = this.answer?.refreshesAt;
        if (!next || !this.reviewed) return undefined;
        const timer = setTimeout(() => this.rows.refresh(), Math.max(100, next.getTime() - Date.now()));
        return () => clearTimeout(timer);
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
        const question = this.question(draft.spaceId, draft.surface, draft.visit);
        const prepared = await PreparedAnswer.ask(this.session.core, question).catch(() => null);
        if (visit !== this.visit) return;
        if (!this.owns(draft)) return this.dismiss();
        this.listing = draft;
        this.opening = question;
        if (prepared) this.rows.hold(prepared);
        this.draft = draft;
        this.typing = null;
    }

    /** Close the last view requested, even while another list is still on screen. */
    public dismiss(): void {
        if (!this.requested) return;
        this.requested = null;
        const shown = this.draft;
        this.visit = this.visit.then(async (opened) => {
            const viewId = (opened ?? shown)?.visit.viewId;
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
        this.listing = null;
        this.opening = null;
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
        if (
            draft.visit.viewId === this.draft?.visit.viewId &&
            draft.visit.revision > this.draft.visit.revision &&
            this.owns(draft)
        )
            this.draft = draft;
    }

    public editFilters(viewId: string | null, edit: LibraryFilterEdit, editing: LibraryChip | null): void {
        if (viewId) void this.update(EditWindowLibrary({ windowId: this.session.windowId, viewId, editing, edit }));
    }

    public search(text: string): void {
        const draft = this.draft;
        if (!draft || !this.owns(draft)) return;
        this.typing = text;
        void this.update(SearchWindowLibrary({ windowId: this.session.windowId, viewId: draft.visit.viewId, text }));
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
            if (reply?.draft.visit.windowId === this.session.windowId) return reply.draft;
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
