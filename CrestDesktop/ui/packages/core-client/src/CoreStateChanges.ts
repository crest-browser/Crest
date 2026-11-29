import {
    type AppPreferencesChanged,
    AppPreferencesStatics,
    type ArchiveChanged,
    type ArchivedTabState,
    type AuthenticationAsked,
    type Change,
    type DataDeleted,
    type DeviceAppearanceChanged,
    type DownloadApprovalAsked,
    type DownloadDestinationAsked,
    type DownloadsRemoved,
    type DownloadUpdated,
    type EnginesChanged,
    type ExtensionInstallAsked,
    type ExtensionInstallChanged,
    type FilterListsChanged,
    type FoldersChanged,
    type FolderState,
    type HistoryChanged,
    type HistoryEntryState,
    type InstalledExtensionsChanged,
    type LinkPreferencesChanged,
    type PageChanged,
    type PageOpened,
    type PageRemoved,
    type PermissionAsked,
    type PlatformActionRequested,
    type PromptSettled,
    type ScriptDialogAsked,
    type SearchCatalogChanged,
    type SetupCompletedChanged,
    type SetupDraftChanged,
    type SetupFinished,
    type SetupFlowChanged,
    type ShortcutsChanged,
    type SidebarChanged,
    type SidebarList,
    type SiteContentBlockingChanged,
    type SitePermissionsChanged,
    type SpaceLockChanged,
    type SpacesChanged,
    type SpaceSettingsChanged,
    type SplitGroupsChanged,
    type SplitGroupState,
    type TabsChanged,
    type TabState,
    type TransientPageClosed,
    type TransientPagePromoted,
    type WebsiteDataRead,
    type WindowChanged,
    type WindowClosed,
    type WorkspaceChanged,
    type WorkspaceClosed,
    type WorkspaceOpened,
} from "@crest/contracts";

import type { CoreState } from "./CoreState";

// #region Types

type ChangeOf<K extends Change["$kind"]> = Extract<Change, { $kind: K }>;

/**
 * One method for every change the core publishes, named as the change, so a
 * change the core gains does not compile until `CoreStateChanges` says what it
 * does with it, as Swift's generated `Change.apply(to:)` requires of its cases.
 */
type ChangeAnswers = { readonly [K in Change["$kind"]]: (change: ChangeOf<K>) => void };

// #endregion

/**
 * Applies each core `Change` to its owning `CoreState` read model. Every
 * member of `Change` is implemented as a method so new contract changes are
 * enforced at compile time with zero runtime switch or closure table.
 */
export class CoreStateChanges implements ChangeAnswers {
    // #region Variables

    private readonly state: CoreState;

    // #endregion

    // #region Constructors

    /** Creates an applier that mutates `state`'s read-model collections in place. */
    public constructor(state: CoreState) {
        this.state = state;
    }

    // #endregion

    // #region Actions - Applying

    /** Applies every published change in `changes` to the read model in order. */
    public applyBatch(changes: readonly Change[]): void {
        const table = this as unknown as Record<Change["$kind"], (change: Change) => void>;
        for (let index = 0; index < changes.length; index++) {
            const change = changes[index];
            if (change !== undefined) table[change.$kind](change);
        }
    }

    /** Applies a single published `change` to the read model. */
    public apply(change: Change): void {
        (this as unknown as Record<Change["$kind"], (change: Change) => void>)[change.$kind](change);
    }

    /**
     * A collection after a change that names what it updated and removed, and
     * maybe a new order. An updated item keeps its place; a new one goes last, or
     * first, newest first, where the collection `prepends` as a history does.
     */
    private reconcile<T>(
        current: readonly T[],
        updated: readonly T[],
        removed: readonly string[],
        order: readonly string[] | null,
        idOf: (item: T) => string = (item: T): string => (item as { readonly id: string }).id,
        prepends = false,
    ): T[] {
        const byId = new Map(current.map((item) => [idOf(item), item]));
        for (const id of removed) byId.delete(id);
        for (const item of updated) byId.set(idOf(item), item);
        const sequence =
            order ??
            (prepends ? [...updated.map(idOf), ...current.map(idOf)] : [...current.map(idOf), ...updated.map(idOf)]);
        const seen = new Set<string>();
        const result: T[] = [];
        for (const id of sequence) {
            const item = byId.get(id);
            if (item && !seen.has(id)) {
                seen.add(id);
                result.push(item);
            }
        }
        return result;
    }

    // #endregion

    // #region Actions - Workspaces and Spaces

    /** Records an opened workspace session. */
    public WorkspaceOpened(change: WorkspaceOpened): void {
        this.state.openSession(change.workspaceId, change.kind, change.session);
    }

    /** Removes a closed workspace from the read model. */
    public WorkspaceClosed(change: WorkspaceClosed): void {
        this.state.workspaces.delete(change.workspaceId);
    }

    /** Updates a workspace's default Space and in-flight Space deletions. */
    public WorkspaceChanged(change: WorkspaceChanged): void {
        const workspace = this.state.workspaces.get(change.workspaceId);
        if (workspace) {
            this.state.workspaces.set(change.workspaceId, {
                ...workspace,
                defaultSpaceId: change.defaultSpaceId,
                spaceDeletions: change.spaceDeletions,
            });
        }
    }

    /** Applies added, removed, and reordered Spaces within a workspace. */
    public SpacesChanged(change: SpacesChanged): void {
        const workspace = this.state.workspaces.get(change.workspaceId);
        if (!workspace) return;
        const spaces = new Map(workspace.spaces);
        for (const id of change.removed) spaces.delete(id);
        for (const space of change.added) spaces.set(space.id, space);
        const order = (change.order ?? [...workspace.order, ...change.added.map((space) => space.id)]).filter(
            (id, index, all) => spaces.has(id) && all.indexOf(id) === index,
        );
        this.state.workspaces.set(change.workspaceId, { ...workspace, spaces, order });
    }

    /** Replaces a Space's settings snapshot. */
    public SpaceSettingsChanged(change: SpaceSettingsChanged): void {
        this.state.replaceSpace(change.workspaceId, change.spaceId, (space) => ({
            ...space,
            settings: change.settings,
        }));
    }

    /** Reconciles a Space's tabs against updated, removed, and reordered entries. */
    public TabsChanged(change: TabsChanged): void {
        this.state.replaceSpace(change.workspaceId, change.spaceId, (space) => ({
            ...space,
            tabs: this.reconcile<TabState>(space.tabs, change.updated, change.removed, change.order),
        }));
    }

    /** Reconciles a Space's folders against updated, removed, and reordered entries. */
    public FoldersChanged(change: FoldersChanged): void {
        this.state.replaceSpace(change.workspaceId, change.spaceId, (space) => ({
            ...space,
            folders: this.reconcile<FolderState>(space.folders, change.updated, change.removed, change.order),
        }));
    }

    /**
     * Replaces each updated sidebar list (section top level or folder inside),
     * drops lists belonging to removed folders, and leaves every other list untouched.
     */
    public SidebarChanged(change: SidebarChanged): void {
        this.state.replaceSpace(change.workspaceId, change.spaceId, (space) => {
            const key = (list: SidebarList): string => `${list.section.name}|${list.folderId ?? ""}`;
            const removed = new Set(change.removedFolderIds);
            const incoming = new Map(change.lists.map((list) => [key(list), list]));
            const lists = space.sidebar.lists
                .filter((list) => !(list.folderId && removed.has(list.folderId)))
                .map((list) => incoming.get(key(list)) ?? list);
            const kept = new Set(lists.map(key));
            for (const list of change.lists) if (!kept.has(key(list))) lists.push(list);
            return { ...space, sidebar: { lists } };
        });
    }

    /** Replaces a Space's split groups. */
    public SplitGroupsChanged(change: SplitGroupsChanged): void {
        this.state.replaceSpace(change.workspaceId, change.spaceId, (space) => ({
            ...space,
            splitGroups: change.groups as readonly SplitGroupState[],
        }));
    }

    /** Reconciles a Space's archived tabs, replacing entries in place or appending new ones. */
    public ArchiveChanged(change: ArchiveChanged): void {
        this.state.replaceSpace(change.workspaceId, change.spaceId, (space) => ({
            ...space,
            archivedTabs: this.reconcile<ArchivedTabState>(
                space.archivedTabs,
                change.archived,
                change.removed,
                change.order,
                (entry) => entry.tab.id,
            ),
        }));
    }

    /** Reconciles a Space's history, placing newly recorded entries first. */
    public HistoryChanged(change: HistoryChanged): void {
        this.state.replaceSpace(change.workspaceId, change.spaceId, (space) => ({
            ...space,
            history: this.reconcile<HistoryEntryState>(
                space.history,
                change.recorded,
                change.removed,
                change.order,
                undefined,
                true,
            ),
        }));
    }

    /** Records a Space's latest lock and authentication status. */
    public SpaceLockChanged(change: SpaceLockChanged): void {
        this.state.spaceAccess.set(change.spaceId, change);
    }

    // #endregion

    // #region Actions - Windows and Pages

    /** Replaces a window's state snapshot. */
    public WindowChanged(change: WindowChanged): void {
        this.state.windows.set(change.window.id, change.window);
    }

    /** Removes a closed window from the read model. */
    public WindowClosed(change: WindowClosed): void {
        this.state.windows.delete(change.windowId);
    }

    /** Records a newly opened page. */
    public PageOpened(change: PageOpened): void {
        this.state.pages.set(change.page.id, change.page);
    }

    /** Replaces a page's state snapshot. */
    public PageChanged(change: PageChanged): void {
        this.state.pages.set(change.page.id, change.page);
    }

    /** Removes a closed page from the read model. */
    public PageRemoved(change: PageRemoved): void {
        this.state.pages.delete(change.pageId);
    }

    /** Records a transient page closed by its page or engine. */
    public TransientPageClosed(change: TransientPageClosed): void {
        this.state.closedTransientPages.add(change.pageId);
    }

    /** Records a transient page promoted to a tab. */
    public TransientPagePromoted(change: TransientPagePromoted): void {
        this.state.promotedTransientPages.set(change.pageId, change);
    }

    /** Queues a window platform action to run once the current batch finishes applying. */
    public PlatformActionRequested(change: PlatformActionRequested): void {
        this.state.platformActions.request(change);
    }

    // #endregion

    // #region Actions - Prompts and Downloads

    /** Records a pending JavaScript dialog prompt. */
    public ScriptDialogAsked(change: ScriptDialogAsked): void {
        this.state.prompts.set(change.promptId, change);
    }

    /** Records a pending HTTP authentication prompt. */
    public AuthenticationAsked(change: AuthenticationAsked): void {
        this.state.prompts.set(change.promptId, change);
    }

    /** Records a pending site permission prompt. */
    public PermissionAsked(change: PermissionAsked): void {
        this.state.prompts.set(change.promptId, change);
    }

    /** Clears a settled page or download prompt. */
    public PromptSettled(change: PromptSettled): void {
        this.state.prompts.delete(change.promptId);
        this.state.downloadApprovalPrompts.delete(change.promptId);
        this.state.downloadDestinationPrompts.delete(change.promptId);
    }

    /** Inserts or replaces a download in the core's ordered list. */
    public DownloadUpdated(change: DownloadUpdated): void {
        const index = this.state.downloads.findIndex((download) => download.id === change.download.id);
        const downloads = [...this.state.downloads];
        if (index >= 0) downloads[index] = change.download;
        else downloads.splice(Math.min(Math.max(change.position, 0), downloads.length), 0, change.download);
        this.state.downloads = downloads;
    }

    /** Removes finished or cleared downloads by identifier. */
    public DownloadsRemoved(change: DownloadsRemoved): void {
        const removed = new Set(change.downloadIds);
        this.state.downloads = this.state.downloads.filter((download) => !removed.has(download.id));
    }

    /** Records a pending risky-download approval prompt. */
    public DownloadApprovalAsked(change: DownloadApprovalAsked): void {
        this.state.downloadApprovalPrompts.set(change.promptId, change);
    }

    /** Records a pending download destination prompt. */
    public DownloadDestinationAsked(change: DownloadDestinationAsked): void {
        this.state.downloadDestinationPrompts.set(change.promptId, change);
    }

    // #endregion

    // #region Actions - Preferences, Privacy and Extensions

    /** Replaces the registered engine roster. */
    public EnginesChanged(change: EnginesChanged): void {
        this.state.engines = change.roster;
    }

    /** Replaces the device's keyboard shortcuts snapshot. */
    public ShortcutsChanged(change: ShortcutsChanged): void {
        this.state.shortcuts = change;
    }

    /** Replaces the search catalog and Space defaults snapshot. */
    public SearchCatalogChanged(change: SearchCatalogChanged): void {
        this.state.search = change;
    }

    /** Replaces a Space's saved site permissions and advances the permission revision. */
    public SitePermissionsChanged(change: SitePermissionsChanged): void {
        this.state.sitePermissionRevision++;
        this.state.sitePermissions.set(change.spaceId, change.records);
    }

    /** Records the completion of a website-data deletion request. */
    public DataDeleted(change: DataDeleted): void {
        this.state.endDeletion(change.requestId, change.deleted);
    }

    /** Stores the sites found by a website-data read request. */
    public WebsiteDataRead(change: WebsiteDataRead): void {
        this.state.websiteDataReads.set(change.requestId, change);
    }

    /** Updates a workspace's app preferences, falling back to defaults when unset. */
    public AppPreferencesChanged(change: AppPreferencesChanged): void {
        const workspace = this.state.workspaces.get(change.workspaceId);
        if (workspace) {
            this.state.workspaces.set(change.workspaceId, {
                ...workspace,
                appPreferences: change.preferences ?? AppPreferencesStatics.default,
            });
        }
    }

    /** Records a pending extension install prompt. */
    public ExtensionInstallAsked(change: ExtensionInstallAsked): void {
        this.state.extensionPrompts.set(change.promptId, change);
    }

    /** Records an extension install's stage and clears its prompts once ended. */
    public ExtensionInstallChanged(change: ExtensionInstallChanged): void {
        this.state.extensionInstalls.set(change.install.installId, change.install);
        // An install that ended asks nothing more.
        if (change.install.stage.hasEnded) {
            for (const [promptId, asked] of this.state.extensionPrompts) {
                if (asked.installId === change.install.installId) this.state.extensionPrompts.delete(promptId);
            }
        }
    }

    /** Replaces the ad-blocking filter lists snapshot. */
    public FilterListsChanged(change: FilterListsChanged): void {
        this.state.filterLists = change.lists;
    }

    /** Replaces the installed extensions list for a profile. */
    public InstalledExtensionsChanged(change: InstalledExtensionsChanged): void {
        this.state.installedExtensions.set(change.profileId, change.extensions);
    }

    /** Replaces the device's link opening preferences. */
    public LinkPreferencesChanged(change: LinkPreferencesChanged): void {
        this.state.links = change.preferences;
    }

    /** Replaces the device's appearance preferences. */
    public DeviceAppearanceChanged(change: DeviceAppearanceChanged): void {
        this.state.appearance = change.appearance;
    }

    /** Replaces the list of sites with ad blocking turned off. */
    public SiteContentBlockingChanged(change: SiteContentBlockingChanged): void {
        this.state.blockingSites = change.sites;
    }

    // #endregion

    // #region Actions - Setup

    /** Records whether this device has completed first-run setup. */
    public SetupCompletedChanged(change: SetupCompletedChanged): void {
        this.state.setupCompleted = change.completed;
    }

    /** Replaces the in-progress setup draft. */
    public SetupDraftChanged(change: SetupDraftChanged): void {
        this.state.setupDraft = change.draft;
    }

    /** Records the finished setup event and its Getting Started Space. */
    public SetupFinished(change: SetupFinished): void {
        this.state.setupFinished = change;
    }

    /** Replaces the active setup flow state. */
    public SetupFlowChanged(change: SetupFlowChanged): void {
        this.state.setupFlow = change.flow;
    }

    // #endregion

    // #region Actions - Unread

    /** Changes read only by prompts, unbuilt desktop features, or platform services. */
    public AgentPreferencesChanged(): void {}
    public AgentSessionsChanged(): void {}
    public CloseReady(): void {}
    public CloudMergeBegan(): void {}
    public CloudSyncAdvanced(): void {}
    public CloudTransportChanged(): void {}
    public ContentRuleListsChanged(): void {}
    /** The device's download preferences, not yet offered in the desktop window. */
    public DownloadPreferencesChanged(): void {}
    public DownloadStarted(): void {}
    public EnginePreferencesChanged(): void {}
    public NavigationRecorded(): void {}
    public OfferedPageAdopted(): void {}
    public OfferedWindowAdopted(): void {}
    /** The device's page zoom preferences, not yet offered in the desktop window. */
    public PagePreferencesChanged(): void {}
    public PageRehosted(): void {}
    public PageUnloaded(): void {}
    public QuitWithDownloadsAsked(): void {}
    /** The Mac opens What's New on crestbrowser.com; Windows has no release page yet. */
    public ReleaseNotesDue(): void {}
    public Saved(): void {}
    public SessionAdopted(): void {}
    /** The Windows interface does not offer Site Control top actions yet. */
    public SiteControlTopActionsChanged(): void {}
    /** Per-site zoom changes hold no read-model state on Windows yet. */
    public SiteZoomChanged(): void {}
    public StorageFailed(): void {}
    public SyncJournalChanged(): void {}
    public SyncRecordsSkipped(): void {}
    public SyncStagingFailed(): void {}
    public TabCopied(): void {}
    public TabFaviconAssigned(): void {}
    public TabPagePutAway(): void {}
    public TabSavedImageChanged(): void {}
    public TabsImported(): void {}
    /** Tab reveal events hold no read-model state on Windows yet. */
    public TabsOpened(): void {}
    public WindowBroughtForward(): void {}
    public WindowRecordsAdopted(): void {}

    // #endregion
}
