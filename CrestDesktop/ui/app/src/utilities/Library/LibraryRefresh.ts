import {
    type ArchiveChanged,
    ChangeResponder,
    type DownloadsRemoved,
    type DownloadUpdated,
    type HistoryChanged,
    type LibraryDraftChanged,
    type LibraryFilterOptions,
    type LibraryVisit,
    type MenuReplied,
    type UtilityList,
    type WindowChanged,
    type WindowClosed,
} from "@crest/contracts";

// #region Types

type LibraryQuestion = UtilityList | LibraryFilterOptions;

// #endregion

/**
 * A newer visit retires the old list and its open filter editor. The
 * next question waits until the presenter has received the new draft.
 */
export class LibraryRefresh extends ChangeResponder<LibraryQuestion, boolean | null> {
    // #region Static Variables

    public static readonly shared = new LibraryRefresh();

    // #endregion

    // #region Actions - Sources

    public override archiveChanged(change: ArchiveChanged, question: LibraryQuestion): boolean {
        return (
            question.surface.readsArchive &&
            change.workspaceId === question.workspaceId &&
            change.spaceId === question.spaceId
        );
    }

    public override historyChanged(change: HistoryChanged, question: LibraryQuestion): boolean {
        // Visits can belong to another Space sharing this history.
        return question.surface.readsHistory && change.workspaceId === question.workspaceId;
    }

    public override downloadUpdated(change: DownloadUpdated, question: LibraryQuestion): boolean {
        return change.refreshesLibrary && question.surface.readsDownloads;
    }

    public override downloadsRemoved(_change: DownloadsRemoved, question: LibraryQuestion): boolean {
        return question.surface.readsDownloads;
    }

    // #endregion

    // #region Actions - Visits

    public override libraryDraftChanged(change: LibraryDraftChanged, question: LibraryQuestion): false | null {
        return this.superseded(question, change.draft.visit);
    }

    public override menuReplied(change: MenuReplied, question: LibraryQuestion): false | null {
        return "draft" in change.reply ? this.superseded(question, change.reply.draft.visit) : false;
    }

    public override windowChanged(change: WindowChanged, question: LibraryQuestion): false | null {
        return change.window.id === question.visit?.windowId && change.window.shownSpaceId !== question.spaceId
            ? null
            : false;
    }

    public override windowClosed(change: WindowClosed, question: LibraryQuestion): false | null {
        return change.windowId === question.visit?.windowId ? null : false;
    }

    private superseded({ visit }: LibraryQuestion, next: LibraryVisit): false | null {
        return visit &&
            visit.windowId === next.windowId &&
            (visit.viewId !== next.viewId || visit.revision < next.revision)
            ? null
            : false;
    }

    // #endregion
}
