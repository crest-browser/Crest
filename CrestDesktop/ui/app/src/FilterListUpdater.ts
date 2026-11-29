import {
    DueFilterDownloads,
    type FilterDownload,
    FilterDownloadFailed,
    FilterDownloadFetched,
    FilterDownloadNotModified,
    FilterDownloadTooLarge,
    type FilterLists,
    type Intent,
} from "@crest/contracts";
import type { CrestCore, ShellTransport } from "@crest/core-client";

/**
 * The Mac's BrowserFilterListUpdater: downloads the filter lists the core
 * says are due, the catalog's and the ones the person added, and hands each
 * one back to the core, which keeps it, converts it and decides when it is
 * due again. The updater only fetches, with the validators the core gives,
 * so a list that has not changed costs a conditional request. It asks when
 * the window starts, every hour while it runs, and whenever the lists or
 * Super Copy change, so a list the person adds or turns on arrives at once.
 * The engine fetches without cookies or stored credentials, follows
 * redirects only to https addresses, and stops a download that grows past
 * what the core keeps. Each window runs one; the core hands each download to
 * only one of them.
 */
export class FilterListUpdater {
    // #region Static Variables

    /** How often the updater asks the core what is due while Crest runs. */
    private static readonly interval = 60 * 60 * 1000;

    /**
     * How long one list's download may take before it counts as failed, so a
     * stalled one can't hold back the lists due after it. The Mac's request gives
     * up after a minute without data; the engine's fetch sets no bound of its own.
     */
    private static readonly downloadTimeout = 5 * 60 * 1000;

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
    private timer: ReturnType<typeof setInterval> | null;
    private unsubscribe: (() => void) | null;
    /** The lists and the Super Copy switch the last check followed, so a change a download made asks for nothing more. */
    private lists: FilterLists | null;
    private cleans: boolean | undefined;

    // #endregion

    // #region Constructors

    private constructor(core: CrestCore, shell: ShellTransport) {
        this.core = core;
        this.shell = shell;
        this.checking = null;
        this.checksAgain = false;
        this.timer = null;
        this.unsubscribe = null;
        this.lists = null;
        this.cleans = undefined;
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

    /** Checks now, then every hour and whenever the lists or Super Copy change, until `stop`. */
    public start(): void {
        if (this.unsubscribe) return;
        this.timer = setInterval(() => void this.check(), FilterListUpdater.interval);
        this.lists = this.core.state.filterLists;
        this.cleans = this.core.state.links?.cleansCopiedLinks;
        // The core answers only what is due, so a change a download made asks for nothing more.
        this.unsubscribe = this.core.state.subscribe(() => this.published());
        void this.check();
    }

    /** Stops checking. */
    public stop(): void {
        if (this.timer !== null) clearInterval(this.timer);
        this.unsubscribe?.();
        this.timer = null;
        this.unsubscribe = null;
    }

    /** Checks again when a batch the core published changed the lists or Super Copy. */
    private published(): void {
        const state = this.core.state;
        if (state.filterLists === this.lists && state.links?.cleansCopiedLinks === this.cleans) return;
        this.lists = state.filterLists;
        this.cleans = state.links?.cleansCopiedLinks;
        void this.check();
    }

    // #endregion

    // #region Actions - Downloading

    /** Downloads each list due now, one at a time, and asks again when a check came in meanwhile. */
    public check(): Promise<void> {
        if (this.checking) {
            this.checksAgain = true;
            return this.checking;
        }
        this.checking = this.downloadDue();
        return this.checking;
    }

    /** Downloads what is due, then what came due during it, until a pass ends with no check waiting. */
    private async downloadDue(): Promise<void> {
        try {
            do {
                this.checksAgain = false;
                const due = await this.core.query(DueFilterDownloads()).catch(() => []);
                for (const fetch of due) await this.core.send(await this.outcome(fetch)).catch(() => {});
            } while (this.checksAgain);
        } finally {
            this.checking = null;
        }
    }

    /** What the download of `fetch` brought, as the intent that tells the core. */
    private async outcome(fetch: FilterDownload): Promise<Intent> {
        try {
            const fetched = await this.within(
                FilterListUpdater.downloadTimeout,
                this.shell.fetchText(fetch.url, "filterList", fetch.entityTag, fetch.lastModified),
            );
            if (fetched.tooLarge) return FilterDownloadTooLarge({ id: fetch.id });
            if (fetched.status === 304) return FilterDownloadNotModified({ id: fetch.id });
            if (fetched.status !== 200 || fetched.text === null) return FilterDownloadFailed({ id: fetch.id });
            return FilterDownloadFetched({
                id: fetch.id,
                text: fetched.text,
                entityTag: fetched.entityTag,
                lastModified: fetched.lastModified,
            });
        } catch {
            return FilterDownloadFailed({ id: fetch.id });
        }
    }

    /** `promise`, or a failure once `milliseconds` pass without it settling. */
    private within<T>(milliseconds: number, promise: Promise<T>): Promise<T> {
        let timer: ReturnType<typeof setTimeout> | undefined;
        const expired = new Promise<never>((_, reject) => {
            timer = setTimeout(() => reject(new Error(`No answer within ${milliseconds} ms`)), milliseconds);
        });
        return Promise.race([promise, expired]).finally(() => clearTimeout(timer));
    }

    // #endregion
}
