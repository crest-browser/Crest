import { EngineKind, type ExtensionAction, ExtensionActionMenu, type SpaceState } from "@crest/contracts";

import type { Session } from "../../Session";
import type { CoreMenuPresenter } from "../ContextMenu/CoreMenuPresenter";

/**
 * The menu of an extension's action, right-clicked on its button, as the
 * core answers it (`ExtensionActionMenu`) after the Mac's
 * `ChromiumExtensionStore.presentMenu`: its settings, pinning it to the
 * sidebar, turning it off or on, managing it, and removing it. Windows runs
 * extensions in Chromium and opens no side panels yet.
 */
export class ExtensionActionMenus {
    // #region Variables

    private readonly session: Session;
    private readonly menus: CoreMenuPresenter;

    // #endregion

    // #region Constructors

    public constructor(session: Session, menus: CoreMenuPresenter) {
        this.session = session;
        this.menus = menus;
    }

    // #endregion

    // #region Actions - Menus

    /** Shows `action`'s menu in `space` where `event`, a right click, happened. */
    public open(event: MouseEvent, space: SpaceState, action: ExtensionAction): void {
        this.menus.openAt(
            event,
            ExtensionActionMenu({
                windowId: this.session.windowId,
                spaceId: space.id,
                engine: EngineKind.chromium,
                extensionId: action.id,
                isPinned: action.pinned,
                offersSidePanel: false,
            }),
        );
    }

    // #endregion
}
