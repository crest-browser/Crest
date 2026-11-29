import { CrestBackplate, type CrestBackplateVisitor, visitCrestBackplate } from "@crest/contracts";

import { UnitPath } from "./UnitPath";
import type { Rect } from "./UnitPathCommand";

/**
 * The outline path of a crest's backplate in a target box, as the Mac's
 * `BrowserSpaceCrestPlateShape`. Fixed backplates scale the core's unit-box
 * path (`CrestBackplate.unitPath`); a seal computes its scallops from the
 * crest's teeth count through the core's generated visitor.
 */
export class CrestPlatePath implements CrestBackplateVisitor<string> {
    // #region Variables

    private readonly box: Rect;
    private readonly scallops: number;

    // #endregion

    // #region Constructors

    public constructor(box: Rect, scallops: number) {
        this.box = box;
        this.scallops = scallops;
    }

    // #endregion

    // #region Actions - Outlines

    /** The SVG path for `backplate` inside this object's box. */
    public of(backplate: CrestBackplate): string {
        return visitCrestBackplate(backplate, this);
    }

    /** A scalloped seal outline inscribed in `box` with `scallops` lobes. */
    public static scalloped(box: Rect, scallops: number): string {
        const cx = box.x + box.width / 2;
        const cy = box.y + box.height / 2;
        const outer = Math.min(box.width, box.height) / 2;
        const inner = outer * CrestBackplate.scallopInnerRatio;
        const control = outer * CrestBackplate.scallopControlRatio;
        let path = "";
        for (let index = 0; index < scallops; index++) {
            const start = (index / scallops) * 2 * Math.PI - Math.PI / 2;
            const end = ((index + 1) / scallops) * 2 * Math.PI - Math.PI / 2;
            const mid = (start + end) / 2;
            if (index === 0) {
                path += `M${UnitPath.format(cx + Math.cos(start) * inner)} ${UnitPath.format(cy + Math.sin(start) * inner)}`;
            }
            path += `Q${UnitPath.format(cx + Math.cos(mid) * control)} ${UnitPath.format(cy + Math.sin(mid) * control)} ${UnitPath.format(cx + Math.cos(end) * inner)} ${UnitPath.format(cy + Math.sin(end) * inner)}`;
        }
        return `${path}Z`;
    }

    public none(): string {
        return "";
    }

    public circle(): string {
        return this.fixed(CrestBackplate.circle);
    }

    public shield(): string {
        return this.fixed(CrestBackplate.shield);
    }

    public frenchShield(): string {
        return this.fixed(CrestBackplate.frenchShield);
    }

    public diamond(): string {
        return this.fixed(CrestBackplate.diamond);
    }

    public seal(): string {
        return CrestPlatePath.scalloped(this.box, Math.max(CrestBackplate.minimumScallops, this.scallops));
    }

    public hexagon(): string {
        return this.fixed(CrestBackplate.hexagon);
    }

    public octagon(): string {
        return this.fixed(CrestBackplate.octagon);
    }

    public roundedSquare(): string {
        return this.fixed(CrestBackplate.roundedSquare);
    }

    public oval(): string {
        return this.fixed(CrestBackplate.oval);
    }

    public banner(): string {
        return this.fixed(CrestBackplate.banner);
    }

    public badge(): string {
        return this.fixed(CrestBackplate.badge);
    }

    public softShield(): string {
        return this.fixed(CrestBackplate.softShield);
    }

    public softHexagon(): string {
        return this.fixed(CrestBackplate.softHexagon);
    }

    public ribbon(): string {
        return this.fixed(CrestBackplate.ribbon);
    }

    private fixed(backplate: CrestBackplate): string {
        return backplate.unitPath ? UnitPath.scale(backplate.unitPath, this.box) : "";
    }

    // #endregion
}
