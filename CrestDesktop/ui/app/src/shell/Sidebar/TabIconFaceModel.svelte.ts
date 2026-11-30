import { EmojiIcon } from "../../appearance/EmojiIcon";

/** Reactive inputs describing a tab's icon face. */
export interface TabIconFaceSource {
    readonly icon: string | null;
    readonly symbol: string;
    readonly guide: boolean;
}

/**
 * Resolves which face a tab icon renders (custom emoji, Getting Started Crest
 * icon, site favicon, or fallback symbol) and remembers a failed favicon URL so
 * a replacement URL is tried fresh.
 */
export class TabIconFaceModel {
    // #region Static Variables

    private static readonly defaultGlobeSymbols = new Set(["globe"]);

    // #endregion

    // #region Variables

    private readonly source: TabIconFaceSource;

    /** The favicon URL that last failed to load, if any. */
    private failed = $state<string | null>(null);

    /** The emoji chosen for this tab, or null. */
    public get emoji(): string | null {
        return EmojiIcon.emojiOf(this.source.symbol);
    }

    /** Whether the tab shows the Getting Started Crest icon. */
    public get showsGuide(): boolean {
        return !this.emoji && this.source.guide;
    }

    /** The favicon image URL to show when no emoji or guide icon takes precedence. */
    public get faviconUrl(): string | null {
        if (this.emoji || this.source.guide) return null;
        const icon = this.source.icon;
        return icon && icon !== this.failed ? icon : null;
    }

    /** Whether the fallback symbol icon should render. */
    public get showsSymbol(): boolean {
        return !this.emoji && !this.source.guide && this.faviconUrl === null;
    }

    /** The CSS class applied to the fallback symbol icon. */
    public get symbolClass(): string {
        return TabIconFaceModel.defaultGlobeSymbols.has(this.source.symbol) ? "tab-icon default-favicon" : "tab-icon";
    }

    // #endregion

    // #region Constructors

    /** Creates the face resolver for one tab icon. */
    public constructor(source: TabIconFaceSource) {
        this.source = source;
    }

    // #endregion

    // #region Actions - Loading

    /** Marks the current favicon URL as failed so the fallback symbol renders. */
    public markFailed(): void {
        this.failed = this.source.icon;
    }

    // #endregion
}
