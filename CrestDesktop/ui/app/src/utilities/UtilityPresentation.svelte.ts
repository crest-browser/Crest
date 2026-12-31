import {
    type BrandColor,
    DownloadBadge,
    type DownloadBadgeState,
    EditedLibraryFilters,
    type LibraryChip,
    type LibraryFilterEdit,
    LibraryMenu,
    PickLibraryFilter,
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

/**
 * The Library's state a window's sidebar shares among its parts, as the
 * Mac's `BrowserUtilityPresentationState`: which of its views is open in
 * place of the shown Space's tabs, the search and filter chips saved for each
 * view while the Library stays open, the shown
 * Space's downloads badge, and the Library button, which a finished download
 * flies to. A view is asked of the core before it opens or takes another's
 * place, so it appears whole, its rows ready as it slides in; the badge shows
 * only the shown Space's own answer.
 */
export class UtilityPresentation {
    // #region Static Variables

    /** What draws the Library: its search and its pane. */
    private static readonly libraryParts = ".library-search, .library-pane";

    /** What a Space page beside the shown one, or a pane sliding away, holds out of reach. */
    private static readonly passingParts = "[inert], [aria-hidden='true']";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly downloadBadge: CoreAnswer<DownloadBadge>;
    private shown = $state.raw<UtilitySurface | null>(null);
    private readonly drafts = new Map<UtilitySurface, { text: string; chips: readonly LibraryChip[] }>();
    private selected = $state.raw<readonly LibraryChip[]>([]);
    private edits = Promise.resolve(this.selected);
    private searched = $state("");
    private trigger = $state.raw<HTMLButtonElement | null>(null);
    private prepared = $state.raw<PreparedAnswer<UtilityList> | null>(null);
    private opening = 0;

    /** The Library's views in the order its picker shows them, as the core ranks them. */
    public readonly libraryViews: readonly UtilitySurface[] = [...UtilitySurface.all].sort(
        (first, second) => first.libraryViewRank - second.libraryViewRank,
    );

    /** Advances when a file reaches this window's Library button. */
    public downloadArrival = $state(0);

    /** The Library's view open in place of the Space's tabs, or null while its tabs show. */
    public get surface(): UtilitySurface | null {
        return this.shown;
    }

    /** Whether the Library is open, which fills the Library button's symbol; switching views leaves it be. */
    public readonly isOpen = $derived(this.shown !== null);

    /** Replacing the draft also retires any pending edits to its previous chips. */
    public get chips(): readonly LibraryChip[] {
        return this.selected;
    }

    private set chips(chips: readonly LibraryChip[]) {
        this.selected = chips;
        this.edits = Promise.resolve(chips);
    }

    /** What the open list searches for. */
    public get searchText(): string {
        return this.searched;
    }

    /** Whether an open list's search can take Find, as the Mac's utility search does. */
    public get hasSearch(): boolean {
        return this.shown !== null;
    }

    /** Whether there is a search to clear. */
    public get hasSearchText(): boolean {
        return this.searched.length > 0;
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
        this.session = session;
        this.downloadBadge = new CoreAnswer(session, () => this.badgeQuestion());
        $effect(() => this.dismissOnPageFocus());
    }

    // #endregion

    // #region Actions - Lists

    /**
     * Opens `surface` with its own search and chips once the core has
     * answered for it; the list open meanwhile
     * stays whole until then.
     */
    public present(surface: UtilitySurface): void {
        if (this.shown === surface) return;
        void this.open(surface);
    }

    /** The answer the core gave `spaceId`'s `surface` before it opened, which its list shows until its own comes. */
    public preparedFor(spaceId: string, surface: UtilitySurface): UtilityListAnswer | null {
        const prepared = this.prepared;
        if (!prepared || prepared.question.spaceId !== spaceId) return null;
        return prepared.answer.surface === surface ? prepared.answer : null;
    }

    private async open(surface: UtilitySurface): Promise<void> {
        const ticket = ++this.opening;
        const space = this.space;
        const draft = this.drafts.get(surface);
        const text = draft?.text ?? "";
        const chips = draft?.chips ?? [];
        const question = space && UtilityListModel.question(this.session, space.id, surface, text, chips);
        const prepared = question ? await PreparedAnswer.ask(this.session.core, question).catch(() => null) : null;
        // Another edit can arrive while the previous one is in flight.
        // Put away the outgoing draft only once the queue has drained.
        let pending;
        do {
            pending = this.edits;
            await pending;
            if (ticket !== this.opening) return;
        } while (pending !== this.edits);
        this.prepared = prepared;
        if (this.shown) this.drafts.set(this.shown, { text: this.searched, chips: this.chips });
        this.shown = surface;
        this.chips = chips;
        this.searched = text;
    }

    /** Closes the open list, so the Space's tabs show again. */
    public dismiss(): void {
        this.opening += 1;
        if (this.shown === null) return;
        // The keyboard goes back to the button that opened it, rather than to nothing.
        if (document.activeElement?.closest(UtilityPresentation.libraryParts))
            this.trigger?.focus({ preventScroll: true });
        this.drafts.clear();
        this.chips = [];
        this.shown = null;
        this.prepared = null;
        this.searched = "";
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
        if (this.shown === null) return false;
        const field = [...document.querySelectorAll<HTMLInputElement>(".library-search-input")].find(
            (input) => !input.closest(UtilityPresentation.passingParts),
        );
        field?.focus();
        field?.select();
        return field !== undefined;
    }

    /** Applies a website choice only to the view and Space that presented it. */
    public filterWebsite(surface: UtilitySurface, spaceId: string | null, chip: LibraryChip): void {
        this.editFilters(surface, spaceId, PickLibraryFilter({ chip, fromWebsiteMenu: true }), null);
    }

    /** Apply edits in order, discarding a reply if its list closed or the person reset the filters meanwhile. */
    public editFilters(
        surface: UtilitySurface,
        spaceId: string | null,
        edit: LibraryFilterEdit,
        editing: LibraryChip | null,
    ): void {
        const profileId = this.space?.profileId;
        const current = (): boolean => {
            const space = this.space;
            return (
                this.shown === surface &&
                space !== null &&
                space.id === spaceId &&
                space.profileId === profileId &&
                !SpaceAccess.shared.isLocked(this.session.core, space)
            );
        };
        if (!current()) return;
        this.edits = this.edits.then(async (chips) => {
            if (chips !== this.selected || !current()) return chips;
            const question = EditedLibraryFilters({ surface, chips, editing, edit });
            const changed = await this.session.core.query(question).catch(() => null);
            if (!changed || chips !== this.selected || !current()) return chips;
            this.selected = changed;
            return changed;
        });
    }

    /** Searches the open list for `text`. */
    public search(text: string): void {
        this.searched = text;
    }

    public clearSearch(): void {
        this.searched = "";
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
        if (this.shown === null) return undefined;
        const dismiss = (event: FocusEvent): void => {
            if (event.target instanceof HTMLEmbedElement) this.dismiss();
        };
        document.addEventListener("focusin", dismiss);
        return () => document.removeEventListener("focusin", dismiss);
    }

    // #endregion
}
