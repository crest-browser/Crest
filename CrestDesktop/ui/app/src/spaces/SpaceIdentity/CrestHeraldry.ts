/**
 * The bundled heraldic SVG charge artwork shared with the Mac (`CrestHeraldry.xcassets`),
 * indexed once by asset name.
 */
export class CrestHeraldry {
    // #region Static Variables

    /** The shared asset lookup built from Vite's bundled heraldic drawings. */
    public static readonly shared = new CrestHeraldry();

    // #endregion

    // #region Variables

    private readonly urls: ReadonlyMap<string, string>;

    // #endregion

    // #region Constructors

    private constructor() {
        const entries = Object.entries(
            import.meta.glob<string>("../../../../../../CrestShared/Resources/CrestHeraldry.xcassets/*/charge.svg", {
                eager: true,
                query: "?url",
                import: "default",
            }),
        );
        const urls = new Map<string, string>();
        for (const [path, url] of entries) {
            const folder = path.split("/").at(-2);
            if (folder) urls.set(folder.replace(/\.imageset$/, ""), url);
        }
        this.urls = urls;
    }

    // #endregion

    // #region Actions - Lookup

    /** The bundled SVG URL for `assetName`, or undefined when the symbol falls back to a system icon. */
    public url(assetName: string | null | undefined): string | undefined {
        return assetName ? this.urls.get(assetName) : undefined;
    }

    // #endregion
}
