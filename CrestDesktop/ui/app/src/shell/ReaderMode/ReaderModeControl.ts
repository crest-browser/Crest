import { InterfaceLayoutDirection, PerformCommand, ReaderModeState, ShortcutCommand } from "@crest/contracts";

import type { Session } from "../../Session";
import { WindowReaderMode } from "./WindowReaderMode.svelte";

/** Binds the core's Reader command and its state to one displayed address or Site Controls panel. */
export class ReaderModeControl {
    // #region Variables

    private readonly session: Session;
    private readonly pageId: string;

    public get state(): ReaderModeState {
        return WindowReaderMode.of(this.session)?.state(this.pageId) ?? ReaderModeState.unavailable;
    }

    // #endregion

    // #region Constructors

    public constructor(session: Session, pageId: string) {
        this.session = session;
        this.pageId = pageId;
    }

    // #endregion

    // #region Actions - Commands

    public toggle(): void {
        const { state } = this;
        void this.session.core.sendQuietly(
            PerformCommand({
                command: ShortcutCommand.toggleReaderMode,
                context: {
                    windowId: this.session.role.opensCoreWindow ? this.session.windowId : this.session.shellWindowId,
                    pageId: this.pageId,
                    layoutDirection: InterfaceLayoutDirection.leftToRight,
                    selectionRevision: null,
                    pageFacts: {
                        hasDocument: Boolean(this.session.state.pages.get(this.pageId)?.live.url),
                        currentZoom: null,
                        canToggleReaderMode: state.canToggle,
                        isReaderModeActive: state.isActive,
                        canFindAgain: false,
                        canSearchUtility: false,
                        hasDeveloperViewport: false,
                        isDeveloperModeEnabled: false,
                        canCapture: false,
                        canOpenNextExtension: false,
                        canAddToHomeScreen: false,
                        canHideToolbar: false,
                    },
                },
            }),
        );
    }

    // #endregion
}
