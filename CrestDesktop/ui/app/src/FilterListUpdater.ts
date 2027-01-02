import { FilterList, isQueryRefreshedBy, NextFilterCheck } from "@crest/contracts";
import type { CrestCore, ShellTransport } from "@crest/core-client";

/**
 * Follows the core's schedule for filter list updates. Only the native host
 * takes downloads from the core, fetches them and reports the results.
 */
export class FilterListUpdater {
    // #region Static Variables

    /** This window's updater, once its session has started one. */
    private static running: FilterListUpdater | null = null;

    /** This window's updater, once its session has started one. */
    public static get current(): FilterListUpdater | null {
        return FilterListUpdater.running;
    }

    // #endregion

    // #region Variables

    private readonly core: CrestCore;
    private readonly shell: ShellTransport;
    private checking: Promise<void> | null;
    /** Whether a check came in while one ran. */
    private checksAgain: boolean;
    private timer: ReturnType<typeof setTimeout> | null;
    private unsubscribe: (() => void) | null;

    // #endregion

    // #region Constructors

    private constructor(core: CrestCore, shell: ShellTransport) {
        this.core = core;
        this.shell = shell;
        this.checking = null;
        this.checksAgain = false;
        this.timer = null;
        this.unsubscribe = null;
    }

    // #endregion

    // #region Actions - Running

    /** Starts this window's updater for `core` over `shell`, stopping any it ran before. */
    public static start(core: CrestCore, shell: ShellTransport): FilterListUpdater {
        FilterListUpdater.running?.stop();
        const updater = new FilterListUpdater(core, shell);
        FilterListUpdater.running = updater;
        updater.start();
        return updater;
    }

    /** Checks now, on the core's interval and whenever a change can make downloads due. */
    public start(): void {
        if (this.unsubscribe) return;
        const schedule = NextFilterCheck();
        this.unsubscribe = this.core.state.subscribe((changes) => {
            if (changes.some((change) => isQueryRefreshedBy(schedule, change))) this.wake();
        });
        this.wake();
    }

    /** Stops checking. */
    public stop(): void {
        if (this.timer !== null) clearTimeout(this.timer);
        this.unsubscribe?.();
        this.timer = null;
        this.unsubscribe = null;
    }

    /** A background failure leaves the next scheduled check in place. */
    private wake(): void {
        void this.check().catch(() => undefined);
    }

    // #endregion

    // #region Actions - Downloading

    /** Downloads each list due now, one at a time, and asks again when a check came in meanwhile. */
    public check(): Promise<void> {
        if (this.checking) {
            this.checksAgain = true;
            return this.checking;
        }
        if (this.timer !== null) clearTimeout(this.timer);
        this.checking = this.downloadDue();
        return this.checking;
    }

    /** Downloads what is due, then what came due during it, until a pass ends with no check waiting. */
    private async downloadDue(): Promise<void> {
        let delay: number = FilterList.checkIntervalMilliseconds;
        try {
            do {
                this.checksAgain = false;
                const next = await this.core.query(NextFilterCheck());
                if (!this.unsubscribe) return;
                delay = next.delayMilliseconds;
                if (next.dueCount > 0) await this.shell.checkFilterLists();
            } while (this.checksAgain && this.unsubscribe);
        } finally {
            this.checking = null;
            if (this.unsubscribe) this.timer = setTimeout(() => this.wake(), delay);
        }
    }

    // #endregion
}
