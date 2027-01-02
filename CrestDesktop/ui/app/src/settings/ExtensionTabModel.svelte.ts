import { getAbortSignal, untrack } from "svelte";

import { ExtensionSettingsLabel, type InstalledExtension, type SpaceState, TextFormat } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import { FollowedStore } from "../core/FollowedStore";
import { ExtensionPages } from "../ExtensionPages";
import { ExtensionStore } from "../ExtensionStore";
import type { Session } from "../Session";
import { ExtensionRegistry } from "./ExtensionRegistry";
import type { SpaceSettingsCommits } from "./SpaceSettingsCommits.svelte";

/** The installed extensions and add actions of the Mac's BrowserExtensionsView. */
export class ExtensionTabModel {
    // #region Variables

    private readonly registry: ExtensionRegistry;
    private readonly readRevision: FollowedStore<number>;
    private icons: ReadonlyMap<string, Uint8Array>;
    private readonly listed = $derived.by(() => this.session.state.installedExtensions.get(this.space.profileId));
    private lastList: readonly InstalledExtension[] | undefined;
    private readonly order: Intl.Collator;
    private readonly text: TextFormat;

    /** The window the Space's Settings tab is in. */
    public readonly session: Session;
    public readonly owner: SpaceSettingsCommits;

    /** The Space that owns the listed profile. */
    public readonly space: SpaceState;

    /** The core's reason for refusing to list this Space. */
    public readonly refusal: string | null;

    /** The installed extension being copied, while the sheet is open. */
    public copying: InstalledExtension | null;

    /** The live list, sorted by the same localized name order used by the Mac. */
    public readonly installed = $derived(
        this.listed?.toSorted((left, right) => this.order.compare(left.name, right.name)) ?? [],
    );

    /** The Spaces this window holds, in the workspace's order. */
    public get spaces(): readonly SpaceState[] {
        const workspace = this.session.state.workspaces.get(this.session.workspaceId);
        return workspace ? workspace.order.flatMap((id) => workspace.spaces.get(id) ?? []) : [];
    }

    /** The note naming the primary whose Sub-Spaces share these extensions, while the Space's group has any. */
    public get sharing(): string | null {
        const { state, workspaceId } = this.session;
        const group = state.spaceGroup(workspaceId, this.space.id);
        if (!group || group.members.length < 2) return null;
        return this.text.format(ExtensionSettingsLabel.shared.text, [
            state.space(workspaceId, group.primaryId)?.settings.name ?? this.space.settings.name,
        ]);
    }

    // #endregion

    // #region Constructors

    /** Draws the prepared registry, then follows the live reports for its profile. */
    public constructor(owner: SpaceSettingsCommits, space: SpaceState) {
        this.owner = owner;
        const { session } = owner;
        this.session = session;
        this.space = space;
        this.registry = ExtensionRegistry.of(session);
        this.refusal = this.registry.refusalFor(space);
        this.icons = $state.raw(this.registry.iconsFor(space));
        this.lastList = session.core.state.installedExtensions.get(space.profileId);
        this.copying = $state.raw(null);
        this.order = new Intl.Collator(undefined, { numeric: true, sensitivity: "base" });
        this.text = TextFormat.shared;
        this.readRevision = new FollowedStore(
            (changed) => ExtensionStore.shared.subscribe(changed),
            () => ExtensionStore.shared.revision,
        );
        if (this.refusal) return;
        $effect(() => {
            this.readRevision.current;
            untrack(() => this.refresh());
        });
        $effect(() => this.followArtwork());
    }

    // #endregion

    // #region Actions - Registry

    private refresh(): void {
        void ExtensionStore.shared.list(this.session, this.space.id).catch((error: unknown) => {
            if (!(error instanceof CoreRejection)) throw error;
            ExtensionStore.shared.reportRefusal(error);
        });
    }

    private followArtwork(): void {
        if (this.listed === this.lastList) return;
        this.lastList = this.listed;
        const signal = getAbortSignal();
        void this.registry.readIcons(this.space).then((icons) => {
            if (!signal.aborted) this.icons = icons;
        });
    }

    /** The engine's artwork for this installed extension, when it has any. */
    public icon(extensionId: string): Uint8Array | undefined {
        return this.icons.get(extensionId);
    }

    // #endregion

    // #region Actions - Pages and sheets

    /** Opens the engine's extension marketplace. */
    public openStore(): void {
        this.open(ExtensionPages.shared.store());
    }

    /** Opens the engine's extension manager. */
    public openManager(): void {
        this.open(ExtensionPages.shared.manage());
    }

    /** Opens the engine's shortcut settings. */
    public openShortcuts(): void {
        this.open(ExtensionPages.shared.shortcuts());
    }

    /** Opens the requested extension page in this Space. */
    public open(address: string): void {
        if (this.owner.isCurrent) ExtensionStore.shared.openPage(this.session, this.space, address);
    }

    /** Starts choosing other Spaces for this extension. */
    public copy(item: InstalledExtension): void {
        this.copying = item;
    }

    /** Closes the copy sheet. */
    public stopCopy(): void {
        this.copying = null;
    }

    /** Asks before removing the extension from the Space. */
    public remove(extensionId: string): void {
        ExtensionStore.shared.askRemoval(this.session, this.space.id, extensionId, { owner: this.owner });
    }

    // #endregion
}
