import { SettingsLabel, SpaceMenuAction, SpaceMenuChoice, type SpaceState } from "@crest/contracts";

import type { Session } from "../Session";
import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import { isAuthenticating } from "../spaces/space-access";
import { coreState } from "../use-core";

/**
 * The lock on a Space, as the Mac's BrowserSpaceAccessPolicySection draws it
 * (`SettingsSurface.spaceLock`): one switch, named for the way this device
 * asks its owner, Windows Hello here, which turns the lock on as the Space's
 * menu's Lock Space does, locking the Space at once, or off once Windows
 * Hello lets the owner through, and a line under it while that waits. The
 * core decides both, through the Space's menu actions.
 */
export class SpaceLockSwitch {
    // #region Variables

    private readonly session: Session;
    private readonly menus: CoreMenuPresenter;
    private readonly spaceOf: () => SpaceState;

    /** What the switch says. */
    public readonly title = SettingsLabel.requireWindowsHello.text;

    /** What the line under the switch says while the lock changes. */
    public readonly updatingText = SettingsLabel.updatingSpaceProtection.text;

    /** Whether the Space asks its owner before it shows. */
    public get isOn(): boolean {
        return this.space.settings.requiresAuthentication;
    }

    /** Whether the lock is changing: Windows Hello is asking before the lock comes off. */
    public get isUpdating(): boolean {
        coreState(this.session);
        return isAuthenticating(this.session.core, this.space.id);
    }

    /** The Space as the core holds it now. */
    private get space(): SpaceState {
        const shown = this.spaceOf();
        return coreState(this.session).space(this.session.workspaceId, shown.id) ?? shown;
    }

    // #endregion

    // #region Constructors

    /** The lock of the Space `spaceOf` answers, changed through the window's `menus`. */
    public constructor(session: Session, menus: CoreMenuPresenter, spaceOf: () => SpaceState) {
        this.session = session;
        this.menus = menus;
        this.spaceOf = spaceOf;
    }

    // #endregion

    // #region Actions - Locking

    /** Turns the lock the other way, as the Space's menu does. */
    public toggle(): void {
        const action = this.isOn ? SpaceMenuAction.turnLockOff : SpaceMenuAction.turnLockOn;
        this.menus.choose(SpaceMenuChoice({ workspaceId: this.session.workspaceId, spaceId: this.space.id, action }));
    }

    // #endregion
}
