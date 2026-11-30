// #region Types

/**
 * A Windows release a feed lists: what the settings show of it, what the
 * core decides on (its build, version and channel tag), and what the shell
 * downloads and checks (its installer's address, length and signature),
 * which never leaves the updater.
 */
export interface UpdateRelease {
    /** The version the release shows, cleaned as plain text for the settings. */
    readonly version: string;
    /**
     * The version the release shows exactly as the feed spells it, before any
     * cleaning for display, which the core's gate reads (`UpdateIsNewer`), or
     * null where the feed spells none.
     */
    readonly shownVersion: string | null;
    readonly build: bigint;
    /** The channel the feed tags the release with, or null for a release of every channel. */
    readonly tag: string | null;
    readonly url: string;
    readonly length: number;
    readonly signature: string;
}

// #endregion

/**
 * A Sparkle feed as the Windows updater reads one, as the Mac's Sparkle
 * reads its own: the releases it lists for Windows, each with an installer
 * the shell can download and check, at most `maximumReleases` of them. Which
 * release to offer is the core's to decide (`ChooseUpdateCandidate`); what
 * makes a release installable stays here and with the shell, which checks
 * the downloaded installer's length and signature itself before running it.
 */
export class Appcast {
    // #region Static Variables

    private static readonly sparkle = "http://www.andymatuschak.org/xml-namespaces/sparkle";

    /** The `sparkle:os` of an installer for Windows. */
    private static readonly windows = "windows";

    /** The most releases read from one feed, far beyond what a feed lists. */
    private static readonly maximumReleases = 64;

    /** The longest version and channel tag kept for display, far beyond any release's. */
    private static readonly maximumTextLength = 64;

    /**
     * The longest version spelling handed to the core's gate as the feed
     * wrote it; a release whose spelling is longer is dropped, since the gate
     * must read what the feed wrote, not a cut of it.
     */
    private static readonly maximumShownVersionLength = 256;

    /**
     * A whole number as a feed must spell a build or a length: ASCII decimal
     * digits alone, around the white space XML formatting leaves, so no sign,
     * point, exponent, hexadecimal or binary spelling reads as one.
     */
    private static readonly wholeNumber = /^[ \t\r\n]*([0-9]{1,16})[ \t\r\n]*$/;

    /** Control and bidirectional formatting characters, which a feed's text must not carry into the settings. */
    private static readonly controlCharacters = /[\p{Cc}\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]/gu;

    // #endregion

    // #region Variables

    private readonly document: Document;

    // #endregion

    // #region Constructors

    private constructor(document: Document) {
        this.document = document;
    }

    // #endregion

    // #region Actions - Reading

    /** The Windows releases `feed` lists, in its order, or null when `feed` is not a feed. */
    public static releasesIn(feed: string): readonly UpdateRelease[] | null {
        const document = new DOMParser().parseFromString(feed, "application/xml");
        if (document.getElementsByTagName("parsererror").length || !document.getElementsByTagName("rss").length)
            return null;
        return new Appcast(document).releases();
    }

    private releases(): readonly UpdateRelease[] {
        const releases: UpdateRelease[] = [];
        for (const item of Array.from(this.document.getElementsByTagName("item"))) {
            if (releases.length === Appcast.maximumReleases) break;
            const release = this.release(item);
            if (release) releases.push(release);
        }
        return releases;
    }

    /** The release `item` lists, or null where it lists no build, or no installer the shell could download and check. */
    private release(item: Element): UpdateRelease | null {
        const build = Appcast.number(item.getElementsByTagNameNS(Appcast.sparkle, "version")[0]?.textContent);
        const enclosure = item.getElementsByTagName("enclosure")[0];
        if (build === null || !enclosure) return null;
        if (enclosure.getAttributeNS(Appcast.sparkle, "os") !== Appcast.windows) return null;
        const url = enclosure.getAttribute("url");
        const length = Appcast.number(enclosure.getAttribute("length"));
        const signature = enclosure.getAttributeNS(Appcast.sparkle, "edSignature");
        if (!url || !signature || length === null || length <= 0) return null;
        const shownVersion = item.getElementsByTagNameNS(Appcast.sparkle, "shortVersionString")[0]?.textContent ?? null;
        if (shownVersion !== null && shownVersion.length > Appcast.maximumShownVersionLength) return null;
        return {
            shownVersion,
            version:
                this.sparkleText(item, "shortVersionString") ??
                Appcast.text(item.getElementsByTagName("title")[0]?.textContent) ??
                String(build),
            build: BigInt(build),
            tag: this.sparkleText(item, "channel"),
            url,
            length,
            signature,
        };
    }

    /**
     * The whole number `raw` spells (`wholeNumber`), within the range a
     * JavaScript number holds exactly, or null for any other spelling.
     */
    private static number(raw: string | null | undefined): number | null {
        const digits = Appcast.wholeNumber.exec(raw ?? "")?.[1];
        if (digits === undefined) return null;
        const value = Number(digits);
        return Number.isSafeInteger(value) ? value : null;
    }

    private sparkleText(item: Element, name: string): string | null {
        return Appcast.text(item.getElementsByTagNameNS(Appcast.sparkle, name)[0]?.textContent);
    }

    /**
     * A feed's text as the settings may show it and the core may read it:
     * without control or bidirectional formatting characters, trimmed, and
     * cut to `maximumTextLength` characters; null where nothing is left.
     */
    private static text(raw: string | null | undefined): string | null {
        const clean = (raw ?? "").replace(Appcast.controlCharacters, "").trim();
        return clean ? Array.from(clean).slice(0, Appcast.maximumTextLength).join("") : null;
    }

    // #endregion
}
