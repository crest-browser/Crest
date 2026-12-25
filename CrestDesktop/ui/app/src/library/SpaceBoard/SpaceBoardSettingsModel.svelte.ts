import { untrack } from "svelte";

import type { SpaceState } from "@crest/contracts";
import { entranceScale, motion } from "@crest/design";

import type { PresenceOptions } from "../../animation/MotionTypes";
import type { Session, SessionCatalogs } from "../../Session";
import { SettingsNavigation } from "../../settings/SettingsNavigation.svelte";
import type { SpacePageSettings } from "../../settings/SpacePageModel.svelte";
import type { CoreMenuPresenter } from "../../shell/ContextMenu/CoreMenuPresenter";
import type { SpaceBoardState } from "./SpaceBoardState.svelte";

// #region Types

/** What the Space's page of Settings beside a card reads of the board. */
export interface SpaceBoardSettingsSource {
    readonly session: Session;
    readonly menus: CoreMenuPresenter;
    readonly spaces: readonly SpaceState[];
    readonly state: SpaceBoardState;
}

// #endregion

/**
 * A Space's page of Settings beside its card in the Space manager, as the
 * Mac's `BrowserSpaceManagerSettings`: Settings' own page, on a card of its
 * own, reading the Settings place the Space manager keeps from one Space to
 * the next. Everything the page does happens here: another Space it opens
 * takes the card's place (`showSpace`), the card following it, and closing it
 * lays the card back among the others.
 */
export class SpaceBoardSettingsModel implements SpacePageSettings {
    // #region Static Variables

    /**
     * How the page comes in beside its card, once the card is on its way,
     * growing from its leading edge, and goes as the card returns (Mac
     * `settingsTransition`).
     */
    public static get entrance(): PresenceOptions {
        return {
            pose: { opacity: 0, scale: entranceScale },
            timing: { ...motion.spaceManagerFocus, delay: motion.spaceManagerSettingsDelay },
            origin: "left center",
        };
    }

    public static get exit(): PresenceOptions {
        return { pose: { opacity: 0 }, timing: motion.spaceManagerGather };
    }

    // #endregion

    // #region Variables

    private readonly board: SpaceBoardSettingsSource;

    /** Where the page is, kept by the Space manager from one opening of it to the next. */
    public readonly navigation: SettingsNavigation;

    public get source(): SpacePageSettings["source"] {
        return this.board;
    }

    public get tabs(): SessionCatalogs["settings"]["spaceTabs"] {
        return this.board.session.presentedCatalogs.settings.spaceTabs;
    }

    public get scrolls(): Map<string, number> {
        return this.board.state.settings.scrolls;
    }

    /** The Space whose page shows, once its page is in, so its header and rows change together. */
    public readonly space = $derived.by(() => {
        if (!this.navigation.isReady) return null;
        const selection = this.navigation.selection;
        const spaceId = "spaceId" in selection ? selection.spaceId : null;
        return this.board.spaces.find((space) => space.id === spaceId) ?? null;
    });

    // #endregion

    // #region Constructors

    /** The page beside the edited card, which a page opening another Space's keeps the card following. */
    public constructor(board: SpaceBoardSettingsSource) {
        this.board = board;
        const state = untrack(() => board.state);
        this.navigation = new SettingsNavigation(
            untrack(() => board.session),
            state.settingsId,
            state.settings,
        );
        $effect(() => {
            const shown = this.space?.id ?? null;
            untrack(() => {
                if (shown !== null && state.editedSpaceId !== null && shown !== state.editedSpaceId)
                    state.editedSpaceId = shown;
            });
        });
    }

    // #endregion

    // #region Actions - Spaces

    /** Opens another Space's page in this one's place, beside that Space's card. */
    public showSpace(spaceId: string): void {
        this.board.state.edit(spaceId);
    }

    /** Lays the card back among the others. */
    public close(): void {
        this.board.state.stopEditing();
    }

    // #endregion
}
