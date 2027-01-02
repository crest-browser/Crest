import { SettingsLabel, SpaceMenuAction, SpaceMenuChoice } from "@crest/contracts";

import type { CoreMenuPresenter } from "../shell/ContextMenu/CoreMenuPresenter";
import { SpaceAccess } from "../spaces/SpaceAccess";
import type { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";

/**
 * The lock on a Space, as the Mac's BrowserSpaceAccessPolicySection draws it
 * (`SettingsSurface.spaceLock`): one switch, named for the way this device
 * asks its owner. The core sends the Windows verification request before
 * protection is applied, and the switch reflects only the core’s policy.
 */
export class SpaceLockSwitch {
    // #region Variables

    private readonly owner: SpaceSettingsCommits;
    private readonly menus: CoreMenuPresenter;

    /** What the switch says. */
    public readonly title = SettingsLabel.requireWindowsHello.text;

    /** Why this device cannot protect a Space, when verification is unavailable. */
    public get unavailableText(): string | null {
        return this.isOn ? null : SpaceAccess.shared.useProtectionUnavailable(this.owner.session);
    }

    /** Whether the Space asks its owner before it shows. */
    public get isOn(): boolean {
        return this.owner.current?.settings.requiresAuthentication ?? false;
    }

    /** Whether this Space is waiting for verification. */
    public get isUpdating(): boolean {
        return SpaceAccess.shared.useIsVerifying(this.owner.session, this.owner.spaceId);
    }

    /** Whether the window can start another change to the lock. */
    public get isDisabled(): boolean {
        return (
            !this.owner.isCurrent ||
            this.unavailableText !== null ||
            SpaceAccess.shared.useIsVerifying(this.owner.session)
        );
    }

    // #endregion

    // #region Constructors

    public constructor(owner: SpaceSettingsCommits, menus: CoreMenuPresenter) {
        this.owner = owner;
        this.menus = menus;
    }

    // #endregion

    // #region Actions - Locking

    /** Turns the lock the other way, as the Space's menu does. */
    public toggle(): void {
        if (this.isDisabled) return;
        const action = this.isOn ? SpaceMenuAction.turnLockOff : SpaceMenuAction.turnLockOn;
        this.menus.choose(
            SpaceMenuChoice({ workspaceId: this.owner.session.workspaceId, spaceId: this.owner.spaceId, action }),
        );
    }

    /** Cancels Crest’s wait and keeps the Space’s current policy. */
    public cancel(): void {
        if (this.owner.isCurrent && this.isUpdating) SpaceAccess.shared.cancelVerification(this.owner.session);
    }

    // #endregion
}
