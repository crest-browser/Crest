import { untrack } from "svelte";

import {
    EngineCapability,
    LoadAddress,
    OpenPage,
    PagePhase,
    ReleasePage,
    SettingsLabel,
    type SpaceState,
    TransientPresentation,
} from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { Session } from "../Session";
import { isLocked } from "../spaces/space-access";
import { coreState } from "../use-core";

/**
 * The embedded Chromium feature flags surface (`crest://flags/`), as the Mac's
 * BrowserChromiumFeatureFlagSettingsPane hosts it inside Settings
 * (`SettingsSurface.engineFeatureFlags`). The transient page belongs to the
 * Settings tab's Space and profile and releases when either changes or
 * Settings leaves the page.
 */
export class EngineFeatureFlagsModel {
    // #region Static Variables

    private static readonly flagsUrl = "crest://flags/";

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly spaceOf: () => SpaceState;
    private pageId = $state<string | null>(null);
    private content = $state<string | null>(null);
    private failed = $state(false);

    /** Notice shown when feature flags cannot be displayed. */
    public readonly unavailableText = SettingsLabel.featureFlagsUnavailable.text;

    /** Accessibility title for the embedded Chromium surface. */
    public readonly embedTitle = SettingsLabel.chromiumFeatureFlags.text;

    /** The embed content identifier while the flags page is live, or null when unavailable or loading. */
    public get contentId(): string | null {
        if (!this.isAvailable || this.failed || !this.livePageId) return null;
        return this.content;
    }

    private get isAvailable(): boolean {
        return (
            Boolean(this.session.shell) &&
            Boolean(
                coreState(this.session).engines?.engines.some(
                    (engine) => engine.isDefault && engine.capabilities.includes(EngineCapability.featureFlags),
                ),
            ) &&
            !isLocked(this.session.core, this.spaceOf())
        );
    }

    private get livePageId(): string | null {
        const id = this.pageId;
        if (!id) return null;
        return coreState(this.session).pages.get(id)?.phase === PagePhase.live ? id : null;
    }

    // #endregion

    // #region Constructors

    /** Creates the feature flags surface model for `session` in `spaceOf`, managing the transient page lifecycle. */
    public constructor(session: Session, spaceOf: () => SpaceState) {
        this.session = session;
        this.spaceOf = spaceOf;
        this.bindLifecycle();
    }

    // #endregion

    // #region Actions - Lifecycle

    private bindLifecycle(): void {
        $effect(() => {
            const space = this.spaceOf();
            const spaceId = space.id;
            void space.profileId;
            const allowed = this.isAvailable;
            return untrack(() => this.openTransientPage(spaceId, allowed));
        });
        $effect(() => {
            const liveId = this.livePageId;
            if (!liveId) return;
            return this.resolveContent(liveId);
        });
    }

    private openTransientPage(spaceId: string, allowed: boolean): (() => void) | undefined {
        this.pageId = null;
        this.content = null;
        this.failed = false;
        if (!allowed) return undefined;
        const id = crypto.randomUUID();
        let disposed = false;
        let opened = false;
        const release = (): void => {
            if (!opened) return;
            opened = false;
            void this.session.core.send(ReleasePage({ pageId: id, keepsState: false })).catch((error: unknown) => {
                if (!(error instanceof CoreRejection)) throw error;
            });
        };
        void this.loadFlagsPage(
            id,
            spaceId,
            () => disposed,
            () => {
                opened = true;
            },
            release,
        );
        return () => {
            disposed = true;
            release();
        };
    }

    private async loadFlagsPage(
        pageId: string,
        spaceId: string,
        isDisposed: () => boolean,
        markOpened: () => void,
        release: () => void,
    ): Promise<void> {
        try {
            await this.session.core.send(
                OpenPage({
                    pageId,
                    workspaceId: this.session.workspaceId,
                    spaceId,
                    tabId: null,
                    windowId: this.session.windowId,
                    transient: TransientPresentation.settings,
                    openerPageId: null,
                }),
            );
            markOpened();
            if (isDisposed()) {
                release();
                return;
            }
            this.pageId = pageId;
            await this.session.core.send(LoadAddress({ pageId, url: EngineFeatureFlagsModel.flagsUrl }));
        } catch (error: unknown) {
            if (!(error instanceof CoreRejection)) throw error;
            if (!isDisposed()) {
                this.failed = true;
                this.pageId = null;
            }
            release();
        }
    }

    private resolveContent(pageId: string): () => void {
        const shell = this.session.shell;
        if (!shell) {
            this.failed = true;
            return () => undefined;
        }
        let current = true;
        void shell
            .embed(pageId)
            .then((value) => {
                if (!current) return;
                this.content = value;
                this.failed = !value;
            })
            .catch((error: unknown) => {
                if (!(error instanceof CoreRejection)) throw error;
                if (current) this.failed = true;
            });
        return () => {
            current = false;
        };
    }

    // #endregion
}
