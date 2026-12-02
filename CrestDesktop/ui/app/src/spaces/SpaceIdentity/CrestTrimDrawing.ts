import { type CrestBackplate, CrestTrim, type CrestTrimVisitor, visitCrestTrim } from "@crest/contracts";

import { CrestPlatePath } from "./CrestPlatePath";
import { UnitPath } from "./UnitPath";
import type { PathShape, Rect } from "./UnitPathCommand";

// #region Types

/** One elliptical leaf along a laurel branch. */
export interface LaurelLeaf {
    readonly cx: number;
    readonly cy: number;
    readonly rx: number;
    readonly ry: number;
    readonly transform: string;
}

/** One side of the laurel wreath: its curved stem and the leaves along it. */
export interface LaurelBranch {
    readonly fill: string;
    readonly stem: PathShape;
    readonly leaves: readonly LaurelLeaf[];
}

/** One circular bead in a beaded border. */
export interface TrimBead {
    readonly cx: number;
    readonly cy: number;
    readonly r: number;
}

/** A ring of circular beads framing the crest. */
export interface BeadRing {
    readonly fill: string;
    readonly beads: readonly TrimBead[];
}

/** The typed geometric pieces of a crest's border, drawn without kind switches. */
export interface CrestTrimPieces {
    readonly paths: readonly PathShape[];
    readonly laurel: readonly LaurelBranch[];
    readonly beads: readonly BeadRing[];
}

// #endregion

/**
 * The border framing a crest's plate, as the Mac's `BrowserSpaceCrestTrimView`.
 * Plate-following borders read their ring scales and weights from the core's
 * `CrestTrim.rings`; procedural borders (seal, laurel, sunburst, beaded) compute
 * from the core's measures through the generated visitor.
 */
export class CrestTrimDrawing implements CrestTrimVisitor<CrestTrimPieces> {
    // #region Static Variables

    private static readonly emptyPaths: readonly PathShape[] = [];
    private static readonly emptyLaurel: readonly LaurelBranch[] = [];
    private static readonly emptyBeads: readonly BeadRing[] = [];

    /** Empty border pieces shared by trims that draw nothing. */
    private static readonly empty: CrestTrimPieces = {
        paths: CrestTrimDrawing.emptyPaths,
        laurel: CrestTrimDrawing.emptyLaurel,
        beads: CrestTrimDrawing.emptyBeads,
    };

    /**
     * Scallop count used when stroking a seal backplate in a plate-following trim.
     * Matches Windows' existing drawing (note: Mac uses `crest.sealTeeth` instead).
     */
    private static readonly trimSealScallops = 14;

    // #endregion

    // #region Variables

    private readonly weight: number;
    private readonly detail: number;
    private readonly backplate: CrestBackplate;
    private readonly plate: Rect;
    private readonly color: string;
    private readonly size: number;
    private readonly lineWidth: number;

    // #endregion

    // #region Constructors

    public constructor(
        weight: number,
        detail: number,
        backplate: CrestBackplate,
        plate: Rect,
        color: string,
        size: number,
    ) {
        this.weight = weight;
        this.detail = detail;
        this.backplate = backplate;
        this.plate = plate;
        this.color = color;
        this.size = size;
        this.lineWidth = Math.max(CrestTrim.minimumLineWidth, size * CrestTrim.lineWidthFraction * weight);
    }

    // #endregion

    // #region Actions - Borders

    /** The border pieces for `trim`. */
    public of(trim: CrestTrim): CrestTrimPieces {
        return visitCrestTrim(trim, this);
    }

    public none(): CrestTrimPieces {
        return CrestTrimDrawing.empty;
    }

    public shield(): CrestTrimPieces {
        return this.plateRings(CrestTrim.shield);
    }

    public line(): CrestTrimPieces {
        return this.plateRings(CrestTrim.line);
    }

    public doubleLine(): CrestTrimPieces {
        return this.plateRings(CrestTrim.doubleLine);
    }

    public doubleRing(): CrestTrimPieces {
        return this.plateRings(CrestTrim.doubleRing);
    }

    public seal(): CrestTrimPieces {
        const d = CrestPlatePath.scalloped(
            this.scaledPlate(CrestTrim.sealScale),
            Math.max(CrestTrim.minimumSealDetail, this.detail),
        );
        return {
            paths: [
                {
                    d,
                    fill: "none",
                    stroke: this.color,
                    strokeWidth: this.lineWidth * CrestTrim.sealWeightMultiplier,
                },
            ],
            laurel: CrestTrimDrawing.emptyLaurel,
            beads: CrestTrimDrawing.emptyBeads,
        };
    }

    public laurel(): CrestTrimPieces {
        return {
            paths: CrestTrimDrawing.emptyPaths,
            laurel: [this.laurelBranch(-1), this.laurelBranch(1)],
            beads: CrestTrimDrawing.emptyBeads,
        };
    }

    public sunburst(): CrestTrimPieces {
        const rays = Math.max(CrestTrim.minimumDetail, this.detail);
        const step = (2 * Math.PI) / rays;
        const spread =
            (step * Math.min(CrestTrim.sunburstMaxSpread, CrestTrim.sunburstThicknessFraction * this.weight)) / 2;
        const center = this.size / 2;
        let d = "";
        for (let index = 0; index < rays; index++) {
            const angle = index * step - Math.PI / 2;
            d += `M${this.rayPoint(center, angle - spread, CrestTrim.sunburstInnerRadius)}L${this.rayPoint(center, angle, CrestTrim.sunburstOuterRadius)}L${this.rayPoint(center, angle + spread, CrestTrim.sunburstInnerRadius)}Z`;
        }
        return {
            paths: [{ d, fill: this.color }],
            laurel: CrestTrimDrawing.emptyLaurel,
            beads: CrestTrimDrawing.emptyBeads,
        };
    }

    public beaded(): CrestTrimPieces {
        const count = Math.max(CrestTrim.minimumDetail, this.detail) * 2;
        const center = this.size / 2;
        const radius = this.size * CrestTrim.beadRadiusFraction * this.weight;
        const ringRadius = this.size * CrestTrim.beadedRingRadius;
        const beads: TrimBead[] = [];
        for (let index = 0; index < count; index++) {
            const angle = (index / count) * 2 * Math.PI - Math.PI / 2;
            beads.push({
                cx: center + Math.cos(angle) * ringRadius,
                cy: center + Math.sin(angle) * ringRadius,
                r: radius,
            });
        }
        return {
            paths: CrestTrimDrawing.emptyPaths,
            laurel: CrestTrimDrawing.emptyLaurel,
            beads: [{ fill: this.color, beads }],
        };
    }

    private plateRings(trim: CrestTrim): CrestTrimPieces {
        const paths: PathShape[] = trim.rings.map((ring) => ({
            d: new CrestPlatePath(this.scaledPlate(ring.scale), CrestTrimDrawing.trimSealScallops).of(this.backplate),
            fill: "none",
            stroke: this.color,
            strokeWidth: this.lineWidth * ring.weightMultiplier,
            strokeLinejoin: "round",
        }));
        return { paths, laurel: CrestTrimDrawing.emptyLaurel, beads: CrestTrimDrawing.emptyBeads };
    }

    private scaledPlate(scale: number): Rect {
        const width = this.plate.width * scale;
        const height = this.plate.height * scale;
        return { x: (this.size - width) / 2, y: (this.size - height) / 2, width, height };
    }

    private rayPoint(center: number, angle: number, radiusFraction: number): string {
        const radius = this.size * radiusFraction;
        return `${UnitPath.format(center + Math.cos(angle) * radius)} ${UnitPath.format(center + Math.sin(angle) * radius)}`;
    }

    private laurelBranch(side: number): LaurelBranch {
        const height = this.size * CrestTrim.laurelHeightFraction;
        const gap = this.size * CrestTrim.laurelGapFraction;
        const stemX = this.size / 2 + side * (gap / 2 + height * 0.22);
        const top = (this.size - height) / 2;
        const leaves: LaurelLeaf[] = [];
        for (let index = 0; index < 5; index++) {
            const t = index / 4;
            const cx = stemX + side * Math.sin(t * Math.PI) * height * 0.08;
            const cy = top + height * (0.12 + t * 0.76);
            leaves.push({
                cx: cx - side * height * 0.08,
                cy,
                rx: height * 0.12,
                ry: height * 0.055,
                transform: `rotate(${side * (-35 + t * 20)} ${cx} ${cy})`,
            });
        }
        return {
            fill: this.color,
            stem: {
                d: `M${UnitPath.format(stemX)} ${UnitPath.format(top + height * 0.05)}Q${UnitPath.format(stemX + side * height * 0.12)} ${UnitPath.format(top + height * 0.55)} ${UnitPath.format(stemX)} ${UnitPath.format(top + height)}`,
                fill: "none",
                stroke: this.color,
                strokeWidth: Math.max(0.6, height * (this.weight > CrestTrim.laurelBoldThreshold ? 0.07 : 0.05)),
            },
            leaves,
        };
    }

    // #endregion
}
