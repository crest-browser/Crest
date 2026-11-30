import type { EnginePresentation, PageNavigationStarted, PopupBlocked } from "@crest/contracts";
import type { CrestCore } from "@crest/core-client";

import type { BlockedPopups } from "./BlockedPopups";

// #region Types

/** The engine presentations that change a page's blocked-pop-up notice. */
type PopupNoticePresentation = PageNavigationStarted | PopupBlocked;

// #endregion

/** The engine presentation cases that the blocked-pop-up notice follows. */
export class BlockedPopupPresentation<T extends PopupNoticePresentation> {
    // #region Static Variables

    /** A navigation dismisses the old document's notice. */
    private static readonly navigationStarted = new BlockedPopupPresentation<PageNavigationStarted>(
        "PageNavigationStarted",
        (popups, _core, event) => popups.navigationStarted(event.pageId),
    );

    /** A blocked popup can produce a notice for the document requesting it. */
    private static readonly blocked = new BlockedPopupPresentation<PopupBlocked>(
        "PopupBlocked",
        (popups, core, event, workspaceId) => popups.popupBlocked(core, event, workspaceId),
    );

    /** The two notice events keyed by their generated wire tags. */
    private static readonly all = new Map<
        EnginePresentation["$kind"],
        BlockedPopupPresentation<PageNavigationStarted> | BlockedPopupPresentation<PopupBlocked>
    >([
        [BlockedPopupPresentation.navigationStarted.name, BlockedPopupPresentation.navigationStarted],
        [BlockedPopupPresentation.blocked.name, BlockedPopupPresentation.blocked],
    ]);

    // #endregion

    // #region Variables

    /** The discriminant of the generated contract record this member accepts. */
    private readonly name: T["$kind"];

    /** The notice action this presentation performs. */
    private readonly action: (
        popups: BlockedPopups,
        core: CrestCore,
        presentation: T,
        workspaceId: string,
    ) => Promise<void> | undefined;

    // #endregion

    // #region Constructors

    /** Binds the wire tag to the action for that contract record. */
    private constructor(name: T["$kind"], action: BlockedPopupPresentation<T>["action"]) {
        this.name = name;
        this.action = action;
    }

    // #endregion

    // #region Actions - Receiving presentations

    /** Routes a decoded presentation to its notice action, if it has one. */
    public static receive(
        popups: BlockedPopups,
        core: CrestCore,
        presentation: EnginePresentation,
        workspaceId: string,
    ): Promise<void> | undefined {
        return BlockedPopupPresentation.all.get(presentation.$kind)?.apply(popups, core, presentation, workspaceId);
    }

    /** Performs the action for a presentation looked up by this member's tag. */
    private apply(
        popups: BlockedPopups,
        core: CrestCore,
        presentation: EnginePresentation,
        workspaceId: string,
    ): Promise<void> | undefined {
        return this.action(popups, core, presentation as T, workspaceId);
    }

    // #endregion
}
