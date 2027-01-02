import { ReadingDirection } from "../../core/ReadingDirection";
import { SpecialKey } from "../../core/SpecialKey";

/** Radio choices follow reading order. The color editors move on fixed axes. */
export class ControlArrow {
    // #region Static Variables

    public static readonly left = new ControlArrow(SpecialKey.leftArrow, -1, () => ReadingDirection.current.leftOffset);
    public static readonly right = new ControlArrow(
        SpecialKey.rightArrow,
        1,
        () => ReadingDirection.current.rightOffset,
    );
    public static readonly up = new ControlArrow(SpecialKey.upArrow, 1, () => -1);
    public static readonly down = new ControlArrow(SpecialKey.downArrow, -1, () => 1);
    public static readonly all = [ControlArrow.left, ControlArrow.right, ControlArrow.up, ControlArrow.down];

    // #endregion

    // #region Variables

    private readonly key: SpecialKey;
    /** The multiplier for a color editor's step. */
    public readonly colorStep: number;
    /** The offset from the focused radio option. */
    public readonly radioStep: () => number;

    // #endregion

    // #region Constructors

    private constructor(key: SpecialKey, colorStep: number, radioStep: () => number) {
        this.key = key;
        this.colorStep = colorStep;
        this.radioStep = radioStep;
    }

    // #endregion

    // #region Actions - Lookup

    /** Finds the arrow this key event presses. */
    public static pressedBy(event: KeyboardEvent): ControlArrow | undefined {
        return ControlArrow.all.find((arrow) => arrow.key.matches(event));
    }

    // #endregion
}
