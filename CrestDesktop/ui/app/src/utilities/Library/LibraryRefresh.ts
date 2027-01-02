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
    type SpaceAvailabilityChanged,
    type SpaceGroupsChanged,
    type SpacesChanged,
    type UtilityList,
    type WindowChanged,
    type WindowClosed,
} from "@crest/contracts";
import type { CoreState } from "@crest/core-client";

// #region Types

type LibraryQuestion = UtilityList | LibraryFilterOptions;

// #endregion

/**
 * A newer visit retires the old list and its open filter editor. The
 * next question waits until the presenter has received the new draft.
 */
export class LibraryRefresh extends ChangeResponder<LibraryQuestion, boolean | null> {
    // #region Constructors

    public constructor(private readonly state: CoreState) {
        super();
    }

    // #endregion

    // #region Actions - Sources

    private readsRows(question: LibraryQuestion): boolean {
        return !("field" in question) || question.field.suggestsHosts;
    }

    public override spaceAvailabilityChanged(change: SpaceAvailabilityChanged, question: LibraryQuestion): boolean {
        return change.workspaceId === question.workspaceId && change.spaceId === question.spaceId;
    }

    public override spaceGroupsChanged(change: SpaceGroupsChanged, question: LibraryQuestion): boolean {
        return change.workspaceId === question.workspaceId && question.surface.readsHistory && this.readsRows(question);
    }

    public override spacesChanged(change: SpacesChanged, question: LibraryQuestion): boolean {
        return (
            change.workspaceId === question.workspaceId &&
            (change.removed.includes(question.spaceId) ||
                change.added.some((space) => space.id === question.spaceId || this.readsHistory(question, space.id)) ||
                change.memberships.some((member) => member.spaceId === question.spaceId))
        );
    }

    public override archiveChanged(change: ArchiveChanged, question: LibraryQuestion): boolean {
        return (
            question.surface.readsArchive &&
            this.readsRows(question) &&
            change.workspaceId === question.workspaceId &&
            change.spaceId === question.spaceId
        );
    }

    public override historyChanged(change: HistoryChanged, question: LibraryQuestion): boolean {
        return change.workspaceId === question.workspaceId && this.readsHistory(question, change.spaceId);
    }

    private readsHistory(question: LibraryQuestion, source: string): boolean {
        if (!question.surface.readsHistory || !this.readsRows(question)) return false;
        const { workspaceId, spaceId } = question;
        return (
            source === spaceId ||
            (this.state.spaceGroup(workspaceId, spaceId)?.members.some((member) => member.spaceId === source) ?? false)
        );
    }

    public override downloadUpdated(change: DownloadUpdated, question: LibraryQuestion): boolean {
        return change.refreshesLibrary && change.row.download.profileId === this.downloadProfile(question);
    }

    public override downloadsRemoved(change: DownloadsRemoved, question: LibraryQuestion): boolean {
        const profile = this.downloadProfile(question);
        return profile !== undefined && change.profileIds.includes(profile);
    }

    private downloadProfile(question: LibraryQuestion): string | undefined {
        if (!question.surface.readsDownloads || !this.readsRows(question)) return undefined;
        return this.state.space(question.workspaceId, question.spaceId)?.profileId;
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
