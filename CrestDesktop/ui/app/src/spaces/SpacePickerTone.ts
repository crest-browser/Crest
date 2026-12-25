/**
 * The Space picker's tones over a Space's colours, as the Mac's
 * `CrestSpaceIconPickerTone`: how dark its well lies, how strong a group's
 * outline reads and how bright the selector stands, over colours that read
 * light text or dark. The Library's view picker lies in the same well.
 */
export class SpacePickerTone {
    // #region Static Variables

    /** Over colours that read light text. */
    public static readonly onDark = new SpacePickerTone(0.22, 0.09, 0.22);

    /** Over colours that read dark text. */
    public static readonly onLight = new SpacePickerTone(0.07, 0.4, 0.85);

    // #endregion

    // #region Variables

    public readonly well: number;
    public readonly group: number;
    public readonly selector: number;

    /** The well's fill. */
    public get wellFill(): string {
        return `rgb(0 0 0 / ${this.well})`;
    }

    // #endregion

    // #region Constructors

    private constructor(well: number, group: number, selector: number) {
        this.well = well;
        this.group = group;
        this.selector = selector;
    }

    // #endregion

    // #region Actions - Lookup

    /** The tone over colours whose text reads light where `readsLight`, else dark. */
    public static over(readsLight: boolean): SpacePickerTone {
        return readsLight ? SpacePickerTone.onDark : SpacePickerTone.onLight;
    }

    // #endregion
}
