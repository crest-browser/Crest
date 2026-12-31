import { untrack } from "svelte";
import type { TransitionConfig } from "svelte/transition";

import {
    AcknowledgeDownloads,
    type ArchiveUtilityRow,
    type HistoryUtilityRow,
    type LibraryLayout,
    LibraryPageChoice,
    LibraryRowMenu,
    type LibraryVisit,
    type SpaceState,
    type UtilityList,
    type UtilityListAnswer,
    type UtilityListSections,
    UtilitySurface,
} from "@crest/contracts";
import { motion } from "@crest/design";

import { Presence } from "../animation/Presence";
import { Timed } from "../animation/Timed";
import { CoreAnswer } from "../core/CoreAnswer.svelte";
import { KeyboardKey } from "../core/KeyboardKey";
import type { Downloads } from "../Downloads.svelte";
import type { Session } from "../Session";
import type { CoreMenuPresenter, MenuChoiceScope } from "../shell/ContextMenu/CoreMenuPresenter";
import { UtilityAnswerView } from "./UtilityAnswerView";
import type { UtilityPresentation } from "./UtilityPresentation.svelte";
import { UtilityRowView } from "./UtilityRowView";
import type { UtilityView } from "./UtilityView";

// #region Types

/** Which way a view's page slides as it comes or goes, read as Svelte runs its transition. */
interface PageSlide {
    /** 1 for the page coming in and -1 for the one leaving. */
    readonly toward: number;
    /** Whether the page coming in stands after the one leaving, so it comes in from the trailing side. */
    readonly forward: boolean;
}

// #endregion

/**
 * One Space's Library in its sidebar page, matching the Mac's
 * `BrowserSidebarUtilityCoordinator`: it asks the core's `UtilityList` for the
 * window's open view, search and filter, waits out typing before it searches,
 * refreshes when the core says time changes the answer, and acknowledges the
 * Space's downloads while Downloads shows them. It lays the list out in rows
 * or tiles, as the person chose for every window.
 */
export class UtilityListModel {
    // #region Variables

    /** The components that draw the list's rows. */
    public readonly rows: UtilityRowView;

    /** The components that draw the list's rows as tiles. */
    public readonly tiles: UtilityRowView;
    private readonly session: Session;
    private readonly presentation: UtilityPresentation;
    private readonly space: SpaceState;
    private readonly menus: CoreMenuPresenter;
    /** Whether the list's Space is the one the window shows, not a page beside it that a swipe would bring in. */
    private readonly isShown: () => boolean;
    private attached = true;
    private readonly answers: UtilityAnswerView;
    private readonly preview: CoreAnswer<UtilityList>;
    /** The list this one opened as, which it keeps showing while it closes. */
    private readonly opened: UtilitySurface;
    /** Where the view whose page shows stands among the Library's views, which the next page slides in beside. */
    private shownRank: number;
    /** Whether the page coming in stands after the one leaving, so it comes in from the trailing side. */
    private slidesForward = true;

    /** Adjacent Space previews must never acknowledge a download. */
    private readonly unacknowledged = $derived.by(() =>
        this.isShown() && this.presentation.shows(this.space) && this.presentation.surface?.readsDownloads
            ? this.presentation.badge?.newestUnacknowledgedId
            : null,
    );

    /** The list shown. */
    public get surface(): UtilitySurface {
        return this.presentation.surface ?? this.opened;
    }

    /** A Space beside the one on screen gets a read-only preview. */
    public get visit(): LibraryVisit | null {
        return this.isShown() && this.presentation.shows(this.space) ? this.presentation.reviewed : null;
    }

    public get reviewed(): UtilityListAnswer | null {
        return this.visit ? this.presentation.answer : null;
    }

    /** A menu stays with the list it opened in, even while another list slides into its place. */
    public get menuScope(): MenuChoiceScope {
        const list = this;
        const surface = this.surface;
        const viewId = this.presentation.viewId;
        return {
            get isCurrent() {
                return (
                    list.attached &&
                    list.isShown() &&
                    list.presentation.surface === surface &&
                    list.presentation.viewId === viewId
                );
            },
        };
    }

    public get spaceId(): string {
        return this.space.id;
    }

    /** What the list draws below its toolbar, once the core answered for the list shown. */
    public readonly body = $derived.by((): UtilityView | null => {
        const answer = this.currentAnswer;
        return answer !== null ? this.answers.of(answer) : null;
    });

    /** Whether the list lays its rows out as tiles, as the core keeps the person's choice. */
    public get layout(): LibraryLayout {
        return this.session.appearance.current.libraryLayout;
    }

    /** The core's latest answer, while it is for the list shown, or else the one the list opened with. */
    private get currentAnswer(): UtilityListAnswer | null {
        if (this.isShown() && this.presentation.shows(this.space)) return this.presentation.answer;
        const preview = this.preview.current;
        return preview?.surface === this.surface ? preview : null;
    }

    // #endregion

    // #region Constructors

    /**
     * The list of `space` for `presentation`'s open list, whose menus open on
     * the window's `menus`; `isShown` says whether `space` is the Space the
     * window shows.
     */
    public constructor(
        session: Session,
        presentation: UtilityPresentation,
        space: SpaceState,
        downloads: Downloads | null,
        menus: CoreMenuPresenter,
        isShown: () => boolean,
    ) {
        this.session = session;
        this.presentation = presentation;
        this.space = space;
        this.menus = menus;
        this.isShown = isShown;
        this.opened = presentation.surface ?? UtilitySurface.archive;
        this.shownRank = this.opened.libraryViewRank;
        this.rows = new UtilityRowView(this, session, space, downloads, menus);
        this.tiles = new UtilityRowView(this, session, space, downloads, menus, true);
        this.answers = new UtilityAnswerView(this);
        this.preview = new CoreAnswer<UtilityList>(session, () => this.question(), null, presentation.refreshScope);
        $effect(() => () => {
            this.attached = false;
        });
        $effect(() => this.acknowledgeDownloads());
    }

    // #endregion

    // #region Actions - Presentation

    /** The core resolves each action for the active Space and list. */
    private page(row: ArchiveUtilityRow | HistoryUtilityRow): Omit<LibraryPageChoice, "$kind"> | null {
        const visit = this.visit;
        return visit && { visit, rowId: row.id, isArchive: "archivedTab" in row };
    }

    public openPage(row: ArchiveUtilityRow | HistoryUtilityRow): void {
        const page = this.page(row);
        if (page) this.menus.choose(LibraryPageChoice(page));
    }

    public pageMenu(event: MouseEvent, row: ArchiveUtilityRow | HistoryUtilityRow): void {
        event.preventDefault();
        const page = this.page(row);
        if (page) this.menus.openAt(event, LibraryRowMenu(page), this.menuScope);
    }

    /**
     * Slides a view's page by its own width as Svelte brings it in or takes
     * it out, the way `slide` says, as another Space's page does; Reduce
     * Motion fades one into the other.
     */
    public static slide(node: Element, slide: PageSlide): TransitionConfig {
        const side = (slide.forward ? 1 : -1) * (node.matches(":dir(rtl)") ? -1 : 1);
        return Presence.transition(node, {
            pose: { x: slide.toward * side * node.clientWidth },
            reduced: { opacity: 0 },
            timing: Timed.reducesMotion() ? motion.reducedMotionFade : motion.spaceSwipe,
        });
    }

    /** How a view's page slides in: from the side its picker segment stands on. */
    public slideIn(): PageSlide {
        return this.pageSlide(1);
    }

    /** How the page leaving slides out: the other side, beside the one coming in. */
    public slideOut(): PageSlide {
        return this.pageSlide(-1);
    }

    /** The slide toward `toward`, turned toward the view shown now the first time either page asks. */
    private pageSlide(toward: number): PageSlide {
        const rank = this.surface.libraryViewRank;
        if (rank !== this.shownRank) {
            this.slidesForward = rank > this.shownRank;
            this.shownRank = rank;
        }
        return { toward, forward: this.slidesForward };
    }

    // #endregion

    // #region Actions - Paging

    public watchEnd(end: HTMLElement, answer: UtilityListSections): () => void {
        const observer = new IntersectionObserver(
            ([entry]) => {
                if (entry?.isIntersecting && this.visit) void this.presentation.loadMore(answer);
            },
            { root: end.parentElement, rootMargin: "500px" },
        );
        observer.observe(end);
        return () => observer.disconnect();
    }

    // #endregion

    // #region Actions - Dismissal

    /** A click on the list's own blank space, not on a row, puts the list away. */
    public dismissIfBlank(event: MouseEvent): void {
        if (event.target === event.currentTarget) this.presentation.dismiss();
    }

    /** Escape closes the list after its search has cleared and its filter menu is closed. */
    public dismissFromKey(event: KeyboardEvent): void {
        if (event.defaultPrevented || !KeyboardKey.escape.matches(event) || this.menus.showsMenu) return;
        event.preventDefault();
        event.stopPropagation();
        this.presentation.dismiss();
    }

    // #endregion

    // #region Actions - Asking

    private question(): UtilityList | null {
        const surface = this.presentation.surface;
        if (!surface || this.isShown()) return null;
        return this.presentation.question(this.space.id, surface, null);
    }

    private acknowledgeDownloads(): void {
        const visit = this.unacknowledged && this.visit;
        if (visit) untrack(() => this.session.core.send(AcknowledgeDownloads({ visit })).catch(() => {}));
    }

    // #endregion
}
