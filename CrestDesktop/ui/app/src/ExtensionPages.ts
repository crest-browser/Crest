/** The engine destinations found in the Mac's ExtensionCommand. */
export class ExtensionPages {
    // #region Variables

    private readonly registry: string;
    private readonly marketplace: string;

    // #endregion

    // #region Constructors

    /** The extension manager and marketplace for the desktop engine. */
    public constructor() {
        this.registry = "chrome://extensions/";
        this.marketplace = "https://chromewebstore.google.com/";
    }

    // #endregion

    // #region Actions - Destinations

    /** The marketplace home or the listing for an extension. */
    public store(extensionId?: string): string {
        return extensionId ? `${this.marketplace}detail/${extensionId}` : this.marketplace;
    }

    /** The engine's extension manager. */
    public manage(): string {
        return this.registry;
    }

    /** Where the engine edits extensions' keyboard shortcuts. */
    public shortcuts(): string {
        return `${this.registry}shortcuts`;
    }

    /** The engine manager's page for one extension. */
    public details(extensionId: string): string {
        return `${this.registry}?id=${extensionId}`;
    }

    // #endregion
}
