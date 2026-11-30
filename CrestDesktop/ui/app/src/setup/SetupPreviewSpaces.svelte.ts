import { untrack } from "svelte";

import { ApplyManualSetup, ImportPreview, type SetupDraft, type SpaceState } from "@crest/contracts";

import { CoreVersions } from "../core/CoreVersions";
import type { Session } from "../Session";

/**
 * The Spaces Setup will make, as the core would open them once it applies
 * the draft (ImportPreview of ApplyManualSetup), asked again as the draft
 * changes, the first change at once and the newest at most every 66 ms, as
 * the Mac's preview takes them. Make it during a component's initialization.
 */
export class SetupPreviewSpaces {
    // #region Static Variables

    /** BrowserSetupLiveSessionMetrics.changeInterval: the preview takes the newest draft at most this often. */
    private static readonly changeInterval = 66;

    // #endregion

    // #region Variables

    private readonly session: Session;
    private readonly draft: SetupDraft | null;
    private last: number;
    private timer: number | null;

    /** The Spaces, as the core last answered them. */
    public current: readonly SpaceState[];

    // #endregion

    // #region Constructors

    /** Follows `session`'s Setup draft. */
    public constructor(session: Session) {
        this.session = session;
        this.draft = $derived.by(() => (CoreVersions.coreVersion(session), session.core.state.setupDraft));
        this.last = 0;
        this.timer = null;
        this.current = $state.raw<readonly SpaceState[]>([]);
        $effect(() => {
            if (this.draft) untrack(() => this.changed());
        });
        $effect(() => () => this.stop());
    }

    // #endregion

    // #region Actions - Asking

    /** The draft changed: asks at once when it has waited long enough since it last asked, or once it has. */
    private changed(): void {
        if (this.timer !== null) return;
        const wait = Math.max(0, SetupPreviewSpaces.changeInterval - (performance.now() - this.last));
        if (wait === 0) this.ask();
        else this.timer = window.setTimeout(() => this.ask(), wait);
    }

    private ask(): void {
        const { session } = this;
        this.timer = null;
        this.last = performance.now();
        session.core
            .query(
                ImportPreview({
                    import: ApplyManualSetup({
                        workspaceId: session.workspaceId,
                        windowId: session.windowId,
                    }),
                }),
            )
            .then(
                (preview) => {
                    this.current = preview.session.spaces;
                },
                () => undefined,
            );
    }

    private stop(): void {
        if (this.timer !== null) clearTimeout(this.timer);
    }

    // #endregion
}
