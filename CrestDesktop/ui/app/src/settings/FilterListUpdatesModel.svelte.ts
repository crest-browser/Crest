import { RefreshFilterLists, SettingsLabel } from "@crest/contracts";
import { CoreRejection } from "@crest/core-client";

import type { FilterSettingsSource } from "./FilterListsModel";

// #region Types

interface RelativeTimeUnit {
    readonly unit: Intl.RelativeTimeFormatUnit;
    readonly seconds: number;
}

// #endregion

/**
 * When the active filter lists were last updated and the Update Now action,
 * as the Mac's BrowserFilterListsSettingsSection shows them
 * (`SettingsSurface.filterListUpdates`).
 */
export class FilterListUpdatesModel {
    // #region Static Variables

    private static readonly minuteIntervalMs = 60_000;
    private static readonly relativeUnits: readonly RelativeTimeUnit[] = [
        { unit: "year", seconds: 31_536_000 },
        { unit: "month", seconds: 2_592_000 },
        { unit: "week", seconds: 604_800 },
        { unit: "day", seconds: 86_400 },
        { unit: "hour", seconds: 3_600 },
        { unit: "minute", seconds: 60 },
    ];

    // #endregion

    // #region Variables

    private readonly session: FilterSettingsSource;
    private minutes = $state(0);

    /** Whether a manual filter list refresh is currently running. */
    private requested = $state(false);

    public get isUpdating(): boolean {
        return this.requested || this.session.updating === true;
    }

    /** Button title for checking filter list updates now. */
    public readonly updateNowTitle = SettingsLabel.filterListUpdateNow.text;

    /** Relative timestamp of the latest active list update, or status while updating or before first download. */
    public get updatedText(): string {
        void this.minutes;
        if (this.isUpdating) return SettingsLabel.filterListUpdating.text;
        const latest = this.lastUpdate;
        return latest ? this.formatRelative(latest) : SettingsLabel.filterListNotYetUpdated.text;
    }

    private readonly filterLists = $derived.by(() => this.session.filterLists());
    private readonly lastUpdate = $derived.by(() => {
        const current = this.filterLists;
        if (!current) return null;
        let latest: Date | null = null;
        for (const { isOn, updatedAt } of current.lists)
            if (isOn && updatedAt && (!latest || updatedAt > latest)) latest = updatedAt;
        for (const { list, updatedAt } of current.customLists)
            if (list.isOn && updatedAt && (!latest || updatedAt > latest)) latest = updatedAt;
        return latest;
    });

    // #endregion

    // #region Constructors

    /** Creates the filter list updates model for `session` and keeps its relative timestamp ticking while mounted. */
    public constructor(session: FilterSettingsSource) {
        this.session = session;
        $effect(() => {
            const timer = setInterval(() => {
                this.minutes += 1;
            }, FilterListUpdatesModel.minuteIntervalMs);
            return () => clearInterval(timer);
        });
    }

    // #endregion

    // #region Actions - Updating

    /** Asks the core to refresh filter lists and runs the platform updater. */
    public async updateNow(): Promise<void> {
        if (this.isUpdating) return;
        this.requested = true;
        try {
            await this.session.core.send(RefreshFilterLists());
            await this.session.checkUpdates?.();
        } catch (error: unknown) {
            if (!(error instanceof CoreRejection)) throw error;
        } finally {
            this.requested = false;
        }
    }

    private formatRelative(date: Date): string {
        const seconds = (date.getTime() - Date.now()) / 1000;
        const format = new Intl.RelativeTimeFormat(document.documentElement.lang || undefined, { numeric: "auto" });
        for (const entry of FilterListUpdatesModel.relativeUnits) {
            if (Math.abs(seconds) >= entry.seconds) {
                return format.format(Math.round(seconds / entry.seconds), entry.unit);
            }
        }
        return format.format(Math.round(seconds), "second");
    }

    // #endregion
}
