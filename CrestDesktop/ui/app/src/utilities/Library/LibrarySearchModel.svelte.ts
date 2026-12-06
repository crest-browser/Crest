import { untrack } from "svelte";

import {
    ChooseLibraryLayout,
    LibraryLayout,
    type SpaceState,
    TextFormat,
    UtilityFilterMenu,
    UtilityLabel,
    UtilitySurface,
} from "@crest/contracts";
import { entranceScale, motion } from "@crest/design";

import { PoseAnimation } from "../../animation/PoseAnimation";
import { KeyboardKey } from "../../core/KeyboardKey";
import type { Session } from "../../Session";
import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
import type { UtilityPresentation } from "../UtilityPresentation.svelte";

// #region Types

interface LibrarySearchSource {
    /** The Space whose Library the search searches, which it names and leads with the crest of. */
    readonly space: SpaceState;
}

// #endregion

/**
 * The search of a Space's Library, as the Mac's `BrowserUtilitySearchToolbar`
 * draws it for a Space: the address field it takes the place of, led by the
 * Space's crest, which grows in as it does, its prompt naming the Space, and
 * ending with the switch between rows and tiles and the list's filter menu,
 * which the core answers (`UtilityFilterMenu`). The search and the filter are
 * the window's, which its Spaces share while the Library is open.
 */
export class LibrarySearchModel {
    // #region Variables

    private readonly session: Session;
    private readonly presentation: UtilityPresentation;
    private readonly menus: CoreMenuPresenter;
    private readonly source: LibrarySearchSource;
    /** The view the search opened with, which it keeps naming while it goes. */
    private readonly opened: UtilitySurface;

    /** The Library's view the search searches. */
    public get surface(): UtilitySurface {
        return this.presentation.surface ?? this.opened;
    }

    public get space(): SpaceState {
        return this.source.space;
    }

    /** What the empty field says, naming the Space, as "Search Work Library". */
    public get prompt(): string {
        return TextFormat.shared.format(this.surface.spaceSearchPromptFormat, [this.source.space.settings.name]);
    }

    public get searchText(): string {
        return this.presentation.searchText;
    }

    public get hasSearchText(): boolean {
        return this.presentation.hasSearchText;
    }

    public get clearLabel(): string {
        return UtilityLabel.clearSearch.text;
    }

    /** The layout the switch leads to, which it shows and names. */
    public get nextLayout(): LibraryLayout {
        const layout = this.session.appearance.current.libraryLayout;
        return LibraryLayout.all.find((candidate) => candidate !== layout) ?? layout;
    }

    public get filterLabel(): string {
        return this.surface.filterLabel;
    }

    /** The filter the person chose, which the filter button's description names. */
    public get filterTitle(): string {
        return this.presentation.filter.title;
    }

    // #endregion

    // #region Constructors

    public constructor(
        session: Session,
        presentation: UtilityPresentation,
        menus: CoreMenuPresenter,
        source: LibrarySearchSource,
    ) {
        this.session = session;
        this.presentation = presentation;
        this.menus = menus;
        this.source = source;
        this.opened = untrack(() => presentation.surface) ?? UtilitySurface.library;
    }

    // #endregion

    // #region Actions - Search

    public search(text: string): void {
        this.presentation.search(text);
    }

    public clear(): void {
        this.presentation.clearSearch();
    }

    /** Escape clears a search, and with nothing to clear closes the Library. */
    public handleKeydown(event: KeyboardEvent): void {
        if (!KeyboardKey.escape.matches(event) || event.isComposing) return;
        event.preventDefault();
        event.stopPropagation();
        if (this.presentation.hasSearchText) this.presentation.clearSearch();
        else this.presentation.dismiss();
    }

    /** Escape on the layout switch or the filter button, which keep the keyboard after a click, closes the Library. */
    public attachControlsEscape(controls: HTMLElement): () => void {
        const dismiss = (event: KeyboardEvent): void => {
            if (event.defaultPrevented || event.isComposing || !KeyboardKey.escape.matches(event)) return;
            if (this.menus.showsMenu) return;
            event.preventDefault();
            event.stopPropagation();
            this.presentation.dismiss();
        };
        controls.addEventListener("keydown", dismiss);
        return () => controls.removeEventListener("keydown", dismiss);
    }

    // #endregion

    // #region Actions - Controls

    /** Lays the Library out the other way, for every window, as the core keeps it (`ChooseLibraryLayout`). */
    public switchLayout(): void {
        void this.session.core.send(ChooseLibraryLayout({ layout: this.nextLayout })).catch(() => undefined);
    }

    /** Offers the list's filters below `button`, and Clear History where the list has it, as the core answers them. */
    public openFilterMenu(button: HTMLButtonElement): void {
        const { workspaceId, windowId } = this.session;
        this.menus.openBelow(
            button,
            UtilityFilterMenu({
                workspaceId,
                windowId,
                spaceId: this.source.space.id,
                surface: this.surface,
                filter: this.presentation.filter,
            }),
        );
    }

    // #endregion

    // #region Actions - Motion

    /** Grows the crest in from the entrance scale as the search takes the address field's place. */
    public growCrest(node: HTMLElement): () => void {
        const growth = PoseAnimation.play(node, { scale: entranceScale }, { scale: 1 }, motion.spaceSwipe);
        return () => growth.cancel();
    }

    // #endregion
}
